# Spec 4 — `MVP-2` : L'Atelier (génération hors ligne)

> **Statut :** proposé · **Date :** 2026-08-02
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) — Partie III (§ 23-30),
> § 33 (observabilité), § 56 (`MVP-2`), § 30 (langage/exécution).
> **Dépend de :** Spec 0 (Fondations), Spec 1 (Validateur), Spec 5 (Contenu & format de module).
> **Rôle :** spec d'exécution de l'atelier — la chaîne **hors ligne** qui génère, valide, filtre,
> classe, laisse retoucher, revalide et publie des cartes. Ne tourne **jamais** en production.

## 1. Principe fondateur (§ 23)

- `R-AT-01` — **Le générateur est un outil de production, pas un système du jeu.** Il ne s'exécute
  jamais sur un serveur Roblox ni dans le chemin d'une partie.
- `R-AT-02` — Les joueurs ne rencontrent que des cartes **générées, validées, relues par un humain
  et publiées**.
- `R-AT-03` — La première carte peut être faite à la main (`P0`). L'atelier produit la **onzième à
  la centième** : il quitte le chemin critique du prototype pour devenir un investissement de
  productivité.
- `R-AT-09` — Un **taux d'échec élevé** (40-70 %) est **acceptable** : il coûte du temps machine,
  jamais de l'expérience joueur. `R-AT-10` — plus de plafond de relances ni de graphe de repli.

## 2. Objectif & périmètre (§ 56)

### 2.1 Dans le périmètre
- Le **générateur** : graphe → lock/key DAG → placement (salles fixes / couloirs élastiques).
- Le **harnais 10 000 seeds** (branché sur le vrai générateur, remplace les monuments synthétiques
  de Spec 1).
- La **chaîne de filtrage** (validation auto → filtre structurel → classement).
- L'**éditeur de retouche + revalidation complète** (`R-AT-06`).
- La **sérialisation du snapshot** + la **publication versionnée** (§ 29).
- L'**observabilité** : rapport de génération, codes d'échec, métriques, outils Studio (§ 33).

### 2.2 Hors périmètre
- Le contenu (modules greybox, format de module) : Spec 5 — **consommé** ici.
- La compétition et le stockage des classements : Spec 6 (mais `maxExtractableValue` est calculé
  ici, à la publication).

### 2.3 Critères de sortie (§ 56)
- 10 000 seeds sans violation d'invariant ;
- le filtre auto produit **≥ 20 candidats présentables** sur 10 000 ;
- une carte générée → retouchée → revalidée → publiée en **< 30 min** de travail humain ;
- une carte publiée est **indistinguable en jeu** d'une carte faite main (`R-AT-23`, le seul critère
  qui compte vraiment).

## 3. Langage & exécution (§ 30)

- `R-AT-21` — générateur et validateur en **Luau**, exécutés hors ligne via un runtime Luau CLI
  → **Lune** (Spec 0). `R-AT-22` — **aucune dépendance à l'API Roblox** (`Instance`/`game`/
  `workspace`), garde-fou selene `expedition-pure` (Spec 0 § 5).
- `R-AT-04` — le validateur reste indispensable et devient la **porte de publication** ; rien ne
  sort de l'atelier sans rapport favorable.
- **Shim `Random` sous Lune** (`spike T-11`) : `Random` de Roblox n'existe pas nativement dans Lune.
  L'atelier fournit `src/atelier/RandomShim.luau` — une implémentation déterministe de
  `Random.new(seed)` reproductible bit pour bit (`R-RBX-01/02`). Le générateur importe ce shim ; en
  contexte Roblox, la vraie `Random` est utilisée. **Le validateur n'utilise aucun aléatoire.**

## 4. La chaîne atelier (§ 24)

```
 1. Choix archétype + budgets              (auto)
 2. Génération de N candidats              (auto, coût nul)
 3. Validation auto INV-01→09              (auto)
 4. Filtrage par critères structurels      (auto)
 5. Classement des survivants              (auto)
        ↓
 6. REVUE HUMAINE                           ← goulot réel
 7. Retouche manuelle
 8. REVALIDATION COMPLÈTE                    ← auto, NON contournable
 9. Sérialisation du snapshot
10. Publication dans la bibliothèque
```

- `R-AT-05` — étapes 1-5 auto, 6-7 humaines, 8 auto **non contournable**.
- `R-AT-06` / `D-45` — **toute retouche invalide le rapport précédent** ; republication = revalidation
  **complète**, pas incrémentale (§ 28, `R-AT-14` : repasse `INV-01`→`INV-09`).
- `R-AT-07/08` — le harnais devient un **entonnoir** qui réduit le temps de revue ; le filtre auto
  DOIT être assez agressif pour que la revue hebdo tienne en **< 1 h** (sinon on renforce le filtre,
  jamais on ne raccourcit la revue).

## 5. Architecture du bloc

