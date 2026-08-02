# Spec 5 — Contenu & 3D (greybox auto-descriptif)

> **Statut :** proposé · **Date :** 2026-08-02 · **Auteur :** préparation de session
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) (v2.0) — §7, §9, §10, §11,
> §12, §13, §25.3-25.5, §31, §32, §57, Annexe B.
> **Rôle de ce document :** spec d'**exécution** du bloc « Contenu & 3D » de la roadmap maître
> (Spec 0, § 8, ligne 5). Il définit **comment produire** le catalogue complet des modules, props et
> ennemis en **greybox Luau low-poly**, leur **format auto-descriptif** (§31), la **couture de
> remplacement d'art** `Model→MeshPart`, les **slots typés** et le **linter de module**
> (`R-MOD-01..15`).
> **Dépend de :** **Spec 0** (toolchain rokit, `Declarations/`, structure dépôt, couture 3D,
> selene, jest-lua) et **Spec 1** (`Types/`, `Enums.luau`).
> **Consommé par :** **Spec 4 — Atelier** (`§ 56`). Le générateur/harnais/placement de la Spec 4
> **lit les descripteurs** produits ici ; ils ne sont **pas** respécifiés dans ce document.
> **Ce document ne redéfinit aucun design.** Il cite les identifiants et décrit l'implémentation.

---

## 1. En-tête et positionnement

| Champ | Valeur |
|---|---|
| Bloc roadmap | Spec 5 — Contenu & 3D |
| Ordre de construction doc (§58) | Livrables **11 et 12** (« Contenu : modules, variantes, salles signature, pièges, ennemis, boss » puis « Décoration ») |
| Livre seul & prouvé ? | **Code oui** (builders + descripteurs + linter, tests jest-lua verts) — la qualité artistique finale relève du **remplacement d'art** humain (Spec 0, §1.3.2) |
| Dépendance humaine | Remplacement du greybox par de vrais MeshParts (Blender) ; jugement de silhouette/lisibilité (`R-AT-11`) |
| Préfixe de décision | `S5-xx` |

**Rappel de cadrage (Spec 0, §1.2) :** toute la 3D est présente **dès le départ en placeholder
greybox low-poly, générée par code**, derrière une couture permettant de remplacer l'art plus tard
**sans toucher à la logique**. Ce spec est la réalisation concrète de cette contrainte pour le
contenu.

**Rappel de séparation de responsabilités.** Deux artefacts distincts par module (voir §3) :

- le **descripteur** — table Luau **pure** (zéro API Roblox, `R-AT-22`), source de vérité lue par
  l'atelier (Spec 4) et vérifiée par le linter pur ;
- le **builder** — fonction Luau **API Roblox** qui consomme le descripteur et instancie un `Model`
  greybox **auto-descriptif** (`R-MOD-01`) au chargement en jeu / Studio.

Cette dualité concilie `R-AT-22` (atelier pur) et `R-MOD-01` (prefab auto-descriptif) : l'atelier ne
touche **jamais** au `Model`, il ne lit que le descripteur ; le `Model` porte à l'instanciation
toutes ses métadonnées en `Attributes`/`Attachments` pour rester lisible en Studio.

---

## 2. Objectif et périmètre V1

### 2.1 Périmètre exact (§57)

| Domaine | Quota V1 | Référence |
|---|---|---|
| Thème | **1** — `MAYA` (temple maya), avec **variation interne obligatoire** | `R-GD-25`, `R-GD-66` |
| Modules | **20 à 30**, dont **3 à 5 salles signature** | §57, `R-GD-67` |
| Archétypes | **2** — `FLOODED_TEMPLE`, `MECHANICAL_TRAPS` | §57, `R-GD-… §7.3` |
| Puzzles | **5** — eau (vanne), contrepoids, symboles, pont/levier, ascenseur | §57, §9.4 |
| Pièges | **6** — dalles cassantes, pics, flèches, chute de blocs, boule géante, éboulement | `R-GD-37`, §10 |
| Ennemis | **2 types + 1 boss** | `R-GD-39` |
| Verbes garantis par les modules | marche, sprint, saut, escalade/échelle, nage | §57, `R-GD-32/34` |
| Variants exigés | `DRY`, `WET`, `OVERGROWN`, `RUINED`, `SIGNATURE` | `R-GD-66`, Annexe B |

### 2.2 Choix de thème et d'archétypes — `S5-01`

