# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Nature du dépôt

**PROJET EXPEDITION** est un jeu Roblox (Luau) — un jeu d'extraction coopératif où chaque
trésor rend le retour plus difficile. Le dépôt est actuellement en **phase de conception** :
il n'y a pas encore de code. Il contient :

- `docs/EXPEDITION_CORE.md` — **la source de vérité unique du projet** (v2.0, ~2600 lignes).
- `main.rbxl` — le fichier de place Roblox (binaire). Le `.lock` signale qu'il est ouvert dans Studio.

> Il n'y a ni git, ni gestionnaire de paquets, ni build, ni tests à ce stade. Le développement
> se fait dans Roblox Studio (place `main.rbxl`) et via un runtime Luau en ligne de commande
> pour l'atelier (voir `R-AT-21`, spike `T-11`).

## La règle absolue : `EXPEDITION_CORE.md` fait foi

Toute décision de design, d'architecture ou d'implémentation qui contredit ce document est
**invalide** tant qu'il n'a pas été amendé (via un changelog en Annexe G). Avant d'implémenter
quoi que ce soit, retrouver la ou les règles concernées dans le document et s'y conformer.

Le document utilise un système d'identifiants stables (jamais réutilisés, jamais renumérotés).
Toujours citer l'identifiant pertinent quand on justifie un choix :

| Préfixe | Domaine | Préfixe | Domaine |
|---|---|---|---|
| `R-GD-nn` | Game design | `R-CO-nn` | Compétition / persistance |
| `R-EN-nn` | Modèle de jeu & moteur | `VC-nn` | Contrat technique du validateur |
| `INV-nn` | Invariant (vérifié par le validateur) | `RC-nn` | Code de raison d'échec de validation |
| `R-AT-nn` | Atelier (génération hors ligne) | `D-nn` | Décision verrouillée |
| `R-MOD-nn` | Format des modules | `Q-nn` | Question ouverte |
| `R-RBX-nn` | Contrainte plateforme Roblox | `T-nn` | Spike technique |
| `R-OBS-nn` | Observabilité & outillage | | |

Conventions normatives : **DOIT/NE DOIT PAS** = contrainte absolue (sa violation est un bug
bloquant), **DEVRAIT** = recommandation forte, **PEUT** = optionnel, `[À CALIBRER]` = valeur
ajustable par playtest sans amender le document, `[SPIKE T-nn]` = point non tranché.

## Architecture — la grande image

Le changement fondateur de la v2.0 (`D-43`) : **le générateur procédural n'est pas un système
du jeu, c'est un outil de production hors ligne.** Il ne tourne jamais sur un serveur Roblox.
Cela sépare le projet en deux mondes qui partagent un seul noyau (le validateur).

### 1. Le runtime (Partie II) — ce qui tourne sur le serveur Roblox pendant une partie

- **La géométrie 3D n'est pas la source de vérité** (`R-EN-09`). Toute logique de jeu se décide
  sur un graphe, jamais par une mesure géométrique. La géométrie est une *représentation* du `MonumentState`.
- Le monde est modélisé comme un **graphe à états `(salle × vecteur d'état)`** (`R-EN-59`).
  Le vecteur d'état est la concaténation des valeurs des mécanismes globaux (enums fermés de 2-3 valeurs).
- **Deux projections d'un seul graphe** (`R-EN-15`), jamais deux structures : `NavGraph` (joueur
  non chargé) et `CarrierGraph` (objet `HEAVY` + arêtes `DROP_ONLY`). Les capacités de traversée
  sont **directionnelles** (FORWARD/BACKWARD) — c'est indispensable (raccourcis à sens unique, puits).
- **Événements transactionnels** (`R-EN-22`, `R-EN-19`) : un événement est une mutation du graphe,
  jamais une couche visuelle. Le moteur *propose → simule → valide → commit-ou-rejette*. Il ne
  détruit jamais un pont sans avoir vérifié que les invariants tiennent.
- Le **Danger** est un entier serveur unique 0→5, monotone croissant (`R-GD-22`). Il ne tire
  jamais un événement au hasard : il choisit parmi les événements *actuellement admissibles*.