```
src/atelier/
├── selene.toml               -- std = "expedition-pure"
├── RandomShim.luau           -- Random.new(seed) déterministe pour Lune (T-11)
├── Generator/
│   ├── GraphBuilder.luau     -- hub + branches + cycles (§ 25.1)
│   ├── LockKeyDag.luau       -- DAG lock/key avant placement (R-EN-31)
│   ├── Placement.luau        -- grille 3D, salles fixes / couloirs élastiques (§ 26)
│   ├── CorridorRouter.luau   -- pathfinding de couloir sur grille (T-04)
│   ├── ConnectorMatch.luau   -- matching par profil (§ 25.5)
│   ├── Backtrack.luau        -- glouton + backtracking borné (§ 27)
│   └── Snapshot.luau         -- sérialisation immuable (§ 29.1)
├── Filter/
│   ├── AutoValidate.luau     -- INV-01→09 via Validator (phase GENERATION/PRE_LAUNCH)
│   ├── StructuralFilter.luau -- conformité archétype
│   └── Ranking.luau          -- classement des survivants
├── Harness/
│   └── TenThousand.luau      -- 10 000 seeds, métriques (R-OBS-05, VC-55)
├── Publish/
│   ├── MaxExtractable.luau   -- maxExtractableValue à la publication (R-CO-21)
│   └── Library.luau          -- versionnage, artefact publié (§ 29)
└── cli/
    ├── generate.luau         -- lune run : génère N candidats + rapport
    ├── harness.luau          -- lune run : lance les 10 000 seeds
    └── revalidate.luau       -- lune run : revalide une carte retouchée
```

## 6. Le générateur (§ 25-27)

- **Graphe d'abord, géométrie ensuite** (`R-EN-29`) : hub central + 3-4 branches de profondeur
  croissante (`R-GD-26`), cycles autorisés et **souhaitables** mais cas dur du placement — la
  **fermeture de boucle** ; son taux d'échec DOIT être instrumenté (`R-EN-30`).
- **Lock/key en DAG avant placement** (`R-EN-31`, `D-11`). 30-40 % du monument accessible au départ
  (`R-GD-42`).
- **Pacing par profondeur** depuis le camp, jamais par ordre topologique (`R-EN-32`, `D-12`).
- Une salle = **une seule fonction complexe** (`R-EN-33`, `RoomFunction` Annexe B).
- **Salles fixes faites main, couloirs procéduraux élastiques** (`R-EN-39`, `D-15`) — les couloirs
  absorbent le décalage géométrique et rendent la fermeture de boucle réalisable.
- Placement **part du camp** (`R-EN-40`), grille 3D à pas fixe + étages discrets (`R-EN-41`),
  verticalité par **modules « puits » bidirectionnels** (`R-EN-42`, `D-16`).
- Matching de connecteurs par **clé discrète unique** (§ 25.5, `R-EN-35`) ; adaptateurs explicites
  (`R-EN-37`) ; attributs de matching dans un enum fermé et petit (`R-EN-38`).
- Le graphe **exprime des contraintes, pas des verbes** (`R-EN-34`, `D-13`) : le module décide du
  physiquement possible.
- **Stratégie : glouton + backtracking borné + relance** (`R-EN-10`, `D-18`), **jamais** CSP/WFC.
  Backtracking borné en profondeur (départ : 3 placements, `R-EN-43`).
- Bruit procédural (Perlin/Simplex) **en fin de chaîne uniquement**, jamais sur la jouabilité
  (`R-EN-51`).

### 6.1 Échecs (§ 27)
- **Échec local — réparable** : autre module/rotation/connecteur, couloir plus long, retour d'un ou
  deux placements.
- **Échec structurel — relance** : boucle infermable, camp non ancrable, budget dépassé → nouvelle
  seed. Pas de plafond de relances (`R-AT-10`).

## 7. Budgets (§ 25.3)

- `Budgets.luau` (`Declarations/`, Spec 0) — l'archétype est l'**unique allocateur** (`R-EN-26`).
- **Deux budgets** : total **et** zone simultanément chargée+visible (le protecteur du framerate
  mobile, `R-EN-28`). Décoration = première couche dégradable (`R-EN-27`).

## 8. Publication & versionnage (§ 29)

- `R-CO-07`/`D-24` — on publie l'**artefact sérialisé** (snapshot), **pas la seed**. La seed est
  conservée pour le débogage uniquement.
- `R-AT-15/16` — chaque **version** publiée est **immuable** ; une version en rotation classée ne se
  modifie pas, une amélioration produit une **nouvelle version** (`D-46`).
- `R-AT-17` — chaque version conserve : `mapId`, `version`, `seed`, `generatorVersion`,
  `schemaVersion`, archétype, snapshot, `maxExtractableValue`, rapport de validation, date, **et la
  liste des retouches manuelles**.
- `R-AT-18` — les classements sont attachés au couple `(mapId, version)`.
- **`maxExtractableValue`** (`R-CO-21`, § 37.1) calculé **ici**, à la publication : somme des valeurs
  du butin possédant, dans au moins un état atteignable, une route d'extraction valide (majorant, pas
  optimum). Utilisé comme signal anti-triche en Spec 6 (`R-CO-23`).

## 9. Observabilité & outillage (§ 33)

- `R-OBS-01` — l'observabilité n'est pas un confort : comprendre pourquoi une carte est bizarre
  coûtera plus que d'écrire le générateur.
