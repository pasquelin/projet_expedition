# MVP-2 — L'Atelier — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans pour exécuter ce plan tâche par tâche. Steps en `- [ ]`.
> **Réf. specs :** `docs/superpowers/specs/2026-08-02-mvp2-atelier-design.md` (le bloc),
> `docs/superpowers/specs/2026-08-02-contenu-3d-design.md` (Spec 5 — format de module consommé),
> et doc cœur Partie III (§ 23-30), § 33 (observabilité), § 56 (`MVP-2`), § 30 (langage/exécution).
> **Dépend de :** Spec 0 (Fondations, `plan-fondations.md`), Spec 1 (Validateur, `plan-validateur.md`),
> Spec 5 (Contenu, `plan-contenu-3d.md`).
>
> **Note d'exécution (plan maître, § « Comment étendre un plan découpage de tâches au niveau étape ») :**
> ce plan est au **niveau découpage de tâches**, pas au niveau code littéral. Le test/impl littéral de
> chaque tâche s'écrit **au moment de l'exécuter**, contre les API **réelles** figées par les blocs
> précédents — `Validator.validate(...)` (Spec 1), `ModuleCatalog`/`ModuleDescriptor` (Spec 5),
> `Random.new(seed)` (shim de la Task 1). Écrire ce code maintenant, avant que ces signatures ne soient
> stables, produirait du code qui dérive (cf. « Pourquoi pas tout le code maintenant » du plan maître).
> Chaque tâche déclare donc ses interfaces **Consomme/Produit** ; le cycle TDD s'appuie dessus.

**Goal :** livrer la chaîne **atelier hors ligne** (`src/atelier/`) qui génère, valide, filtre, classe,
laisse retoucher, revalide et publie des cartes — de façon que 10 000 seeds réelles passent le
validateur sans violation et sans instancier une seule `Part`, et qu'une carte générée puisse être
retouchée, revalidée et publiée en < 30 min de travail humain (§ 56). Le générateur est un **outil de
production** (`R-AT-01`) : il ne tourne **jamais** sur un serveur Roblox ni dans le chemin d'une partie.

**Architecture :** modules Luau **purs** dans `src/atelier/`, exécutés hors ligne via **Lune** (Spec 0).
Pipeline en 10 étapes (§ 24) : archétype+budgets → génération N candidats → validation auto → filtre
structurel → classement → **revue humaine** → retouche → **revalidation complète non contournable** →
sérialisation snapshot → publication versionnée. Le générateur lit les **descripteurs purs** de Spec 5
(`ModuleCatalog`), n'instancie jamais de `Model` (`R-AT-22`). Le validateur (Spec 1) est la **porte de
publication** (`R-AT-04`). Stratégie de placement : **glouton + backtracking borné + relance**, jamais
CSP/WFC (`R-EN-10`, `D-18`) ; salles fixes faites main, couloirs procéduraux élastiques (`R-EN-39`,
`D-15`). L'observabilité est logique-pure dans `src/atelier/` + plugin Studio séparé (`S4-03`).

**Tech Stack :** Luau `--!strict`, rokit (rojo/lune/wally/stylua/selene/luau-lsp), jest-lua sous Lune,
`Random.new(seed)` via **shim Lune** (Task 1, spike `T-11`).

## Global Constraints

