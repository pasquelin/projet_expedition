# Contenu & 3D — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans pour exécuter ce plan tâche par tâche. Réf. spec :
> `docs/superpowers/specs/2026-08-02-contenu-3d-design.md` et doc cœur (§7, §9-13, §25.3-25.5, §31,
> §32, §57, Annexe B).
> **Niveau :** découpage de tâches (pas de code littéral). Le test/impl au niveau étape s'écrit au
> moment d'exécuter la tâche, contre les API réelles produites par Spec 0/1 (voir plan maître,
> « Comment étendre un plan »). Chaque tâche liste : **Files**, **Interfaces (Consomme/Produit)**,
> **Cibles de test**, **Points de commit**, **Critère de sortie**.

**Goal :** produire le catalogue complet des greybox low-poly du thème `MAYA` (20-30 modules dont
3-5 signature, props, mécanismes, pièges, ennemis, outils) sous la forme **descripteur pur + builder
API Roblox**, derrière la couture `Rig/Visual/Collision`, gardés par un **linter de module**
(`R-MOD-01..15`) en deux moitiés (pur jest-lua + instanciation Studio), le tout importable par
l'atelier (Spec 4) **sans dépendance API Roblox** (`R-AT-22`).

**Architecture :** dualité stricte par module (`S5-02`) — un **descripteur** Luau pur
(`src/shared/Modules/`, source de vérité, lu par l'atelier et le linter pur) et un **builder** API
Roblox (`models/`, consomme le descripteur → `Model` greybox auto-descriptif `R-MOD-01`). Le `Rig/`
est dérivé mécaniquement du descripteur (`S5-04`) et n'est jamais touché par l'art ; seul le
`Visual/` est remplaçable (couture `Model→MeshPart`, §6, `S0-05`). Toute valeur normative vit en
`Declarations/` (grille, profils de connecteurs, loot, budgets, archétypes).

**Tech Stack :** Luau `--!strict`, rokit (rojo/lune/wally/stylua/selene), jest-lua sous Lune
(descripteurs + linter pur), instanciation Studio via Rojo ou doublure (linter d'instanciation).

## Global Constraints

- **Pureté du descripteur et du linter** (`src/shared/Modules/`, `R-AT-22`, `S5-02`) : selene std
  `expedition-pure` — pas de `pairs` (`R-RBX-03`/`VC-34`), pas de `game`/`workspace`/`Instance`/`task`
  (`VC-53`), pas de `math.random` (`R-RBX-02`), aucun `Vector3`/`CFrame` (types purs `Vec3`). Les
  builders `models/` sont la **seule** zone autorisée à toucher l'API Roblox.
- **Couture étanche** (`S5-14`) : aucune logique ne lit `Visual/` ni un nom de Part visuel ; grep de
  CI interdit toute référence à `.Visual` hors de `models/`.
- **Data-driven** (`R-EN-16`, `VC-26`) : dimensions/marges de connecteurs, pas de grille, quotas de
  loot, budgets → `Declarations/`. Les valeurs `[À CALIBRER]` (`GRID_STEP=4`, `FLOOR_HEIGHT=12`,
  profils, sarcophage) vivent en données, jamais en dur dans un builder.
- **Déterminisme** (`VC-33`) : `ModuleCatalog`/`ModuleBuilderRegistry` sont des **listes ordonnées**
  itérées par `ipairs` + index `byId` ; un `require` d'un descripteur deux fois donne des tables
  profondément égales (pas d'aléa).
- **Tout ancré** (`R-MOD-11`, `R-RBX-09`) : `ModuleKit.makePart` force `Anchored=true` ; movers par
  `CFrame`/`Tween` sur pièce ancrée (`R-RBX-10`), jamais physique.
- **Le linter est la porte** (`S5-18`, `R-MOD-10`) : `lintDescriptor` avant instanciation, linter
  d'instanciation après ; toute violation lève. Aucun module n'entre au jeu ni à l'atelier sans les
  deux moitiés vertes.
- **TDD + commits fréquents** ; **CI verte** = `lune run tools/ci` (selene → stylua --check →
  jest-lua + grep de couture) avant de clore le bloc.
- **Traçabilité** : chaque module cite en en-tête les identifiants implémentés (`P8` : `R-MOD-xx`,
  `R-EN-xx`, `R-GD-xx`, `S5-xx`).
- **Amendement préalable** : `AMENDEMENTS-CORE-proposes.md` (A1 enums `MechanismKind`/`HazardFamily`/
  `EnemyFamily` ; A2 thème `MAYA` + archétypes `FLOODED_TEMPLE`/`MECHANICAL_TRAPS` ; A3 sarcophage ;
  A4 `GRID_STEP`/`FLOOR_HEIGHT`) **doit être ratifié et replié dans `EXPEDITION_CORE.md` + changelog**
  (`R-EN-52`, §0.4) avant d'encoder les enums (Task C1). Bloquant.

## File Structure

Purs (`src/shared/`, std `expedition-pure`) :

- `src/shared/Types/ModuleDescriptor.luau` — types §31 (`Vec3`, `GridBounds`, `Connector`, `Volume`,
  `*Slot`, `ModuleDescriptor`, `PropDescriptor`).
- `src/shared/Declarations/Enums.luau` — **ajout** des enums `S5-03` (amendement A1).
- `src/shared/Declarations/GridConfig.luau` — `GRID_STEP`, `FLOOR_HEIGHT` (A4, `S5-06`).
- `src/shared/Declarations/ConnectorProfiles.luau` — 5 profils, data pure (`S5-07`).
- `src/shared/Declarations/{Archetypes,LootTable,Budgets}.luau` — fournis par Spec 0/1 ; **référencés**
  (props ↔ LootTable, budgets ↔ Budgets, archétypes ↔ Archetypes). Ce spec y ajoute au plus des
  lignes de calibrage (A3 sarcophage).
- `src/shared/Modules/catalog/{camp,rooms,corridors,adapters,shafts}/<moduleId>.luau` — descripteurs
  purs, un fichier = un module.
- `src/shared/Modules/props/<propId>.luau` — `PropDescriptor` purs (loot, heavy, mécanismes, pièges,
  outils, ennemis).
- `src/shared/Modules/ModuleCatalog.luau` — registre ordonné `{ descriptor }` + index `byId`.
- `src/shared/Modules/Linter/init.luau` — `lintDescriptor(descriptor) -> { ok, violations }` (pur).

Builders (`models/`, std `roblox`, seule zone API Roblox) :

- `models/ModuleKit.luau` — `makePart`, `makeAttachment`, `makeVolumePart`, `applyDescriptor`,
  `buildRig` (générique), squelette couture.
- `models/builders/{rooms,corridors,adapters,shafts,camp}/<moduleId>.builder.luau` —
  `(descriptor) -> Model`, avec `buildRig`/`buildVisual`/`buildCollision` séparés (`S5-17`).
- `models/props/<propId>.builder.luau`, `models/enemies/<enemyId>.builder.luau`.
- `models/ModuleBuilderRegistry.luau` — `{ moduleId → builder }`, aligné 1:1 sur `ModuleCatalog`,
  porte du linter (`S5-18`) ; expose le linter d'instanciation.

Tests :

- `tests/modules/linter.spec.luau` — linter de descripteur, positif + négatif par règle (`VC-54`).
- `tests/modules/catalog.spec.luau` — inventaire, couverture V1, enums fermés, connecteurs,
  déterminisme.
- `tests/integration/module_build.spec.luau` — linter d'instanciation + test de couture.

---

### Task C1 : Types, enums et Declarations de la grille et des connecteurs

Correspond à l'ordre de construction interne §10.1. **Fonde tout le reste** — aucune autre tâche ne
commence avant qu'elle soit verte.

**Files :**
- Create `src/shared/Types/ModuleDescriptor.luau` (types §31 : `Vec3`, `GridBounds`, `Connector`,
  `Volume`, `MechanismSlot`, `HazardSlot`, `EnemySlot`, `LootSlot`, `DecorationSlot`,
  `ModuleDescriptor`, `PropDescriptor`, `CURRENT_SCHEMA_VERSION`).
- Modify `src/shared/Declarations/Enums.luau` (ajout `MechanismKind`, `HazardFamily`, `EnemyFamily` —
  amendement A1/`S5-03` ; réutilise `ModuleCategory`, `ModuleVariant`, `RoomFunction`, `LootClass`,
  `ConnectorProfile` d'Annexe B/Spec 1).
- Create `src/shared/Declarations/GridConfig.luau` (`GRID_STEP=4`, `FLOOR_HEIGHT=12`, `[À CALIBRER]`,
  `S5-06`, `R-EN-41`).
- Create `src/shared/Declarations/ConnectorProfiles.luau` (5 profils `DOOR_M`/`GALLERY_L`/`SHAFT_V`/
  `WATER_S`/`SERVICE_S` : `width`/`height`/`clearance`/`corridorFamilies` + flags `vertical`/`aquatic`,
  `S5-07`, `R-EN-35/36`).
- Modify `src/shared/Declarations/LootTable.luau` (ajout ligne sarcophage `HEAVY` 3 500, A3) —
  uniquement si la ratification l'a intégré ; sinon référencer l'existant.

**Interfaces :**
- **Consomme :** enums d'Annexe B / Spec 1 (`ModuleCategory`, `ModuleVariant`, `RoomFunction`,
  `LootClass`, `ConnectorProfile`) ; conventions de traçabilité (Spec 0 §9).
- **Produit :** le type `ModuleDescriptor` **pur** (aucun `Vector3`/`CFrame` — `Vec3` uniquement,
  §3.2) que consomment le linter (C2), les descripteurs (C4-C9) et l'atelier (Spec 4) ; les enums
  fermés `S5-03` ; les constantes de grille et le tableau de profils, seules sources des dimensions de
  connecteurs (`R-EN-38` : le descripteur ne redéclare jamais width/clearance).

**Cibles de test :**
- (jest-lua pur) `require` de chaque `Declarations/*` réussit sous std `expedition-pure` (preuve de
  pureté : aucun global interdit).
- (jest-lua pur) chaque valeur des 5 profils est numérique/bornée ; `corridorFamilies` ⊆ enum
  `ConnectorProfile` ; `SHAFT_V.vertical == true`, `WATER_S.aquatic == true`.
- (jest-lua pur) `GRID_STEP > 0`, `FLOOR_HEIGHT` multiple de `GRID_STEP` (cohérence §26/`R-EN-41`).
- (compile `--!strict`) `ModuleDescriptor.luau` type-check sans erreur ; empreinte fixe §31 (champs
  optionnels = `{}`, jamais `nil` implicite).

**Points de commit :**
- `feat(content): type ModuleDescriptor pur (§31, Annexe B)`
- `feat(content): enums MechanismKind/HazardFamily/EnemyFamily (S5-03, amendement A1)`
- `feat(content): Declarations GridConfig + ConnectorProfiles (S5-06/07, R-EN-35/36/41)`

**Critère de sortie :** les types et Declarations existent, `--!strict`, en-tête de traçabilité,
`selene src/shared` propre sous std pure ; l'amendement A1/A2/A4 est ratifié et référencé. Prêt pour
le linter.

---

### Task C2 : Linter de descripteur (pur) + suite positive/négative par règle

Ordre §10.2 : **la porte d'abord** (TDD). Écrite **avant** tout module. Aligne sur le style du
validateur (Spec 1) : violation = résultat normal, entrée malformée = `assert` (`VC-10/50`).

**Files :**
- Create `src/shared/Modules/Linter/init.luau` (`lintDescriptor(descriptor) -> { ok: boolean,
  violations: { Violation } }`, itère uniquement des listes ordonnées `ipairs`, `R-RBX-03`/`VC-33`).
- Create `tests/modules/linter.spec.luau`.

**Interfaces :**
- **Consomme :** `Types/ModuleDescriptor`, `Declarations/{Enums,GridConfig,ConnectorProfiles}`
  (C1), un utilitaire d'intersection AABB pur (interne au linter).
- **Produit :** la fonction pure `lintDescriptor` — porte descripteur consommée par
  `ModuleBuilderRegistry` (C10) et par le test paramétré du catalogue ; chaque violation porte un
  **code stable** `R-MOD-xx` (motif `VC-46`).

**Cibles de test** (jest-lua **pur**, un cas conforme + un cas fautif ciblé par règle, `VC-54`) :
- `R-MOD-01` : descripteur portant toutes les sections §31 (types présents) ↔ section manquante.
- `R-MOD-02` : `gridBounds` multiple entier de `GridConfig.GRID_STEP` ↔ borne non multiple.
- `R-MOD-03` : chaque `connector.localCFrame.pos` **dans** `gridBounds` ↔ connecteur hors box.
- `R-MOD-04` : `connector.profile ∈ ConnectorProfile` (enum fermé) ↔ profil inconnu / attribut de
  matching hors enum (`R-EN-38`).
- `R-MOD-07` : aucun `hazardSlot` ne chevauche un `reservedTraversalVolume` (intersection AABB,
  `R-EN-05`) ↔ chevauchement.
- `R-MOD-08` : chaque `lootSlot.class == "HEAVY"` a `heavyReachable == true` **et** est contenu dans
  un `navigationVolume` marqué portage ↔ HEAVY non atteignable.
- `R-MOD-09` / `R-MOD-13` : `schemaVersion == CURRENT_SCHEMA_VERSION`, présent et numérique ↔
  absent / autre version (refus, jamais migration silencieuse).
- `R-MOD-12` : `runtimeMetadata.instanceBudget > 0` et cohérent avec le nb de slots/volumes (borne) ↔
  budget nul ou incohérent.
- `R-MOD-14` : `category == "CAMP"` ⇒ 2+ connecteurs, `roomFunction == "CAMP"`, pas de `hazardSlots`/
  `enemySlots` (zone sûre `R-GD-20`) ↔ camp avec piège.
- `R-MOD-15` : `variant ∈ ModuleVariant` (`R-GD-66`) ↔ variant inconnu.
- Contrats : `category == "ROOM"` ⇒ `roomFunction` présent et ∈ `RoomFunction` ; `connectorId` unique
  dans le module ; `slotId` unique par catégorie de slot — chacun un positif + un négatif.

**Points de commit :**
- `test(content): suite linter descripteur positif/négatif par règle (R-MOD, VC-54)` (rouge d'abord)
- `feat(content): lintDescriptor pur (R-MOD-01..15, S5-18)`

**Critère de sortie :** tous les tests par règle verts ; `selene` propre sous std pure (le linter
n'utilise aucun global interdit) ; `lintDescriptor` prêt à garder le catalogue.

---

### Task C3 : `ModuleKit` — helpers et squelette de couture `Rig/Visual/Collision`

Ordre §10.3. Fournit `applyDescriptor` (dérive le `Rig/` mécaniquement, `S5-04`) et le contrat de
couture `buildRig`/`buildVisual`/`buildCollision` (`S5-17`). Première zone `models/` (API Roblox).

**Files :**
- Create `models/ModuleKit.luau` (`makePart` [force `Anchored=true`, `R-MOD-11`], `makeAttachment`,
  `makeVolumePart` [Part invisible taggée via CollectionService], `applyDescriptor(desc) -> Model`
  [pose chaque connecteur en `Attachment` au `localCFrame`, chaque volume en Part dimensionnée, écrit
  les `Attributes` d'auto-description `R-MOD-01`], `buildRig` générique).

**Interfaces :**
- **Consomme :** `Types/ModuleDescriptor`, `Declarations/GridConfig` (conversion pas de grille →
  studs via `GRID_STEP`, `S5-05`), API Roblox (`Instance`, `CFrame`, `Vector3`, `CollectionService`).
- **Produit :** la structure normative du `Model` (§3.4) — `PrimaryPart = Rig/Origin` (`S5-15`),
  dossiers `Rig/{Connectors,NavigationVolumes,ReservedTraversalVolumes,Slots,WaterVolumes,
  LightVolumes,SoundVolumes}`, `Visual/`, `Collision/` ; tags CollectionService (`NavVolume`,
  `ReservedTraversal`, `HazardTelegraph`…) ; `buildRig` **identique pour tous les modules** (`S5-17`)
  que chaque builder réutilise. Le `Visual/` reste vide (rempli par le builder du module).

**Cibles de test :**
- (instanciation Studio/doublure) `applyDescriptor(desc)` sur un descripteur minimal valide produit
  un `Model` avec `PrimaryPart == Rig/Origin`, tous les Attachments de connecteurs au bon
  `localCFrame`, tous les volumes dimensionnés et taggés, `Attributes` reflétant le descripteur.
- (instanciation) toute Part créée par `makePart` est `Anchored == true` (`R-MOD-11`) et, si
  invisible/volume, `CanCollide == false`.
- (couture) `Rig/`, `Visual/`, `Collision/` présents ; `Rig/` ne dépend d'aucun contenu de `Visual/`.

**Points de commit :**
- `feat(models): ModuleKit — makePart/makeAttachment/makeVolumePart ancrés (R-MOD-11)`
- `feat(models): applyDescriptor + squelette couture Rig/Visual/Collision (S5-04/14/15/17)`

**Critère de sortie :** `applyDescriptor` dérive un `Rig/` complet et auto-descriptif à partir du
seul descripteur, sans donnée métier dans le builder (`S5-02`) ; couture en place pour C4.

---

### Task C4 : Modules de base — chaîne de bout en bout (`CAMP`, couloir `DOOR_M`, `HUB`)

Ordre §10.4. Trois modules qui **exercent toute la chaîne** descripteur → `lintDescriptor` → builder
→ linter d'instanciation, avant de produire le catalogue en volume.

**Files :**
- Create `src/shared/Modules/catalog/camp/CAMP_MAYA_01.luau` (#1, `R-MOD-14`, `R-GD-20`).
- Create `src/shared/Modules/catalog/corridors/CORRIDOR_DOOR_M_MAYA.luau` (#24, `R-EN-39`).
- Create `src/shared/Modules/catalog/rooms/HUB_MAYA_DRY_01.luau` (#3, hub 3-4 branches `R-GD-26`).
- Create `models/builders/camp/CAMP_MAYA_01.builder.luau`,
  `models/builders/corridors/CORRIDOR_DOOR_M_MAYA.builder.luau`,
  `models/builders/rooms/HUB_MAYA_DRY_01.builder.luau` (chacun `buildRig`/`buildVisual`/
  `buildCollision`, `S5-17`).

**Interfaces :**
- **Consomme :** `Types/ModuleDescriptor`, `Declarations/{Enums,GridConfig,ConnectorProfiles}`,
  `Linter` (C2), `ModuleKit` (C3).
- **Produit :** trois descripteurs auto-descriptifs valides ; le patron **descripteur→builder** de
  référence réutilisé par C5-C9 ; le couloir démontre l'élasticité `S5-08` (builder accepte une
  **longueur**, étire `Visual/` + `NavigationVolume` entre connecteurs ; `gridBounds` minimal au
  descripteur).

**Cibles de test :**
- (pur) les 3 descripteurs passent `lintDescriptor` sans violation ; `CAMP_MAYA_01` satisfait
  `R-MOD-14` (0 hazard/enemy slot, `roomFunction == "CAMP"`, 2+ connecteurs).
- (instanciation) `build(desc)` de chacun passe le linter d'instanciation embryonnaire (tout
  `Anchored` `R-MOD-11`, décor `CanCollide=false` `R-MOD-05`, collisions en `Collision/` `R-MOD-06`,
  `PrimaryPart=Rig/Origin`, `Attributes` conformes).
- (élasticité) `CORRIDOR_DOOR_M_MAYA.build(desc, length)` produit un `NavigationVolume` continu pour
  ≥2 longueurs distinctes, connecteurs `DOOR_M` inchangés (`R-EN-39`, `S5-08`).

**Points de commit :**
- `feat(content): descripteurs CAMP/CORRIDOR_DOOR_M/HUB (chaîne de bout en bout)`
- `feat(models): builders CAMP/CORRIDOR_DOOR_M/HUB + couloir élastique (S5-08)`

**Critère de sortie :** la chaîne complète est prouvée sur 3 modules de catégories différentes
(CAMP/CORRIDOR/ROOM) ; patron figé pour la production de masse.

---

### Task C5 : Salles standard (traversal, combat, 5 puzzles, treasure, rest, secret, boss, sanctuary)

Ordre §10.5 (partie standard). Produit les salles non-signature du catalogue §5.1 : #2, #4-#20
(hors #3 déjà fait). Inclut les **5 puzzles** (#10-#14) et couvre les variants restants.

**Files :** pour chaque module, un descripteur `src/shared/Modules/catalog/rooms/<id>.luau` + un
builder `models/builders/rooms/<id>.builder.luau` :
- `ENTRANCE_MAYA_DRY_01` (#2, létalité réduite prof.0 `R-GD-56`), `HUB_MAYA_OVERGROWN_01` (#4),
  `TRAVERSAL_MAYA_DRY_01` (#5), `TRAVERSAL_MAYA_WET_01` (#6, `WaterVolumes`+`WATER_S`, nage),
  `TRAVERSAL_MAYA_VERT_01` (#7, 2×`SHAFT_V`, `R-GD-66`), `COMBAT_MAYA_DRY_01` (#8, 3×EnemySlot
  GUARDIAN), `COMBAT_MAYA_RUINED_01` (#9), `PUZZLE_WATER_MAYA_WET_01` (#10, `WATER_VALVE`),
  `PUZZLE_COUNTERWEIGHT_MAYA_DRY_01` (#11), `PUZZLE_SYMBOLS_MAYA_DRY_01` (#12),
  `PUZZLE_BRIDGE_MAYA_RUINED_01` (#13, 2×DOOR_M séparés par `GAP`), `PUZZLE_ELEVATOR_MAYA_DRY_01`
  (#14, `HEAVY_REQUIRED`, route porteur), `TREASURE_MAYA_DRY_01` (#15), `TREASURE_HEAVY_MAYA_RUINED_01`
  (#16, LootSlot HEAVY `heavyReachable=true`), `REST_MAYA_OVERGROWN_01` (#17),
  `SECRET_MAYA_OVERGROWN_01` (#18, LootSlot caché `R-RBX-12`), `BOSS_MAYA_RUINED_01` (#19, EnemySlot
  BOSS, arène), `SANCTUARY_MAYA_SIGNATURE_01` (#20 — variant SIGNATURE mais salle « simple »,
  LootSlot RELIC `R-GD-27`).

**Interfaces :**
- **Consomme :** patron C4, `Linter`, `ModuleKit`, enums de slot `S5-03` (`MechanismKind`/
  `HazardFamily`/`EnemyFamily`), `ConnectorProfiles`. Les `MechanismSlot`/`HazardSlot`/`EnemySlot`/
  `LootSlot` **référencent** les props/mécanismes de C8 par `kind`/`family`/`class` (pas de géométrie
  de prop ici).
- **Produit :** les descripteurs déclarant les slots typés (dont les 5 `MechanismKind`), les
  `WaterVolumes` (nage), les liaisons de verbes (§2.3 : `GAP` pour le pont, `HEAVY_REQUIRED` pour
  l'ascenseur) ; couverture des variants DRY/WET/OVERGROWN/RUINED.

**Cibles de test :**
- (pur) chaque descripteur passe `lintDescriptor` ; en particulier `R-MOD-08` sur #16 (HEAVY
  atteignable), `R-MOD-07` sur les salles à HazardSlot (#9…) — aucun chevauchement avec un
  `ReservedTraversalVolume`.
- (pur, inventaire partiel) les 5 `MechanismKind` apparaissent (#10-#14) ; les `RoomFunction` sont
  valides (contrat ROOM⇒roomFunction).
- (instanciation) ≥1 salle par sous-type passe le linter d'instanciation (`R-MOD-05/06/11/12`).

**Points de commit :** un commit par petit lot cohérent (p.ex. `feat(content): salles traversal +
combat (descripteurs + builders)`, `feat(content): 5 puzzles (WATER_VALVE..SYMBOLS) descripteurs +
poses`, `feat(content): treasure/rest/secret/boss/sanctuary`).

**Critère de sortie :** toutes les salles standard passent le linter pur ; les 5 puzzles et tous les
variants standard sont représentés.

---

### Task C6 : Salles signature (coûteuses, en dernier — `R-AT-11`)

Ordre §10.5 (partie signature). Les salles mémorables §5.1 #21-#23 (avec #20 déjà en C5, total 4
SIGNATURE, dans la fourchette 3-5 `R-GD-67`). Produites après les salles standard car les plus
coûteuses en modélisation.

**Files :** descripteur + builder pour :
- `SIG_FLOODED_GALLERY_MAYA_01` (#21, 2×GALLERY_L + WATER_S, grande galerie inondée),
- `SIG_COLLAPSING_STAIR_MAYA_01` (#22, 2×SHAFT_V + DOOR_M, grand escalier vertical),
- `SIG_JAGUAR_THRONE_MAYA_01` (#23, GALLERY_L + DOOR_M, EnemySlot, décor mémorable).

**Interfaces :**
- **Consomme :** patron C4, `Linter`, `ModuleKit`, profils `GALLERY_L`/`SHAFT_V`/`WATER_S`.
- **Produit :** 3 descripteurs `variant = SIGNATURE` (#21-#23) portant la variation interne
  obligatoire du thème (`R-GD-66`), avec `runtimeMetadata.instanceBudget` plus élevé mais **tenant
  dans la part Structure/Décoration** de `Budgets` (§8).

**Cibles de test :**
- (pur) chaque signature passe `lintDescriptor` ; `variant == "SIGNATURE"` (`R-MOD-15`).
- (pur) `runtimeMetadata.instanceBudget` cohérent (`R-MOD-12`) et compatible avec la répartition de
  budget (§8, `R-EN-26/28`).
- (inventaire) le catalogue compte 3-5 SIGNATURE (`R-GD-67`) — vérifié en C10.

**Points de commit :** `feat(content): 4 salles signature MAYA (R-GD-66/67, R-AT-11)`.

**Critère de sortie :** 4 salles signature valides ; variation interne du thème démontrée ;
budgets respectés.

---

### Task C7 : Couloirs élastiques restants, shafts et adaptateurs

Ordre §10.6. Complète la topologie §5.1 : couloirs #25-#27, shafts #28-#29, adaptateurs #30-#31.
Garantit qu'aucun profil de connecteur n'est non appariable.

**Files :** descripteur + builder pour :
- `CORRIDOR_GALLERY_L_MAYA` (#25), `CORRIDOR_WATER_S_MAYA` (#26, aquatique),
  `CORRIDOR_SERVICE_S_MAYA` (#27),
- `SHAFT_V_MAYA_01` (#28, vertical bidirectionnel `R-EN-42`), `SHAFT_EXTRACTION_MAYA_01` (#29, puits
  d'extraction ; connecteur `SHAFT_V`, arête `DROP_ONLY` gérée hors module §4.3/§7.5),
- `ADAPTER_DOOR_M__GALLERY_L` (#30, `R-EN-37`), `ADAPTER_SHAFT_V__DOOR_M` (#31, vertical→horizontal).

**Interfaces :**
- **Consomme :** patron C4, élasticité C4/`S5-08`, `ConnectorProfiles`, `Linter`, `ModuleKit`.
- **Produit :** couverture complète des 5 profils côté couloirs ; shafts bidirectionnels garantis
  (`R-EN-42`/`INV-06`) ; adaptateurs à **exactement 2 connecteurs de profils différents** (`R-EN-37`).
  `ADAPTER_WATER_S__DOOR_M` **non** produit ici (`S5-11` — à la demande du générateur Spec 4).

**Cibles de test :**
- (pur) tous passent `lintDescriptor` ; chaque adaptateur a exactement 2 connecteurs de profils
  distincts.
- (pur, compatibilité §9.5) pour **chaque** profil, au moins un module **et** un couloir l'exposent ;
  chaque adaptateur relie deux profils déclarés.
- (instanciation) shaft élastique vertical et couloir aquatique produisent des `NavigationVolume`/
  `WaterVolumes` continus.

**Points de commit :** `feat(content): couloirs élastiques restants + shafts (R-EN-39/42)` ;
`feat(content): adaptateurs DOOR_M↔GALLERY_L, SHAFT_V↔DOOR_M (R-EN-37, S5-11)`.

**Critère de sortie :** 31 modules du catalogue existent ; aucun profil non appariable ; élasticité
et adaptation prouvées.

---

### Task C8 : Props — loot, `HEAVY`+`GripAttachment`, mécanismes, pièges, outils

Ordre §10.7. Chaque prop = mini-module (`PropDescriptor` pur + builder greybox), placé par l'atelier
dans un slot **du bon type**. Les props **référencent** `LootTable`/enums, ne les redéclarent pas.

**Files :** `PropDescriptor` sous `src/shared/Modules/props/<id>.luau` + builder
`models/props/<id>.builder.luau` pour :
- **Loot (§12 / `LootTable`) :** `LOOT_COIN`, `LOOT_GEM` (LIGHT), `LOOT_VASE`, `LOOT_MASK` (MEDIUM),
  `HEAVY_STATUE`, `HEAVY_CHEST`, `HEAVY_SARCOPHAGUS` (HEAVY, valeur A3), `RELIC_MAJOR` (RELIC).
- **Mécanismes (§9, 5 kinds) :** `MECH_WATER_VALVE`, `MECH_COUNTERWEIGHT`, `MECH_SYMBOLS`,
  `MECH_BRIDGE`, `MECH_ELEVATOR` — chacun avec états discrets en `Attributes` + `setState(model,value)`
  (`S5-10`, `R-EN-02/03`, movers par CFrame/Tween ancrés `R-RBX-10`).
- **Pièges (§10, 6 familles) :** `HZ_BREAKING_TILES`, `HZ_SPIKES`, `HZ_ARROWS`, `HZ_FALLING_BLOCKS`,
  `HZ_BOULDER`, `HZ_ROCKFALL` — chacun avec **volume de télégraphe** (taggé `HazardTelegraph`) +
  **volume létal** distincts (`S5-12`, `R-GD-57`).
- **Outils (§13) :** `TOOL_TORCH` (`PointLight`, compte au budget lumière `R-EN-26`), `TOOL_HEAL_KIT`,
  `TOOL_REVIVE_KIT`, `TOOL_KEY`.
- **Topologie :** `MECH_ONEWAY_DOOR` (porte à sens unique/raccourci `R-GD-28`/`INV-07`, géométrie
  seule).

**Interfaces :**
- **Consomme :** `Declarations/LootTable` (classe/valeur/poids — référencés, `R-GD-14`), enums `S5-03`,
  `ModuleKit`, `Declarations/Budgets` (budget lumière).
- **Produit :** chaque prop `HEAVY` porte un **`GripAttachment` gauche + droite** dans son `Rig/`
  (`S5-09`, `R-GD-73`, ancre stable au swap d'art) ; les mécanismes exposent leurs **poses d'état**
  (géométrie seule — le comportement/droit d'actionner est Spec 2/3) ; les pièges exposent télégraphe
  + zone létale (aucun greybox ne blesse par lui-même, `S5-12`).

**Cibles de test :**
- (pur) chaque `PropDescriptor` référence une entrée existante de `LootTable` (classe/valeur/poids
  cohérents) ; chaque mécanisme déclare un `kind ∈ MechanismKind` ; chaque piège un
  `family ∈ HazardFamily`.
- (instanciation) tout prop `Anchored` (`R-MOD-11`) ; `HEAVY` a exactement 2 `GripAttachment`
  (`S5-09`) ; chaque mécanisme : `setState` applique la transform et met à jour l'`Attribute` `State`
  (enum fermé) sur pièce ancrée (`R-RBX-10`) ; chaque piège a un volume `HazardTelegraph` **et** un
  volume létal distincts (`S5-12`) ; `TOOL_TORCH` ajoute exactement 1 source au budget lumière.

**Points de commit :** lots séparés — `feat(content): props loot LIGHT/MEDIUM/HEAVY/RELIC +
GripAttachment (S5-09)` ; `feat(content): 5 mécanismes greybox + poses d'état (S5-10)` ;
`feat(content): 6 pièges greybox télégraphe+létal (S5-12)` ; `feat(content): outils + oneway door`.

**Critère de sortie :** table §12 couverte, 5 mécanismes, 6 pièges, outils §13 et porte à sens unique
présents et instanciables ; `GripAttachment` sur tout `HEAVY`.

---

### Task C9 : Ennemis — 2 types + 1 boss (rig + hitbox greybox)

Ordre §10.8. Greybox = rig minimal + hitbox, **sans comportement** (IA/patrouille/attaque en Spec 3).

**Files :** `PropDescriptor` (ou descripteur d'ennemi) sous `src/shared/Modules/props/` +
builder `models/enemies/<id>.builder.luau` pour :
- `EN_GUARDIAN` (family GUARDIAN, humanoïde greybox + hitbox), `EN_AQUATIC` (family AQUATIC, créature
  d'eau), `BOSS_TEMPLE_GUARDIAN` (family BOSS, grand humanoïde pour arènes #19/#23).

**Interfaces :**
- **Consomme :** enum `EnemyFamily` (`S5-03`), `ModuleKit`, slots `EnemySlot` déclarés par les salles
  (#8/#9/#19/#23).
- **Produit :** un **rig minimal** (`R15`/`Humanoid` greybox ancré au spawn ou `Model`+`Humanoid`) +
  **hitbox** + `RootAttachment` (`S5-13`) ; le mode de combat (`R-GD-38`) est **donnée d'archétype**,
  pas propriété du greybox.

**Cibles de test :**
- (pur) chaque ennemi déclare `family ∈ EnemyFamily` ; correspond à un `EnemySlot.family` présent au
  catalogue (croisement inventaire).
- (instanciation) rig ancré (`R-MOD-11`), hitbox présente en `Collision/`, `RootAttachment` présent.

**Points de commit :** `feat(content): ennemis GUARDIAN/AQUATIC + boss (rig+hitbox, S5-13)`.

**Critère de sortie :** 2 types + boss instanciables ; chaque `EnemySlot.family` du catalogue a un
ennemi correspondant.

---

### Task C10 : `ModuleCatalog` + `ModuleBuilderRegistry` alignés 1:1 + tests d'inventaire/couverture

Ordre §10.9. Registres ordonnés (`VC-33`) ; le registre de builders est la **porte du linter**
(`S5-18`).

**Files :**
- Create `src/shared/Modules/ModuleCatalog.luau` (liste ordonnée `{ descriptor }` + index `byId`,
  jamais `pairs` `R-RBX-03`).
- Create `models/ModuleBuilderRegistry.luau` (`{ moduleId → builder }`, aligné 1:1 ; `build(id)`
  appelle `lintDescriptor` **avant** et le linter d'instanciation **après**, lève sur violation
  `R-MOD-10`).
- Create `tests/modules/catalog.spec.luau`.

**Interfaces :**
- **Consomme :** tous les descripteurs (C4-C9), tous les builders (C4-C9), `Linter` (C2), linter
  d'instanciation (C11 — dépendance croisée : embryon en C4, complet en C11).
- **Produit :** **le** point d'entrée que l'atelier consomme (Spec 4) — `ModuleCatalog` importable
  **sans API Roblox** (`R-AT-22`) ; le registre de builders pour le runtime (Spec 2/3).

**Cibles de test :**
- (pur, paramétré) **tout** `ModuleCatalog` passe `lintDescriptor` sans violation (critère de sortie
  §13.3).
- (pur, inventaire §9.4) 20-30 modules ; 3-5 SIGNATURE ; tous les variants (DRY/WET/OVERGROWN/RUINED/
  SIGNATURE) présents ; 5 puzzles distincts ; 6 familles de pièges ; 2 familles d'ennemis + 1 boss ;
  table §12 couverte par les props.
- (pur) enums fermés : chaque `profile`/`variant`/`category`/`roomFunction`/`kind`/`family` du
  catalogue ∈ enum d'Annexe B / `S5-03` (croisement avec `Declarations/Enums`).
- (pur) compatibilité connecteurs §9.5 ; alignement 1:1 `ModuleCatalog` ↔ `ModuleBuilderRegistry`
  (mêmes `moduleId`, même ordre).
- (pur, déterminisme) `require` d'un descripteur deux fois ⇒ tables profondément égales (§9.8).

**Points de commit :** `feat(content): ModuleCatalog + ModuleBuilderRegistry alignés 1:1 (VC-33,
S5-18)` ; `test(content): inventaire + couverture périmètre V1 + enums fermés (§9.4/9.5)`.

**Critère de sortie :** catalogue complet valide, inventaire vert, registres alignés, importable sans
API Roblox.

---

### Task C11 : Linter d'instanciation complet + intégration CI

Ordre §10.10 (partie linter). Deuxième moitié du linter — sur le `Model` construit (Studio /
doublure d'instanciation).

**Files :**
- Modify `models/ModuleBuilderRegistry.luau` (fonction `lintInstance(model, descriptor)` complète).
- Create/complete `tests/integration/module_build.spec.luau`.
- Modify `tools/ci.luau` (intégrer les tests de module + le grep de couture `S5-14`).

**Interfaces :**
- **Consomme :** `build(descriptor)` (C10), descripteur associé, tags CollectionService (C3).
- **Produit :** `lintInstance` vérifiant la géométrie réelle ; branchement CI (`lune run tools/ci`).

**Cibles de test** (instanciation Studio, ≥1 module par catégorie ROOM/CORRIDOR/ADAPTER/CAMP/SHAFT) :
- `R-MOD-03` : chaque `Attachment` de `Rig/Connectors/` géométriquement dans la bounding box réelle.
- `R-MOD-05` : toute Part de `Visual/` a `CanCollide == false` par défaut.
- `R-MOD-06` : toute Part `CanCollide == true` est **dans `Collision/`** (whitelist).
- `R-MOD-11` : **toute** Part/MeshPart du `Model` est `Anchored == true`.
- `R-MOD-12` : nombre réel d'instances ≤ `runtimeMetadata.instanceBudget`.
- `R-MOD-10` : une violation **échoue le build** (le linter est la porte).
- (couture) `PrimaryPart == Rig/Origin` ; `Rig/`/`Visual/`/`Collision/` présents (`S5-14/15`) ;
  `Attributes` du `Model` reflètent le descripteur (`R-MOD-01`).
- (CI) grep de couture `S5-14` : **aucune** référence à `.Visual` hors de `models/`.

**Points de commit :** `feat(models): linter d'instanciation complet (R-MOD-03/05/06/10/11/12)` ;
`chore(ci): intégrer linter de module + grep de couture au tools/ci`.

**Critère de sortie :** linter d'instanciation vert sur ≥1 module par catégorie ; grep de couture
propre ; CI intègre les deux moitiés du linter.

---

### Task C12 : Procédure de remplacement d'art `greybox→MeshPart` (Blender) + test de couture

Ordre §10.10 (partie couture) + §6. **Tâche dédiée** : rendre exécutable la couture `Model→MeshPart`
et **prouver** qu'un swap d'art ne touche jamais la logique (`S0-05`). Documente la procédure humaine
concrète et l'automatise côté test.

**Files :**
- Modify chaque `models/builders/**/<id>.builder.luau` pour exposer `buildVisual(desc) -> Instance`
  **isolable** (`S5-17`) — greybox aujourd'hui, `MeshPart(MeshId)` demain, changement **d'une ligne**.
- Create une doublure `models/builders/_MeshPartStub.luau` (stub `buildVisual` retournant un
  `MeshPart` factice aligné sur `Rig/Origin`).
- Complete `tests/integration/module_build.spec.luau` (test de couture §9.7).
- Documenter la **procédure humaine §6.2** (6 étapes) en en-tête de `models/ModuleKit.luau` ou dans
  un bloc `-- PROCEDURE SWAP D'ART` du builder de référence (pas de fichier `.md` séparé).

**Procédure concrète documentée (§6.2, `S5-14..17`) :**
1. Exporter le greybox instancié (`Rig/` + `Visual/`) en `.obj`/`.fbx` de référence dimensionnelle
   depuis Studio ; ouvrir dans Blender avec **origine Blender = (0,0,0) = `Rig/Origin`**.
2. Modéliser dans les bornes `gridBounds × GRID_STEP` (les dépasser casse `R-MOD-02/03`).
3. Importer dans Studio → `MeshPart` (`MeshId`), `Anchored=true`, `CanCollide=false`
   (`R-MOD-05`/`R-EN-46`).
4. **Remplacer le contenu de `Visual/`** par ce `MeshPart` ; ne toucher ni `Rig/` ni `Collision/`.
5. Enregistrer le `MeshId` dans `buildVisual(descriptor)` — **une seule ligne** (`S0-05`) ; le
   descripteur et `buildRig` ne changent pas.
6. Relancer le linter d'instanciation (C11) : revérifie `R-MOD-02/03/05/06/11/12`. Vert = art intégré
   sans régression.

**Interfaces :**
- **Consomme :** `build(descriptor)`, `buildRig`/`buildVisual` (C3/C4), linter d'instanciation (C11).
- **Produit :** garantie exécutable que **seul `buildVisual`** change au swap d'art ; `buildRig`
  (connecteurs, volumes, slots, `PrimaryPart`) reste **identique** avant/après (`S5-14/15/16/17`).

**Cibles de test :**
- (couture §9.7) `build(desc)` puis substitution de `buildVisual` par `_MeshPartStub` → le `Rig/`
  (Attachments de connecteurs, volumes, slots, `localCFrame`, `PrimaryPart`) est **profondément
  identique** avant/après ; le linter d'instanciation reste vert.
- (grep) aucune référence à `.Visual` hors de `models/` (renforce `S5-14`).

**Points de commit :** `feat(models): couture buildVisual isolable + procédure swap d'art (§6, S5-17)`
; `test(content): test de couture greybox→MeshPart sans régression du Rig (§9.7, S0-05)`.

**Critère de sortie :** le test de couture prouve qu'échanger `buildVisual` (greybox → MeshPart stub)
laisse le `Rig/` identique ; la procédure humaine §6.2 est documentée dans le code.

---

## Self-Review (couverture des critères de sortie du spec §13)

1. `Types/ModuleDescriptor.luau`, `Declarations/{GridConfig,ConnectorProfiles}.luau` + enums `S5-03`,
   `--!strict`, en-têtes de traçabilité → **C1** ✅
2. Catalogue complet (20-30 modules, 31 prévus, 3-5 signature, tous variants) ; props table §12 ;
   5 mécanismes ; 6 pièges ; 2 ennemis + boss ; outils §13 → **C4-C10** ✅
3. `lintDescriptor` vert sur tout le catalogue + suite positive/négative par règle (`VC-54`) →
   **C2, C10** ✅
4. Linter d'instanciation ≥1 module/catégorie (Anchored `R-MOD-11`, décor `CanCollide=false`
   `R-MOD-05`, whitelist `R-MOD-06`, budget `R-MOD-12`, couture) → **C11** ✅
5. Test de couture : swap `buildVisual` greybox→MeshPart, `Rig/` identique (`S0-05`, §6) → **C12** ✅
6. Inventaire + couverture périmètre V1 (§9.4) + compatibilité connecteurs (§9.5) → **C10** ✅
7. `selene`/`stylua --check`/`lune run tools/ci` verts, linter intégré CI, grep couture propre → **C11** ✅
8. `ModuleCatalog` importable par l'atelier **sans API Roblox** (`R-AT-22`, std `expedition-pure`) →
   **C1-C2, C10** ✅
9. Dualité descripteur pur / builder API Roblox (`S5-02`) → **transverse C1-C10** ✅
10. Amendement A1/A2/A3/A4 ratifié avant encodage (`R-EN-52`) → **prérequis C1** ✅

## Critère de sortie du bloc

Le bloc « Contenu & 3D » est **fini** quand, sur une machine avec la toolchain Spec 0 :

- **Linter de module vert** : `lintDescriptor` (pur, jest-lua) passe sur tout `ModuleCatalog` **et** la
  suite positive/négative par règle `R-MOD-01..15` est verte ; le linter d'instanciation passe sur
  ≥1 module par catégorie ; `lune run tools/ci` (selene → stylua --check → jest-lua + grep de couture)
  est vert.
- **Catalogue greybox jouable** : les 20-30 modules (31 prévus, 4 signature), props, 5 mécanismes,
  6 pièges, 2 ennemis + boss et outils s'instancient via `ModuleBuilderRegistry`, tout `Anchored`,
  décor sans collision, budgets respectés — assemblables et parcourables en Studio.
- **Couture `Model→MeshPart` démontrée** : le test de couture prouve qu'échanger `buildVisual`
  (greybox → MeshPart stub) laisse le `Rig/` (connecteurs, volumes, slots, `PrimaryPart`) identique —
  remplacement d'art « une ligne » sans régression (`S0-05`, §6).
- **Prêt pour Spec 4** : `ModuleCatalog` importable sans dépendance API Roblox (`R-AT-22`).