- **Rapport de génération** (§ 33.1) : seed, archétype, versions, salles logiques/placées, couloirs,
  cycles, variantes, tentatives/backtracks, états atteignables/morts, routes d'extraction, temps,
  budget final.
- **Codes d'échec** (§ 33.2) : `NO_MODULE_FOR_PROFILE`, `LOOP_CLOSURE_FAILED`, `STATE_GRAPH_UNSOLVABLE`,
  `HEAVY_ROUTE_UNAVAILABLE`, `RETURN_PATH_BROKEN`, `BUDGET_EXCEEDED`, `REACHABLE_STATES_EXCEEDED`,
  `VARIANT_QUOTA_UNMET`, etc.
- **Métriques permanentes** (§ 33.3) dès le jour 1, dont les deux métriques de l'atelier : **taux de
  candidats retenus après filtre** et **temps de revue humaine par carte publiée** (mesurent `R-AT-20`).
- **Outils** (§ 33.4, périmètre V1) : rejeu de seed, vue graphe logique, overlays (connecteurs,
  volumes de nav, routes normales vs porteur par état), sélecteur d'état, **simulateur d'événement**,
  **explication de refus** (quel invariant), trace de génération, **linter de module** (Spec 5),
  **éditeur de retouche + revalidation**, **comparateur de versions**. Ces outils sont des **plugins
  Studio** (`src/atelier/` produit la logique, un plugin Studio l'expose).
- `R-OBS-05/06` — harnais 10 000 seeds vérifiant `INV-01`→`INV-09` ; aucune carte publiée avec la
  moindre violation.

## 10. Plan de tests (jest-lua + Lune)

- **Générateur** : reproductibilité à la seed (deux runs → snapshot identique, `R-RBX-01`) ;
  RandomShim déterministe ; backtracking borné respecté ; échec local vs structurel bien classés.
- **Filtre/classement** : sur un jeu de seeds connu, produit ≥ 20 candidats présentables /10 000.
- **Harnais** : 10 000 seeds, **zéro violation**, **zéro `Part`** instanciée (`VC-55`), < 5 min.
- **Publication** : snapshot immuable une fois écrit ; retouche → revalidation complète obligatoire
  (`R-AT-06`) ; `maxExtractableValue` = majorant correct sur cartes de test.
- **selene** : `src/atelier/` propre sous std `expedition-pure` (aucun `pairs`/`game`/`workspace`/
  `Instance`, `math.random`).

## 11. Ordre de construction interne

1. `RandomShim` + reproductibilité (T-11).
2. `GraphBuilder` + `LockKeyDag` (graphe logique validable par le validateur seul).
3. `ConnectorMatch` + `Placement` + `CorridorRouter` (T-04) + `Backtrack`.
4. `Snapshot` (sérialisation) + rebranchement du harnais de Spec 1 sur le vrai générateur.
5. `AutoValidate` + `StructuralFilter` + `Ranking` (l'entonnoir).
6. `Harness/TenThousand` + métriques (§ 33.3).
7. `Publish` (`MaxExtractable`, `Library`, versionnage).
8. Outils Studio (§ 33.4) : rejeu, overlays, simulateur, explication de refus, éditeur de retouche,
   comparateur.

## 12. Dépendances

- Spec 1 (validateur — porte de publication et cœur du harnais).
- Spec 5 (format de module + modules greybox — le générateur les consomme).
- Spikes : `T-04` (pathfinding couloir grille 3D, bloquant), `T-11` (runtime Lune + Random shim,
  bloquant), `T-01` (eau — n'affecte pas le validateur, `VC-02`), `T-09` (chaîne < 1 h humaine).

## 13. Décisions du spec

| ID | Décision | Justification |
|---|---|---|
| `S4-01` | `RandomShim` déterministe pour Lune, import unique par le générateur | `R-RBX-02`, T-11 ; le validateur reste sans aléatoire |
| `S4-02` | Harnais de Spec 1 rebranché ici sur le vrai générateur | Continuité ; `VC-55` déjà prouvé sur synthétiques |
| `S4-03` | Outils d'observabilité = logique dans `src/atelier/` + plugin Studio séparé | Sépare la logique pure de l'UI Studio |
| `S4-04` | `maxExtractableValue` calculé à la publication, stocké dans le snapshot | `R-CO-21`, consommé par Spec 6 |
| `S4-05` | Revalidation complète non contournable après retouche | `R-AT-06`, `D-45` |

## 14. Critères de sortie du bloc

1. 10 000 seeds via le vrai générateur : **zéro violation, zéro `Part`**, < 5 min.
2. Filtre auto : **≥ 20 candidats présentables** sur 10 000.
3. Génération → retouche → revalidation complète → publication versionnée en **< 30 min** humaines.
4. Reproductibilité : même seed → snapshot identique bit pour bit.
5. Une carte publiée est **indistinguable en jeu** d'une carte faite main (`R-AT-23`) — jugement
   humain, mais toutes les métriques auto sont vertes.
6. `selene` propre sur `src/atelier/` ; suite jest-lua verte.