### 2. L'atelier (Partie III) — génération hors ligne, sur le poste du développeur

Chaîne : archétype + budgets → génération de N candidats (coût nul) → validation auto (INV-01→09)
→ filtrage structurel → classement → **revue humaine** (le vrai goulot) → retouche → **revalidation
complète obligatoire** (`R-AT-06`) → sérialisation du snapshot → publication versionnée.

- **Toute retouche manuelle invalide le rapport de validation précédent** (`D-45`, `R-AT-06`).
  La republication exige une revalidation complète, pas incrémentale.
- **On publie l'artefact sérialisé (le snapshot), jamais la seed** (`D-24`, `R-CO-07`).
- **Salles = modules fixes faits à la main ; couloirs = procéduraux et élastiques** (`R-EN-39`) —
  les couloirs absorbent le décalage géométrique et rendent la fermeture de boucle réalisable.
- Stratégie de génération : **glouton + backtracking borné + relance**, jamais un solveur CSP/WFC
  générique (`R-EN-10`, `D-18`).

### 3. Le validateur (Partie VI) — le noyau partagé, la pièce la plus rentable

Une **fonction pure unique** `validate`, paramétrée par une politique (`VC-04`), qui tourne aux
**deux endroits** : hors ligne (porte de publication) et sur le serveur Roblox (événements
transactionnels). C'est pourquoi générateur et validateur sont en **Luau pur** (`D-44`) — deux
implémentations divergeraient sur les invariants.

Structure de modules cible (`VC-53`, § 51) :
```
Validator/
├── init.lua          -- validate()        ├── Facts.lua        -- parcours imbriqué des états
├── Types.lua         ├── ReasonCodes.lua  ├── StateReducer.lua ├── Policies.lua
├── StateCodec.lua    ├── Traversal.lua    ├── Reachability.lua
└── Invariants/       -- registre ordonné + un module par invariant (INV01.. INV17)
```

Modèle mental clé : **« Faits d'abord, invariants ensuite »** (`VC-06`). `buildFacts` calcule
une fois les quatre ensembles d'accessibilité (`reachable`, `returnable`, `heavyCarry`,
`heavyExtract`) pour chaque état atteignable ; un invariant ne lance jamais son propre BFS.
Les 17 invariants (`INV-01`→`INV-17`) sont activés/désactivés par phase
(`GENERATION`/`PRE_LAUNCH`/`RUNTIME`/`COLLAPSE`) via une politique **exhaustive** (`VC-41`).

## Contraintes de code Luau — non négociables

Ces règles existent pour garantir déterminisme et reproductibilité. Les violer est un bug bloquant.

- **`pairs()` est interdit** dans le générateur et le validateur (`R-RBX-03`, `VC-34`, `VC-08`).
  L'ordre d'itération des tables Lua n'est pas garanti. Toute itération influençant un résultat
  se fait sur une **liste ordonnée** avec `ipairs`. Les tables associatives (`GlobalState`, `visited`)
  ne sont **jamais** itérées directement — l'ordre vient d'une liste dérivée (ex. `mechanismOrder`).
- **`math.random` global est interdit** ; utiliser exclusivement `Random.new(seed)` (`R-RBX-02`).
  Le générateur DOIT être reproductible à la seed (`R-RBX-01`).
- **File BFS = tableau consommé par index croissant**, jamais `table.remove(queue, 1)` (`VC-33`).
- Le validateur et le générateur sont des **modules Luau purs** (`R-RBX-04`, `R-AT-22`, `VC-03`) :
  aucun accès à `game`, `workspace`, `Instance`, `task`, ni à aucun état global mutable. Un test
  vérifie l'absence de ces symboles (et de `pairs`) par analyse de source (`VC-53`).
- **Pureté/immutabilité** : `validate` est pure (mêmes entrées → même rapport bit pour bit) ;
  `simulate`/`applyMechanism` retournent **toujours une nouvelle table** et ne mutent jamais la
  source (`VC-09`, `VC-48`) ; `commit` n'est jamais appelé avant un rapport favorable (`VC-49`).
