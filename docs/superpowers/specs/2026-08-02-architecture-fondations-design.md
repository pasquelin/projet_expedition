# Spec 0 — Architecture & Fondations

> **Statut :** proposé · **Date :** 2026-08-02 · **Auteur :** préparation de session
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) (v2.0)
> **Rôle de ce document :** poser l'architecture globale, la chaîne d'outils, les conventions
> et la **roadmap maître** de tous les specs. Aucun bloc fonctionnel n'est spécifié ici en
> détail : chaque bloc a son propre spec (voir § 8). Ce document est le socle que tous les
> autres présupposent.

## 1. Objectif et cadrage

### 1.1 Ce qu'on construit

**PROJET EXPEDITION** — un jeu d'extraction coopératif Roblox (3-4 joueurs) où chaque trésor
rend le retour plus difficile. Le design complet est figé dans `EXPEDITION_CORE.md` ; ce spec ne
**redéfinit rien** du design, il définit **comment l'exécuter** proprement.

### 1.2 Contraintes de préparation

- **Tout le package spec + plan est préparé en amont.** Une future session de code exécute les
  plans « clé en main » ; le propriétaire du projet ne code pas, il **teste le résultat**.
- Les plans DOIVENT donc être exécutables sans intervention humaine, avec des **critères de sortie
  vérifiables par machine** (tests jest-lua verts, harnais sans violation, lint selene propre).
- **Toute la 3D est présente dès le départ en placeholder greybox low-poly**, générée par code,
  derrière une couture permettant de remplacer l'art plus tard sans toucher à la logique (§ 6).

### 1.3 Rôles humains résiduels (hors périmètre du code)

Trois choses ne peuvent pas être produites par un agent de code et restent à l'humain :

1. **Juger si `P0` est amusant** à 4 joueurs (`R-GD-80`, `R-GD-81`) — le seul point où l'arrêt du
   projet est un résultat acceptable.
2. **Remplacer l'art greybox** par de vrais meshes.
3. **Publier** le jeu et les cartes sur Roblox (clic « Publish », configuration du lieu Roblox).

### 1.4 Hébergement : rien à gérer

Roblox héberge et exécute tout. Il n'y a **aucun serveur à provisionner ou administrer** :

- « Serveur » = code Luau dans `ServerScriptService`, exécuté sur l'infra cloud de Roblox.
  « Autorité serveur » (`R-GD-19`) signifie *exécuté côté Roblox, pas sur le client*.
- **Persistance** = DataStores Roblox (`§ 40`, ~25 stores). Rien à installer.
- **Seul hors ligne** = l'atelier (générateur/validateur/harnais), sur la machine de dev via Lune,
  jamais en production (`R-AT-01`).

## 2. Principes d'architecture

| # | Principe | Origine |
|---|---|---|
| P1 | **Le graphe est la source de vérité, pas la géométrie 3D.** Toute logique se décide sur `MonumentState`. | `R-EN-09` |
| P2 | **Une seule implémentation du validateur**, pure Luau, partagée hors ligne (publication) et runtime (événements). | `D-44`, `VC-04` |
| P3 | **Data-driven :** toutes les mécaniques/tables normatives vivent en données typées, jamais en conditions dispersées. | `R-EN-16`, `VC-26` |
| P4 | **Pureté & déterminisme** dans validateur + générateur : pas de `pairs`, pas de `math.random`, pas d'API Roblox, reproductible à la seed. | `R-RBX-01/02/03`, `VC-03/08` |
| P5 | **Autorité serveur de bout en bout** pour tout ce qui touche au score, au butin, au Danger. | `R-GD-19`, `R-RBX-11` |
| P6 | **Budgets de perf explicites**, deux niveaux : total + zone visible (protège le mobile). | `R-EN-28` |
| P7 | **La géométrie est une couche de représentation séparée** qui consomme l'état ; l'art est remplaçable sans toucher la logique. | `R-EN-09`, § 6 |
| P8 | **Traçabilité :** chaque module cite en commentaire les identifiants du doc qu'il implémente. | § 0.3 du doc |