- **Zone pure `expedition-pure`** (Spec 0 § 5) sur **tout** `src/atelier/` : pas de `pairs`
  (`R-RBX-03`/`VC-34`), pas de `game`/`workspace`/`Instance`/`task` (`VC-53`/**`R-AT-22`**), pas de
  `math.random` (`R-RBX-02`). `src/atelier/selene.toml` — `std = "expedition-pure"` (posé en Fondations).
  L'atelier n'importe **jamais** `models/` (builders API Roblox) : il ne lit que les descripteurs purs.
- **Aléatoire uniquement via `Random.new(seed)`** — le shim Lune de la Task 1 (`R-RBX-01/02`, `T-11`).
  Le **validateur n'utilise aucun aléatoire** (Spec 1). Seul le générateur importe le shim (`S4-01`).
- **Déterminisme** (`VC-33`) : `ipairs` sur listes ordonnées ; tables associatives jamais itérées ;
  file BFS/backtrack par index croissant, jamais `table.remove(q,1)`. Reproductibilité bit pour bit à
  la seed (`R-RBX-01`) : même seed → snapshot identique.
- **Pas de plafond de relances ni de graphe de repli** (`R-AT-10`) ; un taux d'échec 40-70 % est
  **acceptable** (`R-AT-09`) — il coûte du temps machine, jamais de l'expérience joueur.
- **Data-driven** (`R-EN-16`, `VC-26`) : archétype = unique allocateur des budgets (`R-EN-26`), lu dans
  `Declarations/Archetypes.luau` et `Declarations/Budgets.luau` (Spec 0/1) ; aucun `[À CALIBRER]` en dur.
- **Revalidation complète non contournable** après toute retouche (`R-AT-06`/`D-45`, `S4-05`) :
  republication = repasse `INV-01`→`INV-09`, jamais incrémentale.
- **On publie l'artefact sérialisé (snapshot), pas la seed** (`R-CO-07`/`D-24`) ; la seed est conservée
  pour le débogage seulement. Chaque version publiée est **immuable** (`R-AT-15/16`).
- **TDD + commits fréquents** : chaque tâche = test qui échoue → impl minimale → test vert → commit.
- **CI verte** = `lune run tools/ci` (selene → stylua --check → jest-lua) avant de clore le bloc.
- **Traçabilité** (`P8`) : chaque module cite en en-tête les identifiants du doc qu'il implémente.

## File Structure

```
src/atelier/
├── selene.toml               -- std = "expedition-pure" (posé en Fondations)
├── RandomShim.luau           -- Random.new(seed) déterministe pour Lune (T-11, S4-01)
├── Generator/
│   ├── GraphBuilder.luau     -- hub + branches + cycles (§ 25.1)
│   ├── LockKeyDag.luau       -- DAG lock/key avant placement (R-EN-31, D-11)
│   ├── ConnectorMatch.luau   -- matching par profil + adaptateurs (§ 25.5, R-EN-35/37/38)
│   ├── Placement.luau        -- grille 3D, salles fixes / couloirs élastiques (§ 26, R-EN-39/40/41)
│   ├── CorridorRouter.luau   -- pathfinding de couloir sur grille (T-04)
│   ├── Backtrack.luau        -- glouton + backtracking borné + relance (§ 27, R-EN-10/43)
│   └── Snapshot.luau         -- sérialisation immuable (§ 29.1)
├── Filter/
│   ├── AutoValidate.luau     -- INV-01→09 via Validator (phase GENERATION/PRE_LAUNCH)
│   ├── StructuralFilter.luau -- conformité archétype
│   └── Ranking.luau          -- classement des survivants
├── Harness/
│   ├── SyntheticMonuments.luau -- (existant Spec 1) — désactivé/gardé pour régression
│   └── TenThousand.luau        -- 10 000 seeds réelles, métriques (R-OBS-05, VC-55)
├── Publish/
│   ├── MaxExtractable.luau    -- maxExtractableValue à la publication (R-CO-21)
│   └── Library.luau           -- versionnage, artefact publié (§ 29, R-AT-15/16/17/18)
├── Observability/            -- logique pure des outils §33.4 (S4-03 ; UI = plugin Studio séparé)
│   ├── GenerationReport.luau -- rapport de génération (§ 33.1)
│   ├── FailureCodes.luau     -- codes d'échec (§ 33.2)
│   └── Metrics.luau          -- métriques permanentes (§ 33.3)
└── cli/
    ├── generate.luau         -- lune run : génère N candidats + rapport
    ├── harness.luau          -- lune run : lance les 10 000 seeds (rebranché Task 4)
    └── revalidate.luau       -- lune run : revalide une carte retouchée (R-AT-06)
```

> **Dépendances de spikes** (Annexe F, plan maître) : `T-11` (runtime Lune + shim `Random`, **bloquant**
> — Task 1), `T-04` (pathfinding couloir grille 3D, **bloquant** — Task 3), `T-01` (eau — n'affecte pas
> le validateur `VC-02`, mais le générateur doit produire des `WaterVolumes`/connecteurs `WATER_S`
> exploitables — Task 3), `T-09` (chaîne < 1 h humaine — vérifié Task 7/critère de sortie).

---

### Task 1 : `RandomShim` + reproductibilité à la seed (§ 3, spike T-11, `S4-01`)

**Files :** Create `src/atelier/RandomShim.luau`, `tests/atelier/randomshim.spec.luau`.

**Interfaces :**
- Consomme : rien (feuille de la chaîne). **Bloque** tout le reste : dépendance de spike `T-11`.
- Produit : `RandomShim.new(seed) -> { NextNumber, NextInteger, NextUnitVector?, Clone, Shuffle? }`,
  API **iso-comportement** de `Random` Roblox, **déterministe bit pour bit** (`R-RBX-01/02`). Le
  générateur importe **ce** module ; en contexte Roblox la vraie `Random` est utilisée (`S4-01`).

**Cibles de test (jest-lua §10) :**
- Même seed → même suite de valeurs sur deux runs (reproductibilité, `R-RBX-01`).
- Seeds distinctes → suites distinctes ; distribution grossièrement uniforme sur `NextNumber`.
- `NextInteger(min, max)` respecte les bornes ; `Clone` reproduit l'état exact du flux.
- **selene** : le module passe `expedition-pure` (aucun `math.random`, aucune API Roblox).

**Points de commit :** `feat(atelier): RandomShim déterministe pour Lune (T-11, S4-01)`.

**Critère de sortie :** deux runs d'un flux issu de la même seed produisent des valeurs identiques ;
selene `expedition-pure` propre ; jest-lua vert. C'est le **prérequis bloquant** des Tasks 2-6.

---

### Task 2 : `GraphBuilder` + `LockKeyDag` — graphe logique validable seul (§ 25.1, `R-EN-29/31`)

**Files :** Create `src/atelier/Generator/GraphBuilder.luau`,
`src/atelier/Generator/LockKeyDag.luau`, `tests/atelier/graphbuilder.spec.luau`,
`tests/atelier/lockkeydag.spec.luau`.

**Interfaces :**
- Consomme : `RandomShim` (Task 1) ; `Declarations/Archetypes.luau` + `Declarations/Budgets.luau`
  (l'archétype est l'**unique allocateur**, `R-EN-26`) ; enums `RoomFunction`/`ConnectorProfile`
  (Spec 1/5). **Ne consomme pas encore la géométrie** — graphe d'abord, géométrie ensuite (`R-EN-29`).
- Produit : `GraphBuilder.build(archetype, seed) -> LogicalGraph` (hub central + 3-4 branches de
  profondeur croissante `R-GD-26`, cycles autorisés et souhaitables `R-EN-30`) ; `LockKeyDag.build(graph)
  -> graph annoté` (verrous/clés en **DAG** avant placement `R-EN-31`/`D-11`, 30-40 % accessible au
  départ `R-GD-42`, pacing par **profondeur depuis le camp** jamais par ordre topologique `R-EN-32`/`D-12`).
  Le graphe **exprime des contraintes, pas des verbes** (`R-EN-34`/`D-13`). Une salle = **une seule
  fonction complexe** (`R-EN-33`). Sortie **directement validable** par `Validator.validate(..., phase =
  "GENERATION")` (Spec 1) — c'est le point de contrôle de cette tâche.

**Cibles de test (jest-lua §10) :**
- Reproductibilité : même `(archetype, seed)` → graphe identique (via `RandomShim`).
- Structure : présence d'un hub, 3-4 branches, au moins un cycle demandé ; DAG lock/key **acyclique**.
- 30-40 % des salles marquées accessibles à profondeur 0 (`R-GD-42`) ; pacing par profondeur.
- **Validable seul** : le graphe produit passe `Validator.validate` en `GENERATION` sans violation
  structurelle (INV-01/02/03/04 lus via `buildFacts`), sur un jeu de seeds connu.
- **selene** `expedition-pure` propre ; `ipairs` uniquement (aucune itération de table associative).

**Points de commit :** `feat(atelier): GraphBuilder hub+branches+cycles (§25.1)` ;
`feat(atelier): LockKeyDag avant placement (R-EN-31, D-11)`.

**Critère de sortie :** un graphe logique reproductible, DAG lock/key valide, **accepté par le
validateur seul** en phase GENERATION — avant même toute géométrie.

---

### Task 3 : `ConnectorMatch` + `Placement` + `CorridorRouter` (T-04) + `Backtrack` (§ 25.5-27, `R-EN-10/39/43`)

**Files :** Create `src/atelier/Generator/ConnectorMatch.luau`,
`src/atelier/Generator/Placement.luau`, `src/atelier/Generator/CorridorRouter.luau`,
`src/atelier/Generator/Backtrack.luau`, et `tests/atelier/{connectormatch,placement,corridorrouter,backtrack}.spec.luau`.

**Interfaces :**
- Consomme : `LogicalGraph` annoté (Task 2) ; **`ModuleCatalog`** (descripteurs purs de Spec 5) via son
  index ordonné `byId` (jamais `pairs`, `VC-33`) ; `Declarations/ConnectorProfiles.luau` +
  `Declarations/GridConfig.luau` (`GRID_STEP`, `FLOOR_HEIGHT`, Spec 5) ; `RandomShim` (Task 1).
- Produit :
  - `ConnectorMatch.compatible(a, b) -> boolean` — matching par **clé discrète unique** = profil
    identique **ou** adaptateur explicite (`R-EN-35/37`) ; seuls `profile`/`connectorId`/`localCFrame`/
    `schemaVersion` entrent dans la clé (`R-EN-38`) — direction/aquatique/thème **exclus**.
  - `Placement.place(graph, catalog, rng) -> PartialLayout` — grille 3D à pas fixe + étages discrets
    (`R-EN-41`), **part du camp** (`R-EN-40`), **salles fixes** posées telles quelles, verticalité par
    modules **« puits » bidirectionnels** (`R-EN-42`/`D-16`).
  - `CorridorRouter.route(from, to, grid) -> Path?` — **pathfinding de couloir sur grille 3D** (spike
    **`T-04`**) ; les **couloirs procéduraux élastiques** absorbent le décalage géométrique et rendent la
    **fermeture de boucle** réalisable (`R-EN-39`/`D-15`) — salles fixes, couloirs élastiques.
  - `Backtrack.solve(graph, catalog, rng) -> {layout} | {failure}` — **glouton + backtracking borné +
    relance** (`R-EN-10`/`D-18`), **jamais CSP/WFC**. Backtracking **borné en profondeur** (départ :
    3 placements, `R-EN-43`). Classe les échecs (§ 27) : **échec local réparable** (autre
    module/rotation/connecteur, couloir plus long, retour d'1-2 placements) vs **échec structurel →
    relance** (boucle infermable, camp non ancrable, budget dépassé → nouvelle seed, **sans plafond**
    `R-AT-10`). Instrumente le taux d'échec de **fermeture de boucle** (`R-EN-30`).

**Cibles de test (jest-lua §10) :**
- `ConnectorMatch` : profils identiques compatibles ; adaptateur explicite (`ADAPTER_DOOR_M__GALLERY_L`)
  rend deux profils compatibles ; un connecteur portant un attribut hors clé est rejeté (`R-EN-38`).
- `Placement` : pose déterministe partant du camp ; salles fixes non déformées ; puits bidirectionnels.
- `CorridorRouter` (T-04) : route trouvée entre deux connecteurs alignés ; **fermeture de boucle** sur
  cas dur ; couloir étiré à la longueur nécessaire (élasticité, `R-EN-39`).
- `Backtrack` : **backtracking borné respecté** (ne dépasse jamais la profondeur configurée `R-EN-43`) ;
  **échec local vs structurel correctement classés** ; relance sur nouvelle seed après échec structurel ;
  reproductibilité à la seed du layout complet.
- **selene** `expedition-pure` propre ; déterminisme (`ipairs`, file par index croissant).

**Points de commit :** un commit par module —
`feat(atelier): ConnectorMatch par profil + adaptateurs (§25.5)` ;
`feat(atelier): Placement grille 3D salles fixes / couloirs élastiques (§26)` ;
`feat(atelier): CorridorRouter pathfinding grille 3D (T-04)` ;
`feat(atelier): Backtrack glouton + backtracking borné + relance (§27, R-EN-10)`.

**Critère de sortie :** sur un jeu de seeds connu, le générateur produit des layouts complets
reproductibles ; les échecs sont classés et relancés sans plafond ; le taux d'échec de fermeture de
boucle est instrumenté. Spike `T-04` levé (pathfinding fonctionne sur grille 3D).

---

### Task 4 : `Snapshot` + rebranchement du harnais sur le vrai générateur (§ 29.1, `S4-02`)

**Files :** Create `src/atelier/Generator/Snapshot.luau`, `tests/atelier/snapshot.spec.luau` ;
Modify `src/atelier/cli/harness.luau` et `tests/validator/harness.spec.luau` (rebranchement).

**Interfaces :**
- Consomme : layout complet de la Task 3 ; `RandomShim`. Ré-emploie l'entrée du **harnais synthétique**
  de Spec 1 (`SyntheticMonuments`/`harness.run`) qui doit désormais consommer le **vrai** générateur.
- Produit : `Snapshot.serialize(layout, meta) -> SerializedSnapshot` (table pure sérialisable, **immuable
  une fois écrite**) et `Snapshot.deserialize(...)` — round-trip fidèle. Le snapshot est l'artefact
  qu'on publiera (`D-24`), **pas la seed**. Le harnais (`cli/harness.luau`) est **rebranché** pour
  générer via `GraphBuilder→…→Backtrack` puis valider via `Validator.validate` (au lieu des monuments
  synthétiques) — `S4-02` ; le générateur synthétique est conservé pour la régression.

**Cibles de test (jest-lua §10) :**
- Round-trip : `deserialize(serialize(x))` égal profond à `x` ; sérialisation **déterministe** (même
  layout → même bytes) — support de la reproductibilité bit pour bit (`R-RBX-01`).
- **Immutabilité** : un snapshot sérialisé ne peut être muté après écriture (gel/copie défensive).
- Harnais rebranché : un petit lot (ex. 100 seeds réelles) génère → snapshot → **valide sans violation**
  et **sans instancier de `Part`** (`VC-55`, prouvé par selene `expedition-pure` sur le chemin d'import).

**Points de commit :** `feat(atelier): Snapshot sérialisation immuable (§29.1)` ;
`refactor(atelier): rebrancher le harnais sur le vrai générateur (S4-02)`.

**Critère de sortie :** snapshot round-trip fidèle et immuable ; le harnais tourne désormais sur le
vrai générateur, un lot de seeds réelles passe le validateur sans violation ni `Part`.

---

### Task 5 : `AutoValidate` + `StructuralFilter` + `Ranking` — l'entonnoir (§ 24 étapes 3-5, `R-AT-07/08`)

**Files :** Create `src/atelier/Filter/AutoValidate.luau`, `src/atelier/Filter/StructuralFilter.luau`,
`src/atelier/Filter/Ranking.luau`, et `tests/atelier/{autovalidate,structuralfilter,ranking}.spec.luau`.

**Interfaces :**
- Consomme : snapshots/layouts (Task 4) ; **`Validator.validate(monument, state, context, policy)`**
  (Spec 1) — l'atelier est un **consommateur** du validateur, il ne le réimplémente pas ;
  `Declarations/Archetypes.luau` (critères de conformité).
- Produit :
  - `AutoValidate.check(candidate) -> ValidationReport` — exécute `INV-01`→`INV-09` via `Validator` en
    phase **GENERATION** (et **PRE_LAUNCH** pour INV-09 intégrité géométrique). Le validateur est la
    **porte** (`R-AT-04`) : rien ne progresse sans rapport favorable.
  - `StructuralFilter.pass(candidate) -> boolean` — conformité à l'archétype (couverture des verbes,
    variants exigés, présence route lourd/extraction, etc.). Doit être **assez agressif** pour que la
    revue hebdo tienne en < 1 h (`R-AT-07/08`) — on **renforce le filtre**, jamais on ne raccourcit la
    revue.
  - `Ranking.sort(survivors) -> ordered list` — classement des survivants (signaux structurels :
    diversité, longueur de branche, densité, cycles réussis) pour prioriser la revue humaine.

**Cibles de test (jest-lua §10) :**
- `AutoValidate` : un candidat valide → rapport `ok` ; un candidat avec violation connue → refus nommé
  (bon `reasonCode`, bon `stateKey`) ; les invariants exécutés = ceux de la policy GENERATION/PRE_LAUNCH.
- `StructuralFilter` : rejette un candidat non conforme à l'archétype ; accepte un conforme.
- **Filtre ≥ 20/10000** (§ 10, § 14.2) : sur un jeu de seeds connu, la chaîne
  génération→AutoValidate→StructuralFilter→Ranking produit **≥ 20 candidats présentables** sur 10 000.
- `Ranking` : ordre déterministe et stable (mêmes entrées → même ordre, `VC-33`).
- **selene** `expedition-pure` propre.

**Points de commit :** `feat(atelier): AutoValidate via Validator INV-01→09 (R-AT-04)` ;
`feat(atelier): StructuralFilter conformité archétype (R-AT-07)` ;
`feat(atelier): Ranking des survivants (§24)`.

**Critère de sortie :** l'entonnoir tourne de bout en bout ; sur un jeu de seeds connu il produit
**≥ 20 candidats présentables** classés, chacun avec rapport de validation favorable.

---

### Task 6 : `Harness/TenThousand` + métriques (§ 33.3, `R-OBS-05`, `VC-55`)

**Files :** Create `src/atelier/Harness/TenThousand.luau`, `src/atelier/Observability/Metrics.luau`,
`src/atelier/Observability/GenerationReport.luau`, `src/atelier/Observability/FailureCodes.luau`,
`tests/atelier/harness_real.spec.luau` ; Modify `src/atelier/cli/harness.luau`.

**Interfaces :**
- Consomme : la chaîne complète (Tasks 1-5) ; `RandomShim` ; `Validator`.
- Produit :
  - `FailureCodes.luau` — enum fermé des codes d'échec (§ 33.2) : `NO_MODULE_FOR_PROFILE`,
    `LOOP_CLOSURE_FAILED`, `STATE_GRAPH_UNSOLVABLE`, `HEAVY_ROUTE_UNAVAILABLE`, `RETURN_PATH_BROKEN`,
    `BUDGET_EXCEEDED`, `REACHABLE_STATES_EXCEEDED`, `VARIANT_QUOTA_UNMET`, …
  - `GenerationReport.luau` — **rapport de génération** (§ 33.1) : seed, archétype, versions, salles
    logiques/placées, couloirs, cycles, variantes, tentatives/backtracks, états atteignables/morts,
    routes d'extraction, temps, budget final.
  - `Metrics.luau` — **métriques permanentes dès le jour 1** (§ 33.3), dont les **deux métriques de
    l'atelier** : **taux de candidats retenus après filtre** et **temps de revue humaine par carte
    publiée** (mesurent `R-AT-20`).
  - `TenThousand.run(count) -> aggregate` — boucle 10 000 seeds réelles, valide chacune via `Validator`,
    agrège métriques + codes d'échec ; **échoue au premier `report.ok == false`**.

**Cibles de test (jest-lua §10) :**
- **10 000 seeds réelles → zéro violation d'invariant** (`R-OBS-05/06`).
- **Zéro `Part` instanciée** (`VC-55`) — garanti par selene `expedition-pure` sur le chemin d'import.
- Durée < 5 min (§ 14.1) ; codes d'échec bien attribués aux échecs structurels attendus.
- Reproductibilité de l'agrégat à la seed de départ du lot.

**Points de commit :** `feat(atelier): codes d'échec + rapport de génération (§33.1/33.2)` ;
`feat(atelier): métriques permanentes de l'atelier (§33.3, R-AT-20)` ;
`feat(atelier): harnais 10 000 seeds réelles (VC-55, R-OBS-05)`.

**Critère de sortie :** `lune run src/atelier/cli/harness -- 10000` → **10 000 seeds, 0 violation,
0 `Part`, < 5 min** ; rapport de génération et métriques produits.

---

### Task 7 : `Publish` — `MaxExtractable` + `Library` + versionnage (§ 29, `R-CO-21`, `R-AT-15/16/17`)

**Files :** Create `src/atelier/Publish/MaxExtractable.luau`, `src/atelier/Publish/Library.luau`,
`src/atelier/cli/generate.luau`, `src/atelier/cli/revalidate.luau`,
`tests/atelier/{maxextractable,library,revalidate}.spec.luau`.

**Interfaces :**
- Consomme : snapshot validé (Tasks 4-5) ; `Validator` (revalidation) ; `Declarations/LootTable.luau`
  (valeurs de butin) ; faits d'accessibilité du validateur (`everHeavyExtractRooms`, routes d'extraction).
- Produit :
  - `MaxExtractable.compute(snapshot, facts) -> number` — **`maxExtractableValue`** calculé **ici, à la
    publication** (`R-CO-21`, § 37.1) : somme des valeurs du butin possédant, **dans au moins un état
    atteignable**, une route d'extraction valide (**majorant**, pas optimum). Stocké dans le snapshot
    (`S4-04`) ; consommé comme signal anti-triche en Spec 6 (`R-CO-23`).
  - `Library.publish(snapshot, report) -> PublishedVersion` — écrit une **version immuable** (`R-AT-15/16`)
    portant : `mapId`, `version`, `seed` (débogage seulement), `generatorVersion`, `schemaVersion`,
    archétype, snapshot, `maxExtractableValue`, rapport de validation, date, **et la liste des retouches
    manuelles** (`R-AT-17`). Une amélioration produit une **nouvelle version** (`D-46`), jamais une
    mutation. Les classements s'attacheront au couple `(mapId, version)` (`R-AT-18`, consommé Spec 6).
  - `cli/generate.luau` — `lune run` : génère N candidats + rapport. `cli/revalidate.luau` —
    `lune run` : revalide une carte **retouchée** ; **toute retouche invalide le rapport précédent**
    et impose une **revalidation complète non contournable** (`R-AT-06`/`D-45`, `S4-05`) — repasse
    `INV-01`→`INV-09`, pas d'incrémental.

**Cibles de test (jest-lua §10) :**
- `maxExtractableValue` = **majorant correct** sur cartes de test (butin extractible dans un état
  atteignable compté ; butin sans route jamais compté).
- `Library` : snapshot **immuable une fois écrit** ; republication d'une amélioration → **nouvelle
  version** ; tous les champs `R-AT-17` présents (dont liste des retouches).
- **Revalidation complète obligatoire** après retouche (`R-AT-06`) : une carte retouchée ne peut être
  republiée sans que `revalidate` ait repassé la suite complète ; contournement impossible (garde).
- **selene** `expedition-pure` propre.

**Points de commit :** `feat(atelier): MaxExtractable majorant à la publication (R-CO-21)` ;
`feat(atelier): Library versionnage immuable (§29, R-AT-15/16/17)` ;
`feat(atelier): cli generate + revalidate (revalidation complète R-AT-06)`.

**Critère de sortie :** une carte peut être publiée en version immuable complète avec
`maxExtractableValue` ; une retouche force une revalidation complète non contournable avant
republication. Vérifie la chaîne humaine < 30 min (spike `T-09`, critère de sortie du bloc).

---

### Task 8 : Outils Studio d'observabilité (§ 33.4, `S4-03`, `R-OBS-01`)

**Files :** Extend `src/atelier/Observability/` (logique pure des outils) ; Create le **plugin Studio
séparé** sous `plugins/atelier/` (UI, API Roblox — hors zone pure) + `tests/atelier/observability.spec.luau`.

**Interfaces :**
- Consomme : snapshot, rapport de génération, faits du validateur, `RandomShim` (rejeu de seed).
- Produit — **logique dans `src/atelier/Observability/` (pure), UI exposée par un plugin Studio séparé**
  (`S4-03`, sépare logique pure et UI Studio). Périmètre V1 (§ 33.4) :
  - **rejeu de seed** (régénère un snapshot depuis une seed via `RandomShim`) ;
  - **vue graphe logique** ; **overlays** (connecteurs, volumes de nav, routes normales vs porteur par
    état) ; **sélecteur d'état** ;
  - **simulateur d'événement** (via `StateReducer.simulate`, Spec 1, sans muter la source) ;
  - **explication de refus** (quel invariant, à partir du `ValidationReport` — `blockingConnections`,
    `stateKey`) ;
  - **trace de génération** ; **comparateur de versions** (`Library`).
  - *(Le linter de module et l'éditeur de retouche+revalidation sont fournis respectivement par Spec 5
    et par `cli/revalidate.luau` de la Task 7 ; le plugin les expose.)*

**Cibles de test (jest-lua §10) :**
- La **logique pure** de chaque outil est testée hors Studio (rejeu de seed reproductible ; explication
  de refus dérivée fidèlement du rapport ; comparateur repère les deltas entre deux versions).
- **selene** : `src/atelier/Observability/` reste `expedition-pure` ; le plugin `plugins/` est hors zone
  pure (std `roblox`) et **n'est jamais importé par l'atelier**.

**Points de commit :** `feat(atelier): logique d'observabilité (rejeu, refus, comparateur, §33.4)` ;
`feat(plugin): plugin Studio d'atelier exposant l'observabilité (S4-03)`.

**Critère de sortie :** les outils d'observabilité V1 sont disponibles ; la logique est pure et testée,
l'UI Studio la consomme sans porter de logique métier. Comprendre pourquoi une carte est bizarre est
outillé (`R-OBS-01`).

---

## Self-Review (couverture du spec Atelier)

- **Ordre § 11 respecté** (Task 1→8) : RandomShim → GraphBuilder+LockKeyDag → ConnectorMatch+Placement+
  CorridorRouter(T-04)+Backtrack → Snapshot+rebranchement harnais → AutoValidate+StructuralFilter+
  Ranking → Harness 10 000+métriques → Publish → outils Studio ✅
- **Zone pure `expedition-pure`** sur tout `src/atelier/` ; **zéro API Roblox** (`R-AT-22`) ; **aléatoire
  via shim `Random.new`** (`T-11`, `S4-01`) ; le plugin Studio est **hors** zone pure (`S4-03`) ✅
- **Glouton + backtracking borné + relance**, jamais CSP/WFC (`R-EN-10`/`D-18`, Task 3) ; **salles fixes
  / couloirs élastiques** (`R-EN-39`/`D-15`, Task 3) ✅
- **Validateur = porte de publication** (`R-AT-04`) consommé, non réimplémenté (Tasks 5, 7) ✅
- **Snapshot publié, pas la seed** (`D-24`, Tasks 4/7) ; **versions immuables** (`R-AT-15/16`, Task 7) ✅
- **Revalidation complète non contournable** après retouche (`R-AT-06`/`D-45`, `S4-05`, Task 7) ✅
- **`maxExtractableValue` calculé à la publication** (`R-CO-21`/`S4-04`, Task 7) ✅
- **Reproductibilité bit pour bit à la seed** (`R-RBX-01`, Tasks 1/2/3/4) ✅
- **Pas de plafond de relances** (`R-AT-10`) ; **taux d'échec élevé acceptable** (`R-AT-09`, Task 3) ✅
- **Observabilité dès le jour 1** : rapport (§33.1), codes d'échec (§33.2), 2 métriques atelier (§33.3),
  outils (§33.4) (Tasks 6/8) ✅
- **Spikes marqués** : `T-11` (Task 1, bloquant), `T-04` (Task 3, bloquant), `T-01` (Task 3),
  `T-09` (Task 7 / critère de sortie) ✅

## Critère de sortie du bloc (§ 56)

1. **10 000 seeds réelles** via le vrai générateur : **zéro violation d'invariant, zéro `Part`**, < 5 min
   (`lune run src/atelier/cli/harness -- 10000`).
2. Le filtre auto produit **≥ 20 candidats présentables** sur 10 000.
3. Une carte générée → **retouchée** → **revalidée complètement** (non contournable, `R-AT-06`) →
   **publiée en version immuable** avec `maxExtractableValue`, en **< 30 min** de travail humain (spike
   `T-09`).
4. **Reproductibilité** : même seed → snapshot identique bit pour bit (`R-RBX-01`).
5. Une carte publiée est **indistinguable en jeu** d'une carte faite main (`R-AT-23`, § 56) — jugement
   humain, **le seul critère qui compte vraiment**, avec toutes les métriques auto au vert.
6. `selene` propre sur `src/atelier/` (std `expedition-pure`) ; suite jest-lua verte ;
   `lune run tools/ci` vert. Le bloc est alors prêt à être consommé par la Compétition (Spec 6, qui lit
   snapshot + `maxExtractableValue`).