`S5-01` — Thème V1 = **`MAYA`**. Deux archétypes : **`FLOODED_TEMPLE`** (l'exemple normatif §25.2,
mécanique d'eau centrale) et **`MECHANICAL_TRAPS`** (pièges mécaniques dominants, §7.3). Motif : le
premier exerce `WATER_S`/nage/`WaterVolumes`/vanne ; le second exerce la majorité des `HazardSlots` et
des puzzles mécaniques. Ensemble ils couvrent les cinq variants et les cinq puzzles sans thème
supplémentaire. Ces deux archétypes vivent en **données** dans `Declarations/Archetypes.luau`
(Spec 0, §4.1) — ce spec ne fait que **fournir les modules qu'ils consomment**.

### 2.3 Catalogue de verbes → familles de modules (`R-GD-32`)

Chaque verbe **impose** une famille de modules qui garantit les conditions de son usage. C'est la
règle de traçabilité de ce spec :

| Verbe | Garanti par | Contrainte de liaison (§25.4) |
|---|---|---|
| Marche / sprint / saut | tout module (sol `NavigationVolume`) | `HORIZONTAL` |
| Escalade / échelle | `SHAFT_V_MAYA`, salles verticales signature | `VERTICAL_UP` + `VERTICAL_DOWN` (bidirectionnel garanti `R-GD-34`, `INV-06`) |
| Nage | modules à `WaterVolumes` + connecteurs `WATER_S` | `AQUATIC` |
| Pont à reconstruire | `PUZZLE_BRIDGE_*` + prop `MECH_BRIDGE` | `GAP` (franchi une fois `BRIDGE_BUILT`) |
| Ascenseur antique | `PUZZLE_ELEVATOR_*` + prop `MECH_ELEVATOR` | `VERTICAL_*` + `HEAVY_REQUIRED` (pilier du graphe porteur) |

### 2.4 Hors périmètre de ce spec

- Le **générateur, le placement, la fermeture de boucle, le harnais** → Spec 4.
- Le **runtime des mécanismes/pièges/ennemis** (machines à états, réseau, IA) → Spec 2 (`P0`) et
  Spec 3 (`MVP-1`). Ce spec fournit la **géométrie greybox + les slots + les hitboxes** que ce
  runtime pilote, pas le comportement.
- **Décoration finale, polish mobile** → livrable 12 (couvert ici seulement par `DecorationSlots`
  et le budget dégradable `R-EN-27`).
- **Art final** (MeshParts Blender) → humain (§6 décrit la couture, pas l'art).

---

## 3. Format de module auto-descriptif (§31)

### 3.1 Les deux artefacts d'un module

```
Un module = 1 descripteur pur   +   1 builder API Roblox
            (source de vérité)      (consomme le descripteur → Model greybox)
```

`S5-02` — **Le descripteur est la source de vérité unique du module.** Le builder ne déclare **aucune
donnée métier** : dimensions, positions de connecteurs, volumes et slots proviennent **tous** du
descripteur. Cela garantit que l'atelier (qui ne lit que le descripteur) et le jeu (qui instancie via
le builder) partagent exactement la même vérité — reprise du principe P2/P3 de la Spec 0.

### 3.2 Le type `ModuleDescriptor` (pur, `Types/`)

Défini dans `src/shared/Types/ModuleDescriptor.luau` (Spec 1 fournit `Types/` ; ce spec y ajoute ce
fichier). Reflet exact de l'arbre §31, en `--!strict`, n'utilisant que les enums d'`Annexe B` :

```lua
--!strict
-- Implémente §31 (R-MOD-01..15), Annexe B. Type PUR — aucune API Roblox.
export type Vec3 = { x: number, y: number, z: number }   -- pas de Vector3 (pur)
export type GridBounds = { min: Vec3, max: Vec3 }          -- en pas de grille (R-MOD-02)

export type Connector = {
    connectorId: string,               -- unique dans le module
    profile: Enums.ConnectorProfile,   -- DOOR_M | GALLERY_L | SHAFT_V | WATER_S | SERVICE_S
    localCFrame: { pos: Vec3, look: Vec3, up: Vec3 }, -- ancre + orientation locale (R-EN-36)
    schemaVersion: number,             -- porté aussi par l'Attachment (§31 exemple)
}

export type Volume = { center: Vec3, size: Vec3 }  -- boîte alignée, coords locales module

export type MechanismSlot = { slotId: string, kind: Enums.MechanismKind, center: Vec3, size: Vec3 }
export type HazardSlot     = { slotId: string, family: Enums.HazardFamily, center: Vec3, size: Vec3 }
export type EnemySlot      = { slotId: string, family: Enums.EnemyFamily, center: Vec3 }
export type LootSlot       = { slotId: string, class: Enums.LootClass, center: Vec3,
                               heavyReachable: boolean }   -- pré-flag pour R-MOD-08
export type DecorationSlot = { slotId: string, center: Vec3, size: Vec3, tier: number } -- tier = ordre de dégradation R-EN-27

export type ModuleDescriptor = {
    schemaVersion: number,             -- R-MOD-13, obligatoire dès le 1er module
    moduleId: string,
    category: Enums.ModuleCategory,    -- ROOM | CORRIDOR | ADAPTER | CAMP | SHAFT
    theme: string,                     -- "MAYA" en V1 ; ne participe PAS au matching (R-EN-38)
    variant: Enums.ModuleVariant,      -- R-MOD-15 : DRY|WET|OVERGROWN|RUINED|SIGNATURE
    roomFunction: Enums.RoomFunction?, -- requis si category == ROOM ou CAMP
    gridBounds: GridBounds,
    connectors: { Connector },
    navigationVolumes: { Volume },
    reservedTraversalVolumes: { Volume },
    mechanismSlots: { MechanismSlot },
    hazardSlots: { HazardSlot },
    enemySlots: { EnemySlot },
    lootSlots: { LootSlot },
    decorationSlots: { DecorationSlot },
    waterVolumes: { Volume },          -- optionnel : {} si aucun (empreinte fixe §31)
    lightVolumes: { Volume },
    soundVolumes: { Volume },
    runtimeMetadata: {                 -- R-MOD-12
        instanceBudget: number,        -- nb d'instances que le builder DOIT respecter
        estimatedTriangles: number,
        estimatedCost: number,
    },
}
```

`S5-03` — Enums nouveaux à ajouter en **Annexe B via amendement** (`R-EN-52`) et à encoder dans
`Declarations/Enums.luau` : `MechanismKind = "WATER_VALVE" | "ELEVATOR" | "BRIDGE" | "COUNTERWEIGHT"
| "SYMBOLS"`, `HazardFamily = "BREAKING_TILES" | "SPIKES" | "ARROWS" | "FALLING_BLOCKS" | "BOULDER"
| "ROCKFALL"`, `EnemyFamily = "GUARDIAN" | "AQUATIC" | "BOSS"`. Ces enums sont **fermés** ;
`combatMode`, `theme`, direction, difficulté **ne participent pas** au matching (`R-EN-38`).

### 3.3 Où vivent les descripteurs

Les descripteurs sont **purs** : ils vivent sous `src/shared/` pour être importables par l'atelier
(`R-AT-22`) **et** par la couche d'instanciation runtime, sans jamais dépendre de l'API Roblox.

```
src/shared/Modules/
├── ModuleDescriptor type   → (déclaré dans src/shared/Types/)
├── catalog/                 -- descripteurs purs, un fichier = un module
│   ├── camp/CAMP_MAYA_01.luau
│   ├── rooms/HUB_MAYA_DRY_01.luau
│   ├── corridors/CORRIDOR_DOOR_M_MAYA.luau
│   ├── adapters/ADAPTER_DOOR_M__GALLERY_L.luau
│   └── shafts/SHAFT_V_MAYA_01.luau
├── ModuleCatalog.luau       -- registre ordonné : { moduleId → descriptor } (ipairs-safe, VC-33)
└── Linter/                  -- linter pur de descripteur (§7), testé jest-lua
```

`ModuleCatalog.luau` expose **une liste ordonnée** (jamais itérée par `pairs`, `R-RBX-03`) +
un index `byId`. C'est **le** point d'entrée que l'atelier consomme (Spec 4).

### 3.4 Encodage greybox : le builder et le `Model` auto-descriptif

Les builders vivent sous `models/` (dossier prévu Spec 0, §4). Ils dépendent de l'API Roblox et ne
sont **jamais** importés par l'atelier.

```
models/
├── ModuleKit.luau           -- helpers : makePart, makeAttachment, makeVolumePart, applyDescriptor, seam
├── builders/                -- un builder par module : (descriptor) -> Model
│   ├── rooms/HUB_MAYA_DRY_01.builder.luau
│   └── ...
├── props/                   -- builders de props (loot, heavy, mechanisms, hazards, tools)
├── enemies/                 -- builders d'ennemis + boss (rig + hitbox greybox)
└── ModuleBuilderRegistry.luau  -- { moduleId → builder }, aligné 1:1 sur ModuleCatalog
```

**Structure normative du `Model` produit** (la couture — voir §6) :

```
Model  «HUB_MAYA_DRY_01»               -- PrimaryPart = Rig/Origin
│  Attributes (auto-description R-MOD-01) :
│    SchemaVersion, ModuleId, Category, Theme, Variant, RoomFunction,
│    GridBoundsMin, GridBoundsMax, InstanceBudget
├── Rig/                     ← ANCRES LOGIQUES · l'artiste n'y touche JAMAIS
│   ├── Origin (Part, invisible, Anchored, CanCollide=false)  -- PrimaryPart stable
│   ├── Connectors/          -- 1 Attachment par connecteur
│   │     Connector_NorthEntrance  Attributes { Profile, ConnectorId, SchemaVersion }
│   ├── NavigationVolumes/   -- Parts invisibles taggées (CollectionService "NavVolume")
│   ├── ReservedTraversalVolumes/  (tag "ReservedTraversal")
│   ├── Slots/               -- Attachments : Mechanism_/Hazard_/Enemy_/Loot_/Decoration_
│   ├── WaterVolumes/  ├── LightVolumes/  ├── SoundVolumes/
├── Visual/                  ← GREYBOX REMPLAÇABLE · seul dossier que l'art remplace
│   └── … Parts/Wedges low-poly, Anchored, CanCollide=false
└── Collision/               ← hitboxes explicites (whitelist R-MOD-06), Anchored, CanCollide=true
```

`S5-04` — **Le `Rig/` est dérivé mécaniquement du descripteur** par `ModuleKit.applyDescriptor`
(pose chaque `Attachment` au `localCFrame`, chaque volume comme `Part` invisible dimensionnée). Il
n'est **jamais écrit à la main**. Le `Visual/` est le seul contenu propre au builder greybox.
Conséquence : swap d'art = remplacer `Visual/`, `Rig/` intact (§6).

`S5-05` — Tous les repères (`localCFrame`, `center`, `gridBounds`) sont exprimés **en local, relatifs
à `Rig/Origin`**, en **pas de grille** pour `gridBounds` (`R-MOD-02`) et en studs pour les volumes.
Le pas de grille est une constante partagée `Declarations/GridConfig.luau` — `S5-06` fixe la valeur
de départ à **4 studs** (`GRID_STEP`, `[À CALIBRER]`) et l'étage à **12 studs** (`FLOOR_HEIGHT`),
cohérent avec `R-EN-41` (grille 3D à pas fixe, étages discrets).

---

## 4. Profils de connecteurs (§25.5)

### 4.1 Enum fermé et clé discrète

Les cinq profils (`R-EN-35`, Annexe B) sont la **clé discrète unique** de matching, comme une prise
électrique. Le profil **implique** dimensions, orientation locale, marge de dégagement et familles de
couloirs compatibles (`R-EN-36`) — jamais déclarées librement sur un module.

`S5-07` — Ces implications vivent en **données** dans `Declarations/ConnectorProfiles.luau` (nouveau
fichier de la couche data-driven, Spec 0 §4.1) :

```lua
--!strict
-- Implémente R-EN-35/36/37/38, §25.5, Annexe B. Data pure.
return {
    DOOR_M    = { width = 8,  height = 12, clearance = 2, corridorFamilies = { "DOOR_M" } },
    GALLERY_L = { width = 16, height = 16, clearance = 3, corridorFamilies = { "GALLERY_L" } },
    SHAFT_V   = { width = 12, height = 12, clearance = 2, corridorFamilies = { "SHAFT_V" }, vertical = true },
    WATER_S   = { width = 6,  height = 6,  clearance = 1, corridorFamilies = { "WATER_S" }, aquatic = true },
    SERVICE_S = { width = 4,  height = 6,  clearance = 1, corridorFamilies = { "SERVICE_S" } },
} -- dimensions en studs, [À CALIBRER]
```

### 4.2 Règle de matching (référence — implémentée en Spec 4)

`R-EN-37` — Deux connecteurs sont compatibles si les **profils sont identiques**, **ou** si un
**module adaptateur explicite** existe (`DOOR_M → GALLERY_L`, `SHAFT_V → DOOR_M`). Ce spec **fournit
les adaptateurs** (§5.4) ; l'algorithme de matching est en Spec 4.

`R-EN-38` — Un connecteur ne porte que : `profile`, `connectorId`, `localCFrame`, `schemaVersion`.
Direction, état aquatique, portage, difficulté, thème **n'entrent pas** dans la clé — ils sont
dérivés du profil ou hors matching. Le linter (§7, `R-MOD-04`) rejette tout connecteur portant un
attribut de matching hors enum.

### 4.3 Verticalité et puits

`R-EN-42` — Les connexions verticales passent **uniquement** par des modules `SHAFT` autorisés,
**bidirectionnels garantis** (`R-GD-34`, `INV-06`). Un `SHAFT_V` d'un module de traversée est donc
toujours appariable à un `SHAFT_V` d'un `SHAFT_*`. Le **puits d'extraction** (§7.5) porte un
connecteur `SHAFT_V` mais son arête logique est `DROP_ONLY` — cela relève du descripteur logique de
la carte (Spec 3/4), le module ne fournit que la géométrie et le connecteur.

---

## 5. Catalogue complet des greybox à produire

### 5.1 Modules (26 — dans [20, 30], dont 4 signature)

Convention de nommage : `FUNCTION_THEME_VARIANT_NN` (rooms) / `CATEGORY_PROFILE_THEME` (corridors,
adapters, shafts). Colonnes : `Cat.` = catégorie (`R-MOD-01`), `Fn` = `RoomFunction`, connecteurs par
profil, slots notables.

| # | moduleId | Cat. | Fn | Variant | Connecteurs | Slots notables |
|---|---|---|---|---|---|---|
| 1 | `CAMP_MAYA_01` | CAMP | CAMP | DRY | 2×DOOR_M, 1×SHAFT_V | zone sûre, dépôt (`R-MOD-14`, `R-GD-20`) |
| 2 | `ENTRANCE_MAYA_DRY_01` | ROOM | ENTRANCE | DRY | 1×DOOR_M (vers camp), 2×DOOR_M | létalité réduite prof.0 (`R-GD-56`) |
| 3 | `HUB_MAYA_DRY_01` | ROOM | HUB | DRY | 4×DOOR_M | hub 3-4 branches (`R-GD-26`) |
| 4 | `HUB_MAYA_OVERGROWN_01` | ROOM | HUB | OVERGROWN | 3×DOOR_M, 1×GALLERY_L | variation lumière/racines |
| 5 | `TRAVERSAL_MAYA_DRY_01` | ROOM | TRAVERSAL | DRY | 2×DOOR_M | Nav horizontal |
| 6 | `TRAVERSAL_MAYA_WET_01` | ROOM | TRAVERSAL | WET | 2×DOOR_M, 1×WATER_S | `WaterVolumes`, nage |
| 7 | `TRAVERSAL_MAYA_VERT_01` | ROOM | TRAVERSAL | RUINED | 1×DOOR_M, 2×SHAFT_V | verticalité franche (`R-GD-66`) |
| 8 | `COMBAT_MAYA_DRY_01` | ROOM | COMBAT | DRY | 2×DOOR_M | 3×EnemySlot GUARDIAN |
| 9 | `COMBAT_MAYA_RUINED_01` | ROOM | COMBAT | RUINED | 2×DOOR_M, 1×SERVICE_S | EnemySlot, HazardSlot |
| 10 | `PUZZLE_WATER_MAYA_WET_01` | ROOM | PUZZLE | WET | 2×DOOR_M, 1×WATER_S | MechanismSlot `WATER_VALVE` |
| 11 | `PUZZLE_COUNTERWEIGHT_MAYA_DRY_01` | ROOM | PUZZLE | DRY | 2×DOOR_M | MechanismSlot `COUNTERWEIGHT` |
| 12 | `PUZZLE_SYMBOLS_MAYA_DRY_01` | ROOM | PUZZLE | DRY | 2×DOOR_M | MechanismSlot `SYMBOLS` |
| 13 | `PUZZLE_BRIDGE_MAYA_RUINED_01` | ROOM | PUZZLE | RUINED | 2×DOOR_M (séparés par GAP) | MechanismSlot `BRIDGE` |
| 14 | `PUZZLE_ELEVATOR_MAYA_DRY_01` | ROOM | PUZZLE | DRY | 1×DOOR_M, 2×SHAFT_V | MechanismSlot `ELEVATOR` (route porteur) |
| 15 | `TREASURE_MAYA_DRY_01` | ROOM | TREASURE | DRY | 2×DOOR_M | LootSlot LIGHT×2, MEDIUM |
| 16 | `TREASURE_HEAVY_MAYA_RUINED_01` | ROOM | TREASURE | RUINED | 1×GALLERY_L, 1×DOOR_M | LootSlot HEAVY (`heavyReachable=true`) |
| 17 | `REST_MAYA_OVERGROWN_01` | ROOM | REST | OVERGROWN | 2×DOOR_M | zone morte contrôlée, faible densité |
| 18 | `SECRET_MAYA_OVERGROWN_01` | ROOM | SECRET | OVERGROWN | 1×SERVICE_S | LootSlot caché (`R-RBX-12`) |
| 19 | `BOSS_MAYA_RUINED_01` | ROOM | BOSS | RUINED | 1×GALLERY_L | EnemySlot BOSS, arène |
| 20 | `SANCTUARY_MAYA_SIGNATURE_01` | ROOM | SANCTUARY | **SIGNATURE** | 1×GALLERY_L | LootSlot RELIC (`R-GD-27`) |
| 21 | `SIG_FLOODED_GALLERY_MAYA_01` | ROOM | TRAVERSAL | **SIGNATURE** | 2×GALLERY_L, 1×WATER_S | grande galerie inondée |
| 22 | `SIG_COLLAPSING_STAIR_MAYA_01` | ROOM | TRAVERSAL | **SIGNATURE** | 2×SHAFT_V, 1×DOOR_M | grand escalier vertical |
| 23 | `SIG_JAGUAR_THRONE_MAYA_01` | ROOM | COMBAT | **SIGNATURE** | 1×GALLERY_L, 1×DOOR_M | EnemySlot, décor mémorable |
| 24 | `CORRIDOR_DOOR_M_MAYA` | CORRIDOR | — | DRY | 2×DOOR_M | couloir élastique (`R-EN-39`) |
| 25 | `CORRIDOR_GALLERY_L_MAYA` | CORRIDOR | — | DRY | 2×GALLERY_L | couloir large élastique |
| 26 | `CORRIDOR_WATER_S_MAYA` | CORRIDOR | — | WET | 2×WATER_S | couloir aquatique |
| 27 | `CORRIDOR_SERVICE_S_MAYA` | CORRIDOR | — | RUINED | 2×SERVICE_S | passage de service étroit |
| 28 | `SHAFT_V_MAYA_01` | SHAFT | — | DRY | 2×SHAFT_V | vertical bidirectionnel (`R-EN-42`) |
| 29 | `SHAFT_EXTRACTION_MAYA_01` | SHAFT | — | DRY | 1×SHAFT_V | puits d'extraction (`DROP_ONLY`, §7.5) |
| 30 | `ADAPTER_DOOR_M__GALLERY_L` | ADAPTER | — | DRY | 1×DOOR_M, 1×GALLERY_L | adaptateur (`R-EN-37`) |
| 31 | `ADAPTER_SHAFT_V__DOOR_M` | ADAPTER | — | DRY | 1×SHAFT_V, 1×DOOR_M | adaptateur vertical→horizontal |

> **Compte :** 23 modules « salle+camp+shaft », 4 couloirs, 2 shafts, 2 adaptateurs. Salles
> **SIGNATURE : 4** (#20, 21, 22, 23) — dans la fourchette 3-5 (`R-GD-67`). Couverture des cinq
> variants : DRY, WET (#6, 10, 26), OVERGROWN (#4, 17, 18), RUINED (#7, 9, 13, 16, 19, 22, 27),
> SIGNATURE ×4. Couverture des cinq puzzles : #10-14. Verticalité : #7, 14, 22, 28. Eau : #6, 10, 21,
> 26. Passages de service étroits : #9, 18, 27 (échelle vs sanctuaire monumental #20/21, `R-GD-66`).

`S5-08` — Les couloirs (#24-27) sont **procéduraux et élastiques** (`R-EN-39`) : leur builder
accepte une **longueur** en paramètre et étire le `Visual/` + le `NavigationVolume` entre les deux
connecteurs. Le descripteur déclare `gridBounds` **minimal** ; l'élasticité est une capacité du
builder, pas une variation de descripteur (le générateur choisit la longueur — Spec 4).

### 5.2 Props — objets `HEAVY` et butin (§12)

Un prop est un mini-module : builder greybox + descripteur pur réduit (`PropDescriptor`), placé par
l'atelier dans un `LootSlot`/`MechanismSlot` **du bon type**. La table §12 vit déjà en données dans
`Declarations/LootTable.luau` (Spec 0) — les props **référencent** ces entrées, ils ne les
redéclarent pas.

| propId | Classe (§12) | Valeur | Poids | Slot cible | Notes greybox |
|---|---|---|---|---|---|
| `LOOT_COIN` | LIGHT | 10 | 1 | LootSlot LIGHT | petite pièce, 1 Part cylindre |
| `LOOT_GEM` | LIGHT | 60 | 2 | LootSlot LIGHT | wedge coloré |
| `LOOT_VASE` | MEDIUM | 300 | 8 | LootSlot MEDIUM | 2-3 Parts |
| `LOOT_MASK` | MEDIUM | 700 | 12 | LootSlot MEDIUM | masque rituel |
| `HEAVY_STATUE` | HEAVY | 2 000 | — | LootSlot HEAVY | statue, prise à 2 mains (`R-GD-14`) |
| `HEAVY_CHEST` | HEAVY | 5 000 | — | LootSlot HEAVY | coffre |
| `HEAVY_SARCOPHAGUS` | HEAVY | — `[À CALIBRER]` | — | LootSlot HEAVY | sarcophage (variante lourde) |
| `RELIC_MAJOR` | RELIC | 12 000 | 5 | LootSlot RELIC | relique majeure, sanctuaire |

`S5-09` — Chaque prop `HEAVY` porte un **`GripAttachment`** (main gauche + main droite) dans son
`Rig/` : c'est l'ancre de la mécanique signature (`R-GD-73`) portée par le runtime (Spec 2/3). Le
greybox suffit à tester la sensation ; l'art le remplace sans bouger le `GripAttachment`.

### 5.3 Mécanismes (props actionnables, §9)

Cinq mécanismes = les cinq puzzles V1. Chacun : builder greybox + `MechanismSlot` cible + parties
mobiles pilotées **par `CFrame`/`Tween` sur pièce ancrée** (`R-RBX-10`, jamais de plateforme
physique non ancrée avec joueur dessus).

| propId | kind | État discret (§9.3, `R-EN-02`) | Mobile |
|---|---|---|---|
| `MECH_WATER_VALVE` | WATER_VALVE | `WATER_LOW`\|`WATER_HIGH` (état de zone, `R-EN-03`) | volant + niveau d'eau |
| `MECH_COUNTERWEIGHT` | COUNTERWEIGHT | `UP`\|`DOWN` | contrepoids qui coulisse |
| `MECH_SYMBOLS` | SYMBOLS | `LOCKED`\|`SOLVED` | cadrans à symboles |
| `MECH_BRIDGE` | BRIDGE | `BRIDGE_ABSENT`\|`BRIDGE_BUILT` | tablier qui se déploie |
| `MECH_ELEVATOR` | ELEVATOR | `ELEVATOR_BROKEN`\|`ELEVATOR_FIXED` | cabine (CFrame, `R-RBX-10`) |

`S5-10` — Le greybox d'un mécanisme expose ses **états discrets** en `Attributes` sur son `Model`
(`State`, enum fermé) et une fonction `setState(model, value)` dans son builder qui applique la
transform correspondante. Le **comportement logique** (qui a le droit d'actionner, mise à jour du
vecteur d'état) est **hors de ce spec** (Spec 2/3). Ici : géométrie + poses d'état seulement.

### 5.4 Adaptateurs (§4.2)

Déjà listés #30-31. Rôle : rendre deux profils incompatibles appariables (`R-EN-37`). Un adaptateur
est un module `ADAPTER` avec **exactement 2 connecteurs de profils différents** et une géométrie
courte de transition. Ajouter `ADAPTER_WATER_S__DOOR_M` **seulement si** le générateur en signale le
besoin (Spec 4) — non requis au catalogue initial (`S5-11`).

### 5.5 Pièges (§10)

Six familles (`R-GD-37`). Chaque piège s'instancie dans un `HazardSlot` du bon `family`
(`R-EN-04`), **jamais** dans un `ReservedTraversalVolume` (`R-EN-05`, `R-MOD-07`).

| hazardId | family | Localisation | Télégraphe obligatoire (`R-GD-57`) |
|---|---|---|---|
| `HZ_BREAKING_TILES` | BREAKING_TILES | Sol | craquement + fissures au sol |
| `HZ_SPIKES` | SPIKES | Sol | marque + son d'amorçage |
| `HZ_ARROWS` | ARROWS | Mur | trous visibles + clic |
| `HZ_FALLING_BLOCKS` | FALLING_BLOCKS | Plafond | poussière + ombre au sol |
| `HZ_BOULDER` | BOULDER | Mobile | grondement + secousse |
| `HZ_ROCKFALL` | ROCKFALL | Naturel (via événement, `R-GD` §10) | fissures + Danger≥3 |

`S5-12` — Le greybox de chaque piège inclut son **volume de télégraphe** (Part invisible taggée
`HazardTelegraph`) et son **volume létal** distincts, pour que le runtime (Spec 2/3) puisse
télégraphier avant de blesser (`R-GD-57`). Aucun greybox ne blesse par lui-même — il fournit la
géométrie et les volumes ; la létalité est runtime.

### 5.6 Ennemis (2 types + 1 boss, §11)

| enemyId | family | Mode (§11) | Greybox |
|---|---|---|---|
| `EN_GUARDIAN` | GUARDIAN | COMBAT / MIXED | humanoïde greybox + hitbox |
| `EN_AQUATIC` | AQUATIC | STEALTH / MIXED | créature d'eau greybox |
| `BOSS_TEMPLE_GUARDIAN` | BOSS | selon archétype | grand humanoïde, arène #19/#23 |

`S5-13` — Le greybox d'un ennemi = **rig minimal** (`R15`/`Humanoid` greybox ancré au spawn, ou
`Model` + `Humanoid`) + **hitbox** + `RootAttachment`. Le comportement (IA, patrouille, attaque) est
**hors de ce spec** (Spec 3). Le mode de combat est déterminé par l'**archétype** et annoncé au
joueur (`R-GD-38`) — donnée d'archétype, pas propriété du greybox.

### 5.7 Outils (§13)

| toolId | Rôle | Greybox |
|---|---|---|
| `TOOL_TORCH` | lumière portée | manche + `PointLight` (compte dans budget lumière `R-EN-26`) |
| `TOOL_HEAL_KIT` | soin | petit paquet |
| `TOOL_REVIVE_KIT` | réanimation (×2, `R-GD-17`) | paquet distinct |
| `TOOL_KEY` | ouverture de verrou (DAG lock/key) | clé |

### 5.8 Éléments de topologie transverses

- **Porte à sens unique / raccourci** (`R-GD-28`, `INV-07`) : prop `MECH_ONEWAY_DOOR`, ouvrable
  depuis le côté profond, posé sur un `MechanismSlot` — géométrie ici, logique d'arête en Spec 3/4.
- **Puits d'extraction** : module #29 `SHAFT_EXTRACTION_MAYA_01` (§4.3, §7.5).

---

## 6. Couture de remplacement d'art (`Model→MeshPart`)

Reprend et rend exécutable Spec 0 §6 et `S0-05`. Principe : **la logique ne référence jamais la
géométrie visuelle** — elle parle au `Rig/` (Attachments, volumes, hitboxes). Remplacer l'art =
remplacer le contenu de `Visual/`, `Rig/` intact.

### 6.1 Invariants de couture (garantis par le builder + le linter d'instanciation §7.2)

`S5-14` — **Le `Rig/` est indépendant du `Visual/`.** Aucune logique (runtime, atelier, mécanisme,
piège, spawn) ne lit `Visual/` ni ne dépend d'un nom de Part visuel. Vérifié par grep de lint
(§7.3) : aucune référence à `.Visual` hors des builders `models/`.

`S5-15` — **`PrimaryPart = Rig/Origin`**, `Part` invisible, `Anchored`, taille fixe, position stable.
Le swap de mesh ne déplace jamais l'origine ni les `localCFrame` des connecteurs.

`S5-16` — Les connecteurs, slots et volumes ont des **`localCFrame`/positions figés par le
descripteur**. Un MeshPart importé de Blender est aligné sur `Rig/Origin` (pivot Blender = origine du
module) ; les attachments ne bougent pas.

### 6.2 Procédure concrète de remplacement (humain, sans casser la logique)

1. Exporter le greybox instancié (`Rig/` + `Visual/`) en `.obj`/`.fbx` de référence dimensionnelle
   depuis Studio, l'ouvrir dans Blender, **origine Blender = (0,0,0) = `Rig/Origin`**.
2. Modéliser le mesh dans les mêmes bornes que `gridBounds × GRID_STEP` (les dépasser casserait
   `R-MOD-02/03` — le linter le détecte).
3. Importer le mesh dans Studio → un `MeshPart` (`MeshId`), le régler `Anchored=true`,
   `CanCollide=false` (le décor ne collisionne pas, `R-MOD-05`/`R-EN-46`).
4. **Remplacer le contenu de `Visual/`** par ce `MeshPart` (glisser-déposer). Ne toucher ni `Rig/`,
   ni `Collision/`.
5. Enregistrer le `MeshId` dans le builder du module : dans `models/builders/.../X.builder.luau`,
   la fonction `buildVisual(descriptor)` bascule de « assembler des Parts » à « retourner un
   `MeshPart` avec ce `MeshId` » — **une seule ligne** (`S0-05`). Le flag `descriptor` ne change pas.
6. Relancer le **linter d'instanciation** (§7.2) : il revérifie `R-MOD-02/03/05/06/11/12` sur le
   `Model` reconstruit. Vert = art intégré sans régression.

`S5-17` — Le builder expose **deux fonctions séparées** pour rendre l'étape 5 triviale :

```lua
-- models/builders/rooms/HUB_MAYA_DRY_01.builder.luau
local function buildRig(desc)    -> Model    -- généré via ModuleKit.applyDescriptor(desc) — NE CHANGE JAMAIS
local function buildVisual(desc) -> Instance -- greybox aujourd'hui ; MeshPart(MeshId) demain
return function(desc)                        -- build(desc)
    local model = buildRig(desc)
    buildVisual(desc).Parent = model:FindFirstChild("Visual")
    return model
end
```

Le remplacement d'art ne modifie **que** `buildVisual`. `buildRig` est identique pour tous les
modules (il ne fait que dérouler le descripteur) et vit dans `ModuleKit`.

---

## 7. Linter de module (`R-MOD-01..15`)

Le linter est en **deux moitiés** pour honorer la dualité descripteur/builder :

- **7.1 Linter de descripteur** — Luau **pur**, testé en **jest-lua**, sans instancier une seule
  `Part` (aligné sur le principe du harnais, Spec 0 §10). Couvre les règles portant sur les données.
- **7.2 Linter d'instanciation** — s'exécute sur le `Model` construit (Studio / test d'intégration),
  couvre les règles portant sur la géométrie réelle.

### 7.1 Linter de descripteur (pur, `src/shared/Modules/Linter/`)

Fonction pure `lintDescriptor(descriptor) -> { ok: boolean, violations: {Violation} }`, style
identique au validateur (Spec 1) : violation = résultat normal, entrée malformée = `assert`
(`VC-10/50`). Itère uniquement des **listes ordonnées** (`ipairs`, `R-RBX-03`, `VC-33`).

| Règle | Vérification (descripteur) |
|---|---|
| `R-MOD-01` | Descripteur porte bien toutes les sections §31 (types présents, `--!strict`). |
| `R-MOD-02` | `gridBounds` multiple entier du pas de grille (`GridConfig.GRID_STEP`). |
| `R-MOD-03` | Chaque `connector.localCFrame.pos` est **dans** `gridBounds`. |
| `R-MOD-04` | Chaque `connector.profile ∈ ConnectorProfile` (enum fermé). |
| `R-MOD-07` | Aucun `hazardSlot` ne chevauche un `reservedTraversalVolume` (test d'intersection AABB, `R-EN-05`). |
| `R-MOD-08` | Chaque `lootSlot.class == "HEAVY"` a `heavyReachable == true` **et** est contenu dans un `navigationVolume` marqué portage. |
| `R-MOD-09` | `schemaVersion == CURRENT_SCHEMA_VERSION` sinon **refus** (jamais migration silencieuse). |
| `R-MOD-12` | `runtimeMetadata.instanceBudget > 0` et cohérent avec le nb de slots/volumes déclarés (borne). |
| `R-MOD-13` | `schemaVersion` présent et numérique. |
| `R-MOD-14` | Si `category == "CAMP"` : validation propre (2+ connecteurs, `roomFunction == "CAMP"`, pas de `hazardSlots`/`enemySlots` — zone sûre `R-GD-20`). |
| `R-MOD-15` | `variant ∈ ModuleVariant` (déclaré, `R-GD-66`). |
| (contrat) | `category == "ROOM"` ⇒ `roomFunction` présent et ∈ `RoomFunction`. |
| (contrat) | `connectorId` unique dans le module ; `slotId` unique par catégorie de slot. |

### 7.2 Linter d'instanciation (sur `Model`, intégration Studio / test)

Exécuté après `build(descriptor)`, compare le `Model` produit à son descripteur.

| Règle | Vérification (Model) |
|---|---|
| `R-MOD-03` | Chaque `Attachment` de `Rig/Connectors/` est géométriquement dans la bounding box réelle. |
| `R-MOD-05` | Toute Part de `Visual/` (décor) a `CanCollide == false` **par défaut**. |
| `R-MOD-06` | Toute Part `CanCollide == true` est **dans `Collision/`** (whitelist explicite). |
| `R-MOD-10` | Aucune violation critique n'est ignorable : `lint` échoue le build en cas de violation. |
| `R-MOD-11` | **Toute** Part/MeshPart du `Model` est `Anchored == true`. |
| `R-MOD-12` | Le nombre réel d'instances ≤ `runtimeMetadata.instanceBudget`. |
| (couture) | `PrimaryPart == Rig/Origin` ; `Rig/`, `Visual/`, `Collision/` présents (`S5-14/15`). |
| (couture) | Les `Attributes` du `Model` reflètent le descripteur (auto-description, `R-MOD-01`). |

### 7.3 Comment tester (jest-lua + selene)

- **jest-lua** (via Lune, Spec 0 §10) — `tests/modules/linter.spec.luau` : pour **chaque** règle
  `R-MOD-xx`, un test **positif** (descripteur conforme → `ok == true`) et un test **négatif**
  (descripteur qui viole précisément cette règle → violation avec le bon code). Reprend l'exigence
  `VC-54` (« au moins un positif et un négatif par règle »).
- **Test paramétré sur tout le catalogue** : `ModuleCatalog` entier passe `lintDescriptor` sans
  violation — critère de sortie (§13).
- **selene** — les descripteurs vivent sous `src/shared/` (std `roblox`) ; le linter pur peut vivre
  sous une std `expedition-pure` locale pour interdire `pairs`/`math.random` (Spec 0 §5). Un `grep`
  de CI vérifie `S5-14` : aucune référence à `.Visual` hors de `models/`.
- **Linter d'instanciation** : `tests/integration/module_build.spec.luau`, exécuté en Studio via
  Rojo (ou doublure d'instanciation), une assertion par règle §7.2 sur au moins un module de chaque
  catégorie.

`S5-18` — Le linter est **la porte** : `ModuleBuilderRegistry.build(id)` appelle `lintDescriptor`
avant instanciation et le linter d'instanciation après ; toute violation lève (`R-MOD-10`). Aucun
module ne peut entrer dans le jeu ou dans l'atelier sans passer les deux moitiés.

---

## 8. Contraintes de performance des modules

| Contrainte | Règle | Application concrète |
|---|---|---|
| Budget d'instances par module | `R-MOD-12`, `R-EN-26/28` | `runtimeMetadata.instanceBudget` déclaré, vérifié par le linter (§7). Somme des modules d'une carte ≤ budget total **et** budget de zone visible (`Budgets.luau`, Spec 0). |
| Décor sans collision | `R-MOD-05`, `R-EN-46` | `Visual/` = `CanCollide=false` par défaut ; collisions uniquement en `Collision/` (`R-MOD-06`). |
| Tout ancré | `R-MOD-11`, `R-RBX-09` | `ModuleKit.makePart` force `Anchored=true`. |
| Movers ancrés | `R-RBX-10` | Mécanismes (`MECH_ELEVATOR`, `MECH_BRIDGE`…) bougent par `CFrame`/`Tween` sur pièce ancrée, jamais physique. |
| Volumes réservés étanches | `R-EN-05`, `R-MOD-07` | `HazardSlot` interdits de chevaucher `ReservedTraversalVolume` (linter). |
| Décoration dégradable | `R-EN-27` | `DecorationSlot.tier` ordonne la dégradation ; part de budget déco = 20 % (§25.3). |
| MeshParts privilégiés | `R-RBX-08`, `S0-05` | La couture §6 remplace l'assemblage de Parts par un MeshPart unique → moins d'instances. |
| Streaming | `R-RBX-07` | Modules conçus pour `StreamingEnabled` (bornes de grille = frontières de streaming). |

**Répartition de budget par couche** (§25.3, portée par l'archétype `R-EN-26`) : Structure 35 %,
Mécanismes 15 %, IA 15 %, Pièges 10 %, Loot 5 %, Décoration 20 %. Le `instanceBudget` d'un module
DOIT tenir dans la part de sa catégorie dominante.

---

## 9. Plan de tests

Chaque plan « fini » = `lune run tools/ci` vert (Spec 0 §10) incluant ce qui suit.

1. **Linter de descripteur — positif/négatif par règle** (`tests/modules/linter.spec.luau`) :
   `R-MOD-02, 03, 04, 07, 08, 09, 12, 13, 14, 15` + contrats — chacun un cas conforme et un cas
   fautif ciblé. Modèle : `VC-54`.
2. **Catalogue complet valide** : les 31 descripteurs passent `lintDescriptor` sans violation.
3. **Enums fermés** : chaque `profile`/`variant`/`category`/`roomFunction`/`kind`/`family` du
   catalogue ∈ enum d'Annexe B / `S5-03` (test croisé avec `Declarations/Enums.luau`).
4. **Couverture de périmètre V1** (test d'inventaire) : 5 puzzles distincts, 6 familles de pièges,
   2 familles d'ennemis + 1 boss, ≥ 3 salles signature, tous les variants présents, table de loot
   §12 couverte — assertions sur `ModuleCatalog` + registres de props.
5. **Compatibilité de connecteurs** : pour chaque profil, au moins un module et un couloir l'exposent
   (sinon un connecteur serait non appariable) ; chaque adaptateur relie deux profils déclarés.
6. **Linter d'instanciation** (`tests/integration/module_build.spec.luau`) : `R-MOD-03, 05, 06, 11,
   12` + invariants de couture (`S5-14/15`) sur ≥ 1 module par catégorie.
7. **Test de couture** : `build(desc)` puis substitution de `buildVisual` par un stub MeshPart →
   le `Rig/` (connecteurs, volumes, slots) est **identique** avant/après (prouve §6, `S0-05`).
8. **Déterminisme des builders de descripteur** : `require` d'un descripteur deux fois donne des
   tables profondément égales (pas d'aléa, pas de `pairs`).

---

## 10. Ordre de construction interne

1. **Types & enums** : `Types/ModuleDescriptor.luau`, ajout des enums `S5-03` à `Declarations/Enums.luau`,
   `Declarations/GridConfig.luau`, `Declarations/ConnectorProfiles.luau`.
2. **Linter de descripteur** (pur) + tests positifs/négatifs — avant tout module (TDD, la porte
   d'abord).
3. **`ModuleKit`** : `makePart`, `makeAttachment`, `makeVolumePart`, `applyDescriptor`, squelette de
   couture `buildRig`/`Visual`/`Collision`.
4. **Modules de base** : `CAMP_MAYA_01` (`R-MOD-14`), un couloir `DOOR_M`, un `HUB` — vérifient la
   chaîne descripteur→linter→builder→linter d'instanciation de bout en bout.
5. **Reste des salles** (traversal, combat, puzzle ×5, treasure, rest, secret, boss, sanctuary) puis
   **salles signature** (coûteuses en dernier, `R-AT-11`).
6. **Couloirs élastiques restants, shafts, adaptateurs.**
7. **Props** : loot (§12), `HEAVY` + `GripAttachment`, mécanismes (poses d'état), pièges (télégraphe +
   volume létal), outils.
8. **Ennemis** : 2 types + boss (rig + hitbox greybox).
9. **`ModuleCatalog` + `ModuleBuilderRegistry`** alignés 1:1 ; tests d'inventaire et de couverture.
10. **Linter d'instanciation** complet + tests de couture ; intégration `tools/ci`.

---

## 11. Dépendances

- **Spec 0** — toolchain rokit (rojo/lune/wally/stylua/selene), `src/` layout, `models/`,
  couture `Model→MeshPart` (`S0-05`), std selene pures, jest-lua via Lune.
- **Spec 1** — `Types/`, `Declarations/Enums.luau`, `Declarations/LootTable.luau`,
  `Declarations/Budgets.luau`, `Declarations/Archetypes.luau` (ce spec y **ajoute**
  `GridConfig`, `ConnectorProfiles`, et les enums `S5-03`).
- **Consommé par Spec 4** — le générateur/placement/harnais lisent `ModuleCatalog` (descripteurs
  purs) ; le matching de connecteurs, la fermeture de boucle et le placement salles fixes / couloirs
  élastiques y sont spécifiés, **pas ici**.
- **Consommé par Spec 2/3** — le runtime instancie via `ModuleBuilderRegistry`, pilote mécanismes,
  pièges, ennemis, portage lourd (`GripAttachment`), états discrets.
- **Amendement requis** au doc cœur (`R-EN-52`) : ajout des enums `MechanismKind`, `HazardFamily`,
  `EnemyFamily` en Annexe B (passe par le changelog, §0.4).

---

## 12. Décisions de ce spec

| ID | Décision | Justification |
|---|---|---|
| `S5-01` | Thème `MAYA` ; archétypes `FLOODED_TEMPLE` + `MECHANICAL_TRAPS` | Couvre 5 variants, 5 puzzles, eau + pièges avec un seul thème (`R-GD-25`, §57) |
| `S5-02` | Descripteur pur = source de vérité ; builder consomme le descripteur | Concilie `R-AT-22` (atelier pur) et `R-MOD-01` (prefab auto-descriptif) |
| `S5-03` | Enums `MechanismKind`/`HazardFamily`/`EnemyFamily` fermés, en `Declarations` | `R-EN-38/52` : attributs de slot bornés et data-driven |
| `S5-04` | `Rig/` dérivé mécaniquement du descripteur ; `Visual/` seul contenu propre au builder | Rend la couture §6 triviale et sûre |
| `S5-05/06` | Repères locaux, `gridBounds` en pas de grille ; `GRID_STEP=4`, `FLOOR_HEIGHT=12` `[À CALIBRER]` | `R-MOD-02`, `R-EN-41` |
| `S5-07` | Profils de connecteurs en données (`ConnectorProfiles.luau`) | `R-EN-35/36`, P3 |
| `S5-08` | Couloirs procéduraux élastiques via paramètre de longueur du builder | `R-EN-39` |
| `S5-09` | `GripAttachment` gauche/droite sur tout `HEAVY` | Mécanique signature `R-GD-73`, stable au swap d'art |
| `S5-10` | Mécanismes greybox = géométrie + poses d'état seulement | Séparation contenu/runtime (Spec 2/3) |
| `S5-11` | Adaptateurs ajoutés à la demande du générateur | Évite de sur-produire (`R-EN-37`) |
| `S5-12` | Pièges = volume de télégraphe + volume létal distincts | `R-GD-57` (mort télégraphiée) |
| `S5-13` | Ennemis greybox = rig + hitbox ; comportement en Spec 3 | Contenu vs moteur (`R-GD-44`) |
| `S5-14..17` | Invariants de couture : `Rig/`≠`Visual/`, `PrimaryPart=Origin`, `localCFrame` figés, `buildVisual` seul modifié | Remplacement d'art « une ligne » (`S0-05`) |
| `S5-18` | Linter en deux moitiés (descripteur pur + instanciation), porte obligatoire | `R-MOD-10`, testabilité hors ligne |

---

## 13. Critères de sortie

Le plan « Contenu & 3D » est **fini** quand, sur une machine avec la toolchain Spec 0 installée :

1. `Types/ModuleDescriptor.luau`, `Declarations/{GridConfig,ConnectorProfiles}.luau` et les enums
   `S5-03` existent, `--!strict`, avec en-tête de traçabilité citant les identifiants (Spec 0 §9).
2. **Le catalogue est complet** : `ModuleCatalog` contient **20-30 modules** (31 prévus), dont
   **3-5 salles signature**, tous les **variants** représentés ; les props couvrent la **table §12**,
   les **5 mécanismes**, les **6 pièges**, **2 ennemis + 1 boss**, les **outils** §13.
3. `lintDescriptor` passe sur **tout** le catalogue **sans violation**, et la suite
   positive/négative **par règle `R-MOD-xx`** est verte (`VC-54`).
4. Le **linter d'instanciation** passe sur ≥ 1 module par catégorie : tout `Anchored` (`R-MOD-11`),
   décor `CanCollide=false` (`R-MOD-05`), collisions whitelist (`R-MOD-06`), budget respecté
   (`R-MOD-12`), couture `Rig/Visual/Collision` conforme.
5. Le **test de couture** prouve qu'échanger `buildVisual` (greybox → MeshPart stub) laisse le
   `Rig/` **identique** — remplacement d'art sans régression (`S0-05`, §6).
6. Les tests d'**inventaire et de couverture de périmètre V1** (§9.4) et de **compatibilité de
   connecteurs** (§9.5) sont verts.
7. `selene`, `stylua --check`, et `lune run tools/ci` passent (le linter de module est intégré à la
   CI). Le `grep` de couture (`S5-14`) ne trouve aucune référence à `.Visual` hors de `models/`.
8. **Prêt pour Spec 4** : `ModuleCatalog` est importable par l'atelier **sans dépendance API
   Roblox** (`R-AT-22`) — vérifié par la std `expedition-pure` sur le chemin d'import.