## 3. Chaîne d'outils

Tout est géré par **rokit** (`rokit.toml`) pour un environnement reproductible et une installation
en une commande.

| Outil | Version cible | Rôle |
|---|---|---|
| **rokit** | dernière | Gestionnaire de toolchain (remplace aftman) |
| **rojo** | 7.x | Sync `src/*.luau` ↔ Studio / build du lieu |
| **lune** | dernière | Runtime Luau CLI : tests, harnais 10 000 seeds, générateur hors ligne |
| **wally** | dernière | Dépendances → `Packages/` (jest-lua en dev) |
| **stylua** | dernière | Formatage automatique |
| **selene** | dernière | Lint statique + garde-fous de pureté (§ 5) |
| **luau-lsp** | dernière | Types / autocomplétion (éditeur) |

> **État actuel :** aucun de ces outils n'est installé (git seulement). Leur installation via
> rokit est la **première étape du plan de fondations**.

Dépendances Wally (dev) :

- `jest-lua` (jsdotlua/jest) — framework de test, exécuté par Lune.

## 4. Structure du dépôt

```
PROJET EXPEDITION/
├── rokit.toml                     # toolchain
├── wally.toml                     # dépendances (jest-lua dev)
├── default.project.json           # Rojo : mapping src/ → DataModel du jeu
├── selene.toml                    # lint racine (std = roblox)
├── stylua.toml                    # formatage
├── .gitignore
├── main.rbxl                      # lieu Studio (construit via Rojo à terme)
├── docs/
│   ├── EXPEDITION_CORE.md         # source de vérité (design)
│   └── superpowers/
│       ├── specs/                 # tous les specs (ce dossier)
│       └── plans/                 # tous les plans d'implémentation
├── src/
│   ├── shared/                    # → ReplicatedStorage — code pur, partagé runtime + atelier
│   │   ├── Declarations/          # ★ couche data-driven (§ 4.1)
│   │   ├── Types/                 # types Luau (doc § 42, Annexe B)
│   │   ├── Validator/             # Partie VI — Luau pur (doc § 51)
│   │   │   ├── selene.toml        # std = expedition-pure (§ 5)
│   │   │   └── Invariants/        # registre ordonné + INV01..INV17
│   │   └── StateModel/            # MonumentState, StateReducer (Partie II)
│   ├── server/                    # → ServerScriptService — autorité serveur
│   ├── client/                    # → StarterPlayer — UI, boussole, input
│   └── atelier/                   # hors ligne (Lune uniquement) — zéro API Roblox
│       ├── selene.toml            # std = expedition-pure
│       ├── Generator/             # graphe, lock/key, placement
│       ├── Harness/               # 10 000 seeds
│       └── cli/                   # points d'entrée Lune
├── tests/                         # specs jest-lua, exécutés par Lune
├── models/                        # builders 3D greybox (§ 6)
└── tools/                         # scripts Lune : run-tests, run-harness, build
```

### 4.1 La couche `Declarations/` (data-driven) ★

Cœur du principe P3 et de la demande « déclarer toutes les mécaniques ». **Toutes les tables
normatives du doc** vivent ici en données typées, importées par le runtime **et** l'atelier — une
seule source, jamais de divergence. Fichiers prévus :

Liste **consolidée** (mise à jour lors de la passe de cohérence des 8 specs) — la colonne « Spec »
indique quel bloc introduit le fichier ; tous vivent dans `src/shared/Declarations/` :