- **Séparation erreur/échec** (`VC-10`, `VC-50`) : un invariant violé est un *résultat normal*
  (`report.ok = false`) ; une entrée malformée (camp absent, schéma obsolète, politique incomplète)
  lève un `assert` immédiat.
- Les **enums sont fermés** (Annexe B). Ajouter une valeur est un amendement du document (`R-EN-52`).
- Tout changement du schéma de module DOIT incrémenter `schemaVersion` ; un module au schéma
  obsolète est **refusé, jamais migré silencieusement** (`R-MOD-09`, `D-17`).

## Contraintes plateforme Roblox (runtime)

- `StreamingEnabled` DOIT être activé (`R-RBX-07`). Toute géométrie statique DOIT être `Anchored`
  (`R-RBX-09`, `R-MOD-11`). Privilégier les `MeshPart` aux assemblages de `Part` (`R-RBX-08`).
- **Aucune plateforme physique non-`Anchored` avec un joueur dessus** (`R-RBX-10`) : ascenseurs,
  ponts et plateformes se déplacent par `CFrame`/`Tween` sur une pièce ancrée.
- **Le serveur fait autorité de bout en bout** (`R-GD-19`). Sont *strictement serveur* (`R-RBX-11`) :
  ramassage, dépôt/passage à `SÉCURISÉ`, extraction, ouverture de coffre, déclenchement de piège,
  actionnement de mécanisme, calcul du score, progression du Danger. Le score est calculé
  exclusivement côté serveur, jamais depuis une valeur cliente (`R-GD-08`, `R-CO-42`).
- La position des reliques/trésors cachés NE DOIT PAS être répliquée avant l'entrée du joueur dans
  la salle (`R-RBX-12`) — l'ESP est la norme sur Roblox.

## Ordre de construction (Partie VII) — le plaisir avant le moteur

L'ordre est prescrit et important (`R-GD-44`, `D-47`). **Ne pas construire le moteur avant `P0`.**

1. **`P0` — carte manuelle jouable** (§ 54) : une seule carte faite main, ~8 salles, sans générateur,
   sans validateur, sans compétition, sans décor. Elle existe pour répondre à cinq questions de
   *plaisir* (`R-GD-80`). Si `P0` n'est pas amusant à quatre, aucun ajout ne le sauvera (`R-GD-81`) —
   c'est le seul point du plan où l'arrêt est un résultat acceptable. Bloquants : spikes `T-02`
   (escalade), `T-03` (ascenseur ancré CFrame), `T-10` (sensation du portage lourd, priorité absolue).
2. **`MVP-1`** (§ 55) : `MonumentState`, les 4 parcours, les 17 invariants, le validateur runtime,
   les événements transactionnels. Critère de sortie : un effondrement de pont est correctement
   *refusé* quand il violerait un invariant, et l'outil explique lequel.
3. **`MVP-2`** (§ 56) : format de module + linter, générateur, harnais 10 000 seeds, filtrage,
   éditeur de retouche + revalidation, publication. Critère décisif (`R-AT-23`) : une carte générée
   doit être *indistinguable* en jeu d'une carte faite main.

Le validateur (étape 4 du § 58) ne dépend d'aucun spike non levé et peut démarrer tôt — c'est
« la pièce la plus rentable » car elle sert à l'atelier, aux événements et au Danger.

## Où chercher dans `EXPEDITION_CORE.md`

| Question | Section |
|---|---|
| Boucle de jeu, score, Danger, joueur, butin, camp | Parties I (§ 1-16) |
| Modèle runtime : graphe à états, projections, invariants, événements | Partie II (§ 17-22) |
| Génération hors ligne, chaîne atelier, placement 3D, publication | Partie III (§ 23-30) |
| Format des modules, contraintes Roblox, observabilité/outillage | Partie IV (§ 31-33) |
| Bibliothèque, modes FREE/RANKED, tentatives, classements, persistance | Partie V (§ 34-40) |
| API/types/algorithmes du validateur, plan de tests, budget perf | Partie VI (§ 41-53) |
| Plan de construction, périmètre V1, ordre des livrables | Partie VII (§ 54-58) |
| Glossaire, enums fermés, codes de raison, décisions verrouillées, spikes | Annexes A-I |