| Fichier | Contenu du doc | Spec |
|---|---|---|
| `Enums.luau` | Tous les enums fermés (Annexe B) **+ enums proposés** `MechanismKind`, `HazardFamily`, `EnemyFamily` (cf. amendements) | 0/1, 5 |
| `TraversalTable.luau` | Traversabilité `(arête, état, sens)` → masque (`R-EN-16`, § 44.3) | 1 |
| `Policies.luau` | Politiques d'invariants par phase (§ 47.3) — data | 1 |
| `ChargeTiers.luau` | Paliers de charge et effets (§ 4.2) | 2 |
| `LootTable.luau` | Classes, valeurs, poids (§ 12) | 5 |
| `Archetypes.luau` | Archétypes nommés `FLOODED_TEMPLE`, `MECHANICAL_TRAPS` (§ 25.2) | 5 |
| `Budgets.luau` | Budgets total + zone visible, parts par couche (§ 25.3) | 5 |
| `GridConfig.luau` | Pas de grille, hauteur d'étage (`GRID_STEP`, `FLOOR_HEIGHT`) (§ 26) | 5 |
| `ConnectorProfiles.luau` | Profils de connecteurs + dimensions (§ 25.5, `R-EN-35`) | 5 |
| `DangerConfig.luau` | Sources et paliers 0-5 (§ 6) | 3 |
| `ScoreConstants.luau` | `VAL_SECRET`, `MALUS_MORT`, `BONUS_TEMPS_CAP_RATIO`… (§ 3.4) | 6 |
| `PointsScale.luau` | Barème de points continu (§ 38, `R-CO-30`) | 6 |
| `CompetitionConstants.luau` | Pool 30, plafond 3, présence 70 %, gel, 12 sem. (§ 36-40) | 6 |
| `RefundPolicy.luau` | Listes fermées remboursable / non (§ 36, `R-CO-74/75`) | 6 |

> **Sous-ensembles `P0`.** La Spec 2 (`P0`, scripté) utilise des variantes simplifiées transitoires
> `LootTableP0` / `DangerConfigP0` / `ScoreConstantsP0` pour ne pas se coupler au schéma complet avant
> le moteur (`S2-06`, `S2-10`). À partir de `MVP-1` (Spec 3), le runtime migre vers les fichiers
> unifiés ci-dessus ; les variantes `*P0` sont alors dépréciées.

Toutes les valeurs `[À CALIBRER]` vivent ici, ajustables sans toucher au code logique.

> **Amendement au doc cœur requis.** La Spec 5 introduit trois enums fermés absents de l'Annexe B
> (`MechanismKind`, `HazardFamily`, `EnemyFamily`). Par `R-EN-52` / § 0.4, ajouter une valeur d'enum
> est un amendement du doc. Ces ajouts (+ deux autres points) sont consignés dans
> [`AMENDEMENTS-CORE-proposes.md`](./AMENDEMENTS-CORE-proposes.md) **pour ratification** avant d'être
> repliés dans `EXPEDITION_CORE.md`. La source de vérité verrouillée n'est pas éditée unilatéralement.

### 4.2 Frontières entre unités

Chaque unité a un rôle unique, une interface claire, et est testable isolément :

- **`Declarations/`** — données pures, aucune logique. Dépend de rien.
- **`Types/`** — types Luau partagés. Dépend de rien.
- **`Validator/`** — fonction pure `validate(monument, state, context, policy) → report`.
  Dépend de `Declarations`, `Types`. **Ne dépend d'aucun spike** (`Annexe H.3`).
- **`StateModel/`** — `MonumentState`, `StateReducer` (`simulate`/`commit`). Dépend de
  `Declarations`, `Types`, `Validator`.
- **`atelier/Generator/`** — produit un snapshot sérialisé. Dépend de `Declarations`, `Types`,
  `Validator`. **Zéro API Roblox** (`R-AT-22`).
- **`server/`** — orchestration de partie, autorité. Consomme `StateModel` + `Validator`.
- **`client/`** — présentation, input, boussole. Ne fait jamais autorité.
- **`models/`** — géométrie greybox. Consommée par la couche d'instanciation, jamais par la logique.

## 5. Garde-fous automatiques via selene (pas de lint maison)

On utilise **selene** (linter officiel de l'écosystème Roblox) configuré avec des **standard
libraries personnalisées** — approche déclarative que tout dev Roblox lit immédiatement et qui
s'affiche inline dans VS Code. Aucun code maison.

**Std personnalisée pour les zones pures** (`expedition-pure.yml` à la racine) :

```yaml
# expedition-pure.yml — garde-fous de pureté encodés en données
base: roblox            # conserve Random (R-RBX-02), bit32, table, etc.
name: expedition-pure
globals:
  game:         { removed: true }   # VC-53, R-AT-22
  workspace:    { removed: true }   # VC-53, R-AT-22
  Instance:     { removed: true }   # VC-53, R-AT-22
  task:         { removed: true }   # VC-03
  shared:       { removed: true }
  pairs:        { removed: true }   # R-RBX-03, VC-34
  math.random:  { removed: true }   # R-RBX-02 → force Random.new(seed)
```

Application par zone. **Correction vérifiée à l'implémentation :** selene **n'auto-découvre pas** les
`selene.toml` imbriqués — il utilise la config du dossier courant ou celle passée par `--config`. La
CI lint donc **chaque zone séparément** :

- racine `selene.toml` → `std = "roblox"`, avec `exclude` des zones pures ; lint `selene src/`.
- une **config pure unique** `selene.pure.toml` (`std = "expedition-pure"` + `deny`), appliquée à
  chaque zone pure via `--config` par `tools/ci.luau`, piloté par une **liste unique** `PURE_ZONES`
  (pas de config dupliquée par dossier).
- un **garde fail-closed** dans `tools/ci.luau` : toute zone de `PURE_ZONES` absente de l'`exclude`
  racine fait échouer la CI **avant** le lint (sinon la pureté serait silencieusement perdue).

De plus, un global retiré produit par défaut un **avertissement** (exit 0). Pour le rendre
**bloquant**, les `selene.toml` des zones pures fixent `[lints] incorrect_standard_library_use =
"deny"` → l'usage devient une **erreur** (exit ≠ 0). Ainsi `R-RBX-02/03`, `VC-34`, `VC-53`, `R-AT-22`
deviennent de vrais **invariants de build** (vérifié : une sonde `pairs` dans `Validator/` fait
échouer la CI).

> Note : `Random` (Roblox) n'existe pas nativement sous Lune. La couche atelier fournira un shim
> déterministe `Random.new(seed)` compatible, détaillé dans la Spec 4. Le lint n'est pas affecté.

## 6. Stratégie 3D placeholder

- **Format retenu : builders Luau greybox.** Chaque modèle est produit par un module de `models/`
  (Parts/wedges ancrés, low-poly), versionnable en texte, paramétrable.
- **Couture de remplacement d'art :** la logique ne référence jamais la géométrie directement. Elle
  parle à des `Attachment`s (connecteurs, `R-EN-35`), des volumes (`NavigationVolume`,
  `HazardSlot`…) et des hitboxes, définis **séparément** du visuel. Améliorer un modèle =
  remplacer, dans son module fournisseur, l'assemblage de Parts par un `MeshPart` (`MeshId` uploadé
  depuis Blender), **une ligne**, sans casser attachments/connecteurs/logique.
- **Contraintes de perf dès le greybox :** tout `Anchored` (`R-RBX-09`), `CanCollide=false` par
  défaut sur le décor (`R-EN-46`, `R-MOD-05`), budget d'instances déclaré par module (`R-MOD-12`),
  movers en `CFrame`/`Tween` sur pièce ancrée (`R-RBX-10`).
- **Étendue :** camp, salles, couloirs, objets `HEAVY` (statue, coffre), butin (pièce, gemme, vase,
  masque, relique), mécanismes (vanne, ascenseur, pont, contrepoids, symboles), pièges (dalles,
  pics, flèches, chute de blocs, boule), ennemis (2 types + boss), outils (torche, kits, clé),
  puits d'extraction, porte à sens unique. Le catalogue complet est détaillé en Spec 5.

## 7. Perf & optimisation (transversal)

- `StreamingEnabled` activé (`R-RBX-07`) ; MeshParts privilégiés (`R-RBX-08`).
- **Deux budgets suivis** (`Budgets.luau`) : total *et* zone simultanément chargée+visible — le seul
  qui protège le framerate mobile (`R-EN-28`).
- **Décoration = première couche dégradable** (`R-EN-27`).
- Anti-triche par construction : ops sensibles strictement serveur (`R-RBX-11`), pas de réplication
  anticipée du butin caché (`R-RBX-12`), plausibilité des déplacements validée serveur (`R-RBX-13`).
- Cibles de perf du validateur (`§ 50`) : publication < 20 ms, événement runtime < 5 ms, harnais
  10 000 seeds < 5 min.

## 8. Roadmap maître (tous les specs)

Chaque bloc = un spec + un plan, écrits **dans l'ordre**, chacun reliant ses règles du doc. Le
plan de chaque bloc pose un **jalon de test** pour le propriétaire.

| # | Spec | Périmètre | Je livre seul & prouvé ? | Dépendance humaine |
|---|---|---|:--:|---|
| **0** | Architecture & Fondations (ce doc) | Dépôt, toolchain, selene, data-driven, roadmap | ✅ | — |
| **1** | Validateur (Partie VI) + `Declarations`/`Types` prérequis | 17 invariants, encodage, parcours, policies, tests § 52 | ✅ 100 % | Aucune |
| **2** | `P0` — carte manuelle jouable (§ 54) | Blockout greybox, escalade, portage lourd, Danger scripté, dépôt/extraction | Code oui | **Jugement fun** (`R-GD-80/81`), spikes `T-02/03/10` |
| **3** | `MVP-1` — modèle d'états runtime (§ 55) | `MonumentState`, `StateReducer`, événements transactionnels, Danger piloté | ✅ (tests) | Intégration Studio |
| **4** | `MVP-2` — atelier (§ 56) | Format module + linter, générateur, harnais, retouche, publication versionnée | ✅ 100 % (hors ligne) | Revue humaine des cartes |
| **5** | Contenu & 3D | Catalogue complet des modules/props/ennemis greybox, variantes, salles signature, couture art | Code oui | Remplacement art |
| **6** | Bibliothèque & compétition (§ 34-40) | FREE/RANKED, tentatives, classements, DataStores, cycle UTC | Code oui | Population, playtest |
| **7** | Progression méta (§ 16) | Musée des reliques, cosmétiques (périmètre verrouillé, impl. tardive) | Code oui | Assets |

**Ordre de production des documents :** 0 → 1 → 2 → 3 → 4 → 5 → 6 → 7, chaque spec suivi de son
plan avant de passer au suivant. L'ordre de *construction du code* suit le plan maître : Fondations,
puis Validateur (indépendant, prouvable), puis `P0` en parallèle du ressenti humain, etc. —
conforme à `§ 58` avec le validateur avancé tôt car sans dépendance à un spike (`Annexe H.3`).

### 8.1 Registre des fichiers de specs

| # | Fichier (`docs/superpowers/specs/`) |
|---|---|
| 0 | `2026-08-02-architecture-fondations-design.md` (ce document) |
| 1 | `2026-08-02-validateur-design.md` |
| 2 | `2026-08-02-p0-carte-manuelle-design.md` |
| 3 | `2026-08-02-mvp1-modele-etats-runtime-design.md` |
| 4 | `2026-08-02-mvp2-atelier-design.md` |
| 5 | `2026-08-02-contenu-3d-design.md` |
| 6 | `2026-08-02-bibliotheque-competition-design.md` |
| 7 | `2026-08-02-progression-meta-design.md` |
| — | `AMENDEMENTS-CORE-proposes.md` (amendements au doc cœur, à ratifier) |

Les plans d'implémentation correspondants vivent dans `docs/superpowers/plans/` (même préfixe de date).

## 9. Conventions de code

- `--!strict` dans tous les fichiers Luau.
- Déterminisme (zones pures) : `ipairs` sur listes ordonnées uniquement, tables associatives jamais
  itérées, `Random.new(seed)` exclusif, file BFS consommée par index croissant (`VC-33`).
- Nommage : modules `PascalCase.luau`, un module = un rôle ; un fichier qui grossit trop est un
  signal qu'il fait trop de choses.
- Pureté/immutabilité : `validate` pure, `simulate`/`applyMechanism` retournent une nouvelle table,
  `commit` jamais avant rapport favorable (`VC-48/49`).
- Erreur vs échec : invariant violé = résultat normal ; entrée malformée = `assert` (`VC-10/50`).
- Chaque module commence par un commentaire d'en-tête citant les identifiants du doc implémentés.

## 10. Stratégie de test & CI

- **jest-lua exécuté par Lune** pour tout le code pur (validateur, générateur, state model,
  declarations). Le plan de tests du validateur est prescrit au doc § 52 ; `VC-54` exige **au moins
  un test positif et un négatif par invariant**.
- **Harnais 10 000 seeds** (`R-OBS-05`, `VC-55`) : consomme le validateur **sans instancier une
  seule `Part`** — critère d'acceptation final de l'atelier.
- **Script `tools/ci.luau`** (lancé par Lune) enchaîne : `selene` (lint + pureté) → `stylua --check`
  → tests jest-lua → (selon phase) harnais. Un plan est « fini » quand ce script est vert.
- Le code runtime testable en isolation l'est via jest-lua avec des doublures ; l'intégration
  Studio réelle (contrôleurs, physique, ressenti) relève du test humain.

## 11. Décisions de ce spec

| ID | Décision | Justification |
|---|---|---|
| `S0-01` | Toolchain rokit : rojo + lune + wally + stylua + selene + luau-lsp | Standard pro Roblox ; seul setup rendant validateur/atelier testables hors ligne |
| `S0-02` | Tests : **frktest** (`itsfrank/frktest`) via Wally, exécuté par Lune | jest-lua (choix initial) s'est révélé **incompatible avec Lune** (dépend de `script.Parent`, API Instance Roblox) ; frktest est un framework établi conçu pour Lune, API `test.suite`/`test.case`/`check`. Fallback prévu au plan F5, ratifié par le propriétaire. |
| `S0-03` | Garde-fous de pureté via selene + std personnalisée, pas de lint maison | Officiel, déclaratif, visible en éditeur, maintenable par tout dev |
| `S0-04` | Monorepo `src/{shared,server,client,atelier}` + `Declarations` partagé | Une seule impl. du validateur et des données (P2, P3) |
| `S0-05` | 3D placeholder = builders Luau greybox derrière une couture `Model→MeshPart` | Blockout jouable immédiat, remplacement d'art indolore |
| `S0-06` | Package spec+plan complet préparé en amont ; le propriétaire teste, ne code pas | Contrainte explicite du projet |
| `S0-07` | git local (sans remote) ; specs et code versionnés | Choisi par le propriétaire |

## 12. Critères de sortie de la phase Fondations

Le plan de fondations est « fini » quand, sur une machine vierge :

1. `rokit install` installe toute la toolchain.
2. `wally install` récupère jest-lua.
3. `rojo build` produit un lieu chargeable dans Studio.
4. `selene src/` passe (y compris les std pures dans Validator/ et atelier/).
5. `stylua --check src/ tests/` passe.
6. `lune run tools/ci` exécute une suite jest-lua « smoke test » verte (≥ 1 test trivial par zone).
7. L'arborescence § 4 existe avec des modules squelettes typés et leurs en-têtes de traçabilité.
