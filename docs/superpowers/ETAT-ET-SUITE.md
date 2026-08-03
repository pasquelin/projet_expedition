# État du projet & suite du développement

> **Date :** 2026-08-03 · **Rôle :** point de reprise pour une nouvelle session. À lire en premier,
> avec `CLAUDE.md`. Ne rien perdre du contexte accumulé.

---

## ⭐ ÉTAT ACTUEL (session 2026-08-03 — SAS DE PRÉPARATION + BIBLIOTHÈQUE DE CONTENU) — À LIRE EN PREMIER

> **CORE amendé → v2.5.** Tout est sur `main`, **pushé** sur GitHub (`origin`). La branche `feat/sas-preparation`
> a été **mergée puis supprimée** (locale + distante).

**1. SAS DE PRÉPARATION livré (mergé).** Passer un portail du Hub n'emmène plus directement sur la map de jeu :
il emmène d'abord sur une **map intermédiaire `Preparation`** — la phase PREPARATION (`§3.1`) rendue **physique**.
Chrono ~60 s + destination affichée au HUD (`PrepHud`, autonome), puis départ en **marchant dans le Portal de
sortie « GO to play »**, ou **retour Hub « Return to hub »**.
- Code : `Declarations/PrepConfig`, `server/PrepFlow` (coordinateur), `server/StepTrigger` (touch+cooldown
  partagé), `server/PortalScan` (**lecteur UNIQUE de la couture portail**, Hub + prép), `client/PrepHud` +
  edits `HubPortals`/`Net`(`PrepCountdown`)/`Hud`/`Gameplay.client`/`Main.server`/`MapCatalog`(`byInternal`).
- Couture prép : `SpawnPoint` (arrivée) + Model(s) `Portal` distingués par l'attribut **`Destination`** —
  `@CHOISI` = map choisie au Hub (par joueur, `pending`) / autre valeur (ex. `Hub`) = téléport direct.
  Libellé + couleur **bakés dans l'asset** (Text + Color, `R-RBX-15`).
- ⚠️ **Le sas AMÈNE à la map ; la vraie boucle de jeu n'est PAS branchée** (voir RESTE).

**2. BIBLIOTHÈQUE DE CONTENU (prefabs `assets/models/`, éditables `R-RBX-15`).**
```
assets/models/
├─ Chests/{Small,Medium,Large}   ramassables par taille = classes LIGHT/MEDIUM/HEAVY (LootTable)
│  └─ Large : ChestDaily / ChestGroup / ChestVIP  (racine Loot_chest_<tier>, meshes SOUDÉS, valeurs 4000/7000/12000)
├─ Particles/  Orbe_Vitesse, Orbe_Endurance
├─ DepositPoint.rbxmx   plateforme + coffre + zone DepositPad (dépôt, R-GD-85)
└─ Portal.rbxm
```
- Ramassable = une **BasePart `Loot_<id>`** (id = clé `LootTable`) ; coffre multi-mesh **soudé** à une racine
  `Loot_<id>` (le bloc suit au portage). Dépôt = un `DepositPad` (tag `DepositVolume`) touché en portant.
- **Convention prefab : recentré à l'origine, pivot au centre** (jamais aux coords de la source, sinon le prefab
  se superpose à son élément d'origine). Extraits **sans le décor pet-sim** (Text/TouchPart/glow/sphères/couronnes exclus).
- `LootTable` : + `chest_daily/group/vip` (HEAVY). Props de test `Model_Caisse`/`Model_Statue` **retirés**.

**3. Autres.** Pivots des **11 portails** (9 Hub + 2 prép) recentrés. Docs `superpowers/{specs,plans}` **nettoyés**
(terminés/obsolètes retirés ; reste `mode-jouer-boucle-hub` + roadmap future).

**⛔ PIÈGES LUNE (assets `.rbxm`/`.rbxmx`) — confirmés cette session, à SAVOIR :**
- Lune **ne relit pas** `WorldPivot`/`Anchored` (mais les **écrit** bien) → vérifier via **sérialisation XML** + grep.
- Lune **ne peut pas ÉCRASER** un `WorldPivot` déjà posé → pour corriger un pivot, **rebuild fresh** (nouveau Model).
- **Extension ≠ format** : `serializeModel(m, true)`=XML (`.rbxmx`), `false`=binaire (`.rbxm`). Mal détecter
  l'extension → binaire dans un `.rbxmx` → **Rojo « Malformed rbxmx »**. (Tester `%.rbxmx$`.)
- Les **orbes sont des `Part` seules** (pas des Models) : recentrer une Part = déplacer sa CFrame, pas poser un WorldPivot.
- **Rojo ne DÉPLACE PAS** une instance déjà synchronisée quand le fichier change de géométrie → pour voir un
  prefab recentré : **le supprimer dans Studio, puis Disconnect/Connect** (Rojo le recrée du fichier).

**RESTE — prochain gros chantier :**
- **La vraie boucle de jeu** `PREPARATION→EXPEDITION→COLLAPSE→SCORING` + **budget de vies** (`R-GD-86`) à brancher
  **à l'arrivée sur la map** (aujourd'hui : on arrive, on se balade). Plan prêt : `docs/superpowers/{specs,plans}/
  2026-08-03-mode-jouer-boucle-hub*` — **à re-cadrer** : la PREPARATION est désormais le **sas physique** ;
  l'EXPEDITION démarre à l'arrivée.
- **Peupler les maps** : poser `Loot_<id>`, `DepositPoint`, orbes dans les maps de jeu.
- **Compléter la bibliothèque** : chest **Medium** (Entraînement), Small, autres objets ; socle/podium en déco.
- **Mur invisible anti-chute** de la prép (en attente), calibrage (timer/valeurs), fenêtres UI (`ItemShopUI` = Essential UI Pack).

### Prompt de reprise (à coller)

> Tu reprends **PROJET EXPEDITION** (`/Users/pasquelin/Applications/roblox/projet_expedition`), extraction coop
> Roblox/Luau. **Avant tout** : lis `docs/EXPEDITION_CORE.md` (BIBLE **v2.5**), `CLAUDE.md`, et le § **ÉTAT
> ACTUEL** de `docs/superpowers/ETAT-ET-SUITE.md`. Cite les identifiants (`R-GD`/`R-EN`/`D`…).
>
> **Workflow** : `export PATH="$HOME/.rokit/bin:$PATH"` ; `./tools/dev` (live-sync ; Studio → Rojo → Connect).
> ⚠️ `./tools/dev` tourne pendant l'édition, donc **NE lance PAS `lune run tools/build`** (il efface
> `.build/processed` que le watch utilise) : valide avec `stylua src/ tests/ tools/` + `selene src/` (+ zones
> pures) + `lune run tools/run-tests` + `darklua process src/<zone> <scratch>` (garde-fou requires). Un commit
> par tâche ; assets `.rbxm`/`.rbxmx` édités via **Lune** (`roblox.serialize/deserializeModel`).
>
> **État** : **sas de préparation** livré + mergé (Hub → map `Preparation` → chrono/GO/Return → map). Une
> **bibliothèque de contenu** existe (`assets/models/Chests/{Small,Medium,Large}`, `Particles/`, `DepositPoint`) :
> ramassables = `Loot_<id>` (couture `LootTable`), dépôt = `DepositPad`, prefabs **recentrés à l'origine**. La
> **vraie boucle de jeu** (`PREPARATION→EXPEDITION→SCORING` + budget de vies `R-GD-86`) **reste à brancher à
> l'arrivée sur la map** (plan `boucle-hub` à re-cadrer : PREPARATION = le sas physique).
>
> ⛔ **RÈGLES ABSOLUES** : (1) le propriétaire édite en **MODE ÉDITION** → toute modif visuelle **bakée dans
> l'asset**, jamais runtime-only ; (2) **non destructif** — ne jamais détruire la déco/contenu du pack, backup +
> confirmer avant tout destructif ; (3) **une chose à la fois**, vérifier en Studio ; (4) **ne pas toucher**
> `Galaxy`/`SpacePortal`/`EpicPortal` ; (5) **PIÈGES LUNE** (voir ÉTAT) : ne relit pas `WorldPivot`/`Anchored`,
> ne peut pas écraser un pivot (rebuild fresh), extension ≠ format (`%.rbxmx$`→XML), et **Rojo ne déplace pas
> une instance déjà synchro** (supprimer + reconnecter) ; (6) **ne pas gaspiller de tokens** : agir quand l'info
> suffit, **proposer avant** de générer un asset lourd (le propriétaire bloque si le style/placement est faux).
>
> **Prochaine étape (le propriétaire pilote)** : soit **brancher la vraie boucle de jeu** (le gros morceau),
> soit **peupler les maps** de contenu, soit **compléter la bibliothèque** (chests Medium/Small, objets).

---

## ÉTAT PRÉCÉDENT (session 2026-08-03 — monde acheté + portails)

**Bascule majeure : le monde vient d'une MAP ACHETÉE.**

1. **CORE amendé → v2.4** : `R-GD-16` respawn **borné** ; `R-GD-86` **budget de N vies par map** (défaut 3,
   attribut `Lives`) ; `R-GD-87` relève BLESSÉ **gratuite** ; `D-51` supersede `D-02`. (Propriétaire.)
2. **Monde = `map.rbxl` acheté** (template pet-sim, 14 mondes thématisés) extrait en `assets/maps/*.rbxm`
   (binaire **versionné**) : `Hub` (hub+portails), `Entrainement` (=Tiki Island), `Map01..Map12`. Mapping
   interne↔thème + tableau des éléments pet-sim non utilisés : `docs/superpowers/specs/2026-08-03-map-achetee-analyse.md`.
   Anciennes maps greybox (Launch/Jouer/Score/Entrainement) **supprimées** (contenu en git). `map.rbxl` versionné.
3. **Lighting du pack** montée sur le service `Lighting` (`assets/lighting/*.rbxm` + `$properties` dans les 2
   project.json). `DangerDirector` ne teinte plus à Danger 0.
4. **Spawn au `Hub`** (`Main.server`). `MapVisibility` **désactivé** (monde cohérent + StreamingEnabled).
   `PortalService` = helper téléport (arrivée = `SpawnPoint`/`Arrivee`/SpawnLocation).
5. **PORTAILS (gros du travail)** : les portails du pack sont **gardés avec leur déco** et standardisés — dans
   chaque zone-portail, l'arche (`Ground`/`Handle`/`Meshes/Portal_*`/`Text`) est regroupée en un **Model
   `Portal`** (prefab = `assets/models/Portal.rbxm`), aligné + coloré à l'identique, **déco de zone gardée**.
   - **9 faits** : Samurai Land, Ancient Ruins, Corrupted Volcano, Cyber City, Heaven, Magic, Spooky, Tiki
     Island, Jurassic. **⛔ `Galaxy` (=SpacePortal) et `EpicPortal` : NE PAS TOUCHER.**
   - **Paramétrage** = attribut **`Portal`** (destination, ex. `Map08`) sur le Model de la zone ; couleur = les
     meshes `Portal_*`. `Declarations/MapCatalog` (catalogue), `HubPortals` (serveur : marche sur `Ground` →
     effet → téléport). **3 zones SANS portail** : AlienTech(Map05), Island(Map11), Secret World(Map12).

**RESTE :** vérifier les 9 en Studio ; ajouter les 3 portails manquants ; **peupler les zones** (décor pur,
aucun contenu de jeu) ; **implémenter la boucle** `PREPARATION→EXPEDITION→SCORING` + vies — **spec + plan
écrits, NON implémentés** : `docs/superpowers/specs/2026-08-03-mode-jouer-boucle-hub-design.md` +
`docs/superpowers/plans/2026-08-03-mode-jouer-boucle-hub.md` (6 tâches, `LivesCore` TDD + `PlaySession`).

**⛔ LEÇONS DE PROCESS (session chaotique — RESPECTER) :**
- **Le propriétaire édite en MODE ÉDITION et veut VOIR le résultat en édition.** Toute modif visuelle
  (déco/couleur/label/structure) doit être **bakée dans l'asset `.rbxm`**, PAS runtime-only (sinon invisible
  en édition → « ça marche pas »). Erreur faite ~4× (pivots, hide-rebirths, portails).
- **NE JAMAIS détruire la déco / le contenu du pack.** Déco des portails détruite 2× → colère justifiée.
  **Non destructif** uniquement ; garder la déco de zone.
- **Backup + confirmer AVANT tout destructif.** Une chose à la fois, vérifier en Studio avant d'empiler.
- **Éditer les `.rbxm` via Lune** (`roblox.deserializeModel/serializeModel`). Pièges Lune :
  `PivotTo/GetPivot/WorldPivot` illisibles sur un **clone** (calculer la base-centre via bbox) ; args via
  `require("@lune/process").env.X` (pas `_G`).
- `main.rbxl` = place Studio du propriétaire, **non committée** (laisser).

### Prompt de reprise (à coller)

> Tu reprends **PROJET EXPEDITION** (`/Users/pasquelin/Applications/roblox/projet_expedition`), extraction
> coop Roblox/Luau. **Avant tout** : lis `docs/EXPEDITION_CORE.md` (BIBLE **v2.4** — respawn borné `R-GD-86/87`,
> `D-51`), `CLAUDE.md`, et le § ÉTAT ACTUEL de `docs/superpowers/ETAT-ET-SUITE.md`. Cite les identifiants.
>
> **Workflow** : `export PATH="$HOME/.rokit/bin:$PATH"` ; `./tools/dev` (live-sync, Studio → Rojo → Connect) ;
> `lune run tools/ci` vert avant chaque commit ; assets `.rbxm` binaires **versionnés**, édités via **Lune**.
>
> **ÉTAT** : le monde vient d'une **map achetée** (`map.rbxl` → `assets/maps/*.rbxm` : `Hub` + `Entrainement` +
> `Map01..Map12`). Spawn au `Hub`. **9 portails standardisés** (Model `Portal` groupé par zone, déco+couleur
> gardées, attribut `Portal`=destination, câblés par `HubPortals` : marche dessus → téléport). **`Galaxy`
> (=SpacePortal) + `EpicPortal` : NE PAS TOUCHER.** 3 zones sans portail (AlienTech/Island/Secret World). Les
> zones sont du **décor** (pas de contenu de jeu). La **boucle** `PREPARATION→EXPEDITION→SCORING` + vies est
> **spec'd + planifiée** (`docs/superpowers/{specs,plans}/2026-08-03-mode-jouer-boucle-hub*`) mais **NON
> implémentée**.
>
> ⛔ **RÈGLES ABSOLUES** (session précédente chaotique) : (1) le propriétaire édite en **MODE ÉDITION** → toute
> modif visuelle **bakée dans l'asset `.rbxm`**, jamais runtime-only ; (2) **ne jamais détruire la déco/contenu**
> du pack — non destructif ; (3) **backup + confirmer** avant tout destructif ; (4) **une chose à la fois**,
> vérifier en Studio ; (5) **ne pas toucher `Galaxy`/`SpacePortal`/`EpicPortal`**.
>
> **Prochaine étape (le propriétaire pilote)** : soit finir les portails (3 manquants), soit peupler les zones
> de contenu de jeu, soit **implémenter la boucle** (plan prêt) sur une zone.

---

## ÉTAT PRÉCÉDENT (v2.3 — prototype hub+portails greybox, avant la map achetée)

**Ce qui a changé cette session (tout commité sur `main`, CI verte, 103 tests) :**

1. **Mode « Jouer » tranche 1** livrée (Session/SelectMode/LOBBY, no-respawn `R-GD-16`, extraction vraie
   `R-GD-45`, spectateur minimal `R-GD-58`, `MatchEndCore` pur) — voir specs/plans `2026-08-03-mode-jouer-*`.
2. **PIVOT — coquille de navigation HUB + PORTAILS** (prototype, décidé par le propriétaire) : **le menu
   2D et le verrou de mode ont été retirés**. On spawne sur une carte **`Launch`** (hall) ; chaque bloc
   **`Portal_<Map>`** porte un prompt (**carré manette / E clavier**) qui **téléporte** vers une carte de
   **`Workspace.Maps`** (`Entrainement`, `Jouer`, `Score`). Cartes coexistantes ; **`MapVisibility`**
   (client) masque les cartes voisines (géométrie + labels) par joueur. Spawn **toujours au hall**
   (`Main.server` désactive les autres `SpawnLocation` au runtime). **`PortalService`** (serveur, autorité).
   ⚠️ **C'est un PROTOTYPE, pas la cible finale** : la vraie boucle `PREPARATION→EXPEDITION→COLLAPSE→SCORING`
   (tranche 1, dormante) reste à **re-brancher sur les portails** (le hall n'est pas la boucle).
3. **Workflow dév entièrement refait** : `./tools/dev` = **live-sync unique** (`rojo sourcemap --watch` +
   `darklua --watch` + `rojo serve build.project.json`). **Studio : Rojo → Connect**, tout apparaît en
   direct (code + cartes/UI depuis `assets/`), **aucun build/reopen manuel**. `$ignoreUnknownInstances`
   (`build.project.json`) → **les ajouts Studio du propriétaire persistent** (Ctrl+S). **`atelier.project.json`
   supprimé** ; dossier généré **caché** (`.build/`, `.superpowers/` gitignorés). `lune run tools/build` =
   CI/publication seulement.
4. **Cartes** : `Launch.rbxmx` (hall + 3 blocs portails colorés + labels), `Score.rbxmx` (greybox + tableau).
   **`Jouer` réduit à son camp** par le propriétaire (Save-to-File). **Murs uniformes** (opaques, h50) sur
   **les 4** cartes.

**⚠️ LEÇONS DE PROCESS (impératives) :**
- **NE JAMAIS écraser un fichier de carte du propriétaire** (`Write` complet). Les cartes sont éditées à la
  souris puis « Save to File ». **Lire d'abord, éditer par insertion ciblée, préserver.** (J'ai écrasé
  `Jouer` → colère justifiée ; récupéré via git.)
- **Demander AVANT de toucher `Entrainement`** (ou toute carte que le propriétaire a modifiée).
- **Ne rien retirer/ajouter que le propriétaire n'a pas demandé.** Faire **exactement** la demande.
- **Une chose à la fois**, vérifier que ça marche avant d'empiler.

**Piège de synchro observé :** si Studio « garde l'ancien code », vérifier que **`./tools/dev` tourne** et
faire **Rojo Disconnect → Connect** ; au besoin ouvrir `ServerScriptService.Server.<Script>` pour confirmer
que le code est bien à jour.

### Prompt de reprise (à coller dans la nouvelle session)

> Tu reprends **PROJET EXPEDITION** (`/Users/pasquelin/Applications/roblox/projet_expedition`), jeu
> d'extraction coopératif Roblox/Luau. **Avant TOUTE action** : lis INTÉGRALEMENT `docs/EXPEDITION_CORE.md`
> (la BIBLE, **v2.3**, enums fermés `R-EN-52`), puis `CLAUDE.md`, puis **le haut de**
> `docs/superpowers/ETAT-ET-SUITE.md` (§ « ÉTAT ACTUEL »). Cite les identifiants (`R-GD`/`R-EN`/`D`…).
>
> **Workflow** : `export PATH="$HOME/.rokit/bin:$PATH"`. Dév = **`./tools/dev`** (live-sync ; Studio → plugin
> Rojo → **Connect**, tout apparaît en direct, aucun build manuel). `lune run tools/ci` **vert** avant chaque
> commit ; un commit par tâche ; **frktest** (pas jest-lua) ; **selene** par zone pure. `$ignoreUnknownInstances`
> protège les ajouts Studio du propriétaire ; `.build/` (généré) est caché.
>
> **État** : tranche 1 du mode « Jouer » codée (dormante) ; **prototype HUB + PORTAILS** actif à la place du
> menu (spawn `Launch` → presser un bloc `Portal_<Map>` = carré/E = téléport vers `Workspace.Maps.<Map>` ;
> `MapVisibility` masque les autres cartes). 4 cartes (`Launch`, `Entrainement`, `Jouer`, `Score`) avec murs
> uniformes. Services serveur : `Main.server` (hall + spawn), `PortalService`, + gameplay (Carry/Deposit/
> Stats/Sprint/Damage/Revive/Extraction/Danger/…). Client : `Gameplay.client`, `Hud`, `MapVisibility`.
>
> ⛔ **RÈGLES ABSOLUES (le propriétaire y tient)** : (1) **ne JAMAIS écraser une carte `.rbxmx` du
> propriétaire** — lire d'abord, éditer par insertion ciblée, préserver ; (2) **demander avant de toucher
> `Entrainement`** ou toute carte qu'il a modifiée ; (3) faire **exactement** la demande, **rien de plus**,
> ne rien retirer sans accord ; (4) **une chose à la fois**, vérifier avant d'empiler ; (5) si « ça ne se
> met pas à jour » → vérifier `./tools/dev` + Rojo Disconnect/Connect (pb de synchro, pas de code).
>
> **Prochaine étape probable (à faire trancher par le propriétaire)** : soit **re-brancher la vraie boucle
> de jeu** (`PREPARATION→EXPEDITION→SCORING`, tranche 1) sur le portail `Jouer` ; soit **polir le hall**
> (déco/labels) ; soit **contenu de cartes**. Le propriétaire pilote.

> _(L'ancien prompt « mode Jouer » et le détail par blocs restent plus bas, §6, pour historique.)_

## 1. Ce qui est FAIT (commité, CI verte, 96 tests)

### Fondations ✅
- Toolchain **rokit** : rojo, lune, wally, stylua, selene, luau-lsp.
- **Rojo** (`default.project.json`) → build `.build/ProjetExpedition.rbxl`.
- **selene** avec std pures par zone (`expedition-pure.yml` + `selene.pure.toml`, lint `deny`),
  appliquées via `--config` dans `tools/ci.luau` (liste `PURE_ZONES`). Garde-fou fail-closed :
  toute zone pure absente de l'`exclude` racine fait échouer la CI.
- **frktest** (`itsfrank/frktest`) comme runner de tests sous Lune (jest-lua incompatible Lune).
- CI unique `tools/ci.luau` : selene → stylua --check → tests. `tools/run-tests.luau` (découverte
  `tests/**/*.spec.luau`, fail-closed si 0 test).

### Validateur (Spec 1 / Partie VI) ✅ COMPLET
Les 10 étapes du §53 : `Types`, `StateCodec` (§43), `Traversal` + `TraversalTable` (§44),
`Reachability` avant/arrière (§45), `Facts` (exploreStates + buildFacts, 4 ensembles, VC-30/27),
**les 17 invariants** `INV-01..17` (registre ordonné, 1 test +/− chacun, scénarios §52), `Policies`
par phase (§47.3), `StateReducer` (simulate/commit), `validate()` (§48), **harnais 10 000 seeds**
(0 violation, 0 Part, VC-55). Pur, déterministe, testé.

### Gameplay runtime — MAP D'ENTRAÎNEMENT jouable ✅ (CORE amendé v2.1, playtest en cours)
> **⚠️ Pivot v2.1 (playtest propriétaire).** Le modèle « sac à poids + P0 plat » a été REMPLACÉ. Voir
> le CORE `docs/EXPEDITION_CORE.md` (amendé **v2.1**, changelog Annexe G) : `R-GD-82` portage universel,
> `R-GD-83` barres Vitesse/Endurance, `R-GD-84` consommables au contact, `R-GD-85` dépôt par zone.

- **Nommage nettoyé** ✅ : le suffixe `P0` (couplé à l'étape du plan, trompeur en v2.1) a été **purgé**
  partout. `Declarations/` : ChargeTiers, DangerConfig, ScoreConstants, GamePhase [6 phases fermées],
  LootTable, MovementConfig, CarryConfig, StatsConfig, **HealthConfig**, **CharacterAttributes** (contrat
  des clés d'attributs), **CarryKind**/**ResourceKind** (valeurs d'enum, source unique). `Types/GameTypes`
  + `NetTypes`. `Core/` : ChargeCore, DangerCore, DepositCore, PlayerStateCore, ReviveCore, ScoreCore,
  **StatsCore** (barres, extrait du runtime), **DamageCore** (dégâts de chute). Code mort supprimé
  (`P0Map`, `InventoryCore`). **95 tests verts.**
- **Carte ENTRAÎNEMENT** ✅ **(asset éditable, `R-RBX-15`)** : la géométrie vit dans
  `assets/maps/Entrainement.rbxmx` (relief : rampe A→B, plateformes étagées, échelle Truss, ascenseur,
  2 rampes de chute Y22/Y40, murs de périmètre ; stations portage/charge/sprint/dépôt/extraction/orbes),
  **éditable à la souris**. `Models/MapLoader` la clone au boot et **(ré)applique la couture PAR NOM**
  (`Loot_<id>`, `Orb_<KIND>`, `DepositPad`, `ExtractPad`, `ElevatorCar` → tags/attributs/prompts) ;
  `Models/MapProps` porte l'application butin/orbe. **`Models/TrainingMap` (builder par code) SUPPRIMÉ.**
  `Models/Build`.
- **RUNTIME (darklua)** ✅ : `Net` + `MatchController` (phases, démarre en PREPARATION) ;
  **`MovementAuthority`** (writer UNIQUE WalkSpeed/saut/climb, via constantes `CharacterAttributes`) ;
  **`CarryService`** (portage UNIVERSEL R-GD-82 + **portage à deux = aura de proximité `R-GD-15`** :
  un coéquipier à portée annule le malus de poids) ; **`StatsService`** (glue mince → `StatsCore` pur) ;
  `SprintService` ; `SecuredStore`+`DepositService` (dépôt par ZONE) ; `DangerDirector` + `CollapseSequencer` ;
  **`DamageService`** (dégâts de CHUTE → Vie → BLESSÉ, `R-GD-16/57`) ; `PlayerStateService`
  (states + `down`/`revive` + timer BLESSÉ→MORT) ; **`ReviveService`** (kits ×2 + réanimation auto/allié,
  `R-GD-17/48/74`) ; `ExtractionService` ; `ScoreService` ; `ElevatorController` (T-03).
  **`InventoryService` (sac) SUPPRIMÉ (v2.1).**
- **Client** ✅ : `Gameplay.client` ; **`Hud`** (barres Vie[câblée]/Vitesse/Endurance + sécurisé/danger/
  **kits**/phase/toasts BLESSÉ-MORT + écran de fin) ; `CarryHud` ; `Inputs` ; **`StartMenu`** = menu UNIQUE
  (validable **clavier ET manette** via ContextActionService + sélection GUI forcée). Caméra Roblox NATIVE.
  Boucle jouable : porter (endurance) → déposer ; sprint ; orbes ; relief ; **chute → BLESSÉ → auto-relève
  (kit) ou mort** ; Danger → effondrement → score. **VISUEL des 3 écrans (Launcher/Hud/CarryHud) en
  assets `assets/ui/*.rbxmx` éditables** (`R-RBX-15`) : `UiTemplate` les clone, les modules pilotent PAR
  NOM (l'écran de fin `EndScreen` reste construit en code, car dynamique).

### Authoring — assets éditables (`R-RBX-15`, CORE v2.2) ✅
Séparation **visuel / logique** : le visuel retouchable vit en `.rbxmx` montés sous
`ReplicatedStorage.Assets` (`assets/{maps,models,ui}`), éditable à la souris ; la logique (tags/attributs/
prompts) est appliquée **en code au chargement, PAR NOM** — jamais figée dans l'asset (elle s'y sérialise
en binaire). Contrat = **noms + tags**.
- **Carte** : `MapLoader` (clone + couture). **Props** : `assets/models/` (Model_Caisse, Model_Statue,
  Orbe_Vitesse, Orbe_Endurance) + `MapProps`. **UI** : `assets/ui/` + `UiTemplate`.
- **Développement LIVE (`./tools/dev`, 2026-08-03)** : remplace le place d'atelier ET le build/reopen
  manuel. `rojo sourcemap --watch` + `darklua process --watch` + `rojo serve build.project.json` → **une
  seule place** ouverte une fois (Studio → plugin Rojo → **Connect**), **tout visible** (cartes/UI/props/
  scripts) et **live-synced**. Édition asset → « Save to File » pour persister (synchro fichiers → Studio).
  **`atelier.project.json`/`atelier.rbxl` SUPPRIMÉS.** `lune run tools/build` = CI + publication uniquement.
- **Guide** : `README.md` § « Développement live » + « Éditer une carte » (cycle + **catalogue des noms de
  couture** — à tenir à jour à chaque nouvel objet). Entrée serveur = **`Main.server.luau`**.

## 2. Ce qui RESTE

### Fait cette session (✅ retiré du reste)
**Portage à deux** (`R-GD-15`, aura de proximité), **dégâts de chute** (`DamageCore` + `DamageService`),
**BLESSÉ → kits ×2 → réanimation auto/allié** (`R-GD-17/48/74`), **barre de Vie câblée**. Bloc B bouclé.

### Court terme — reste
- **Calibrage du feel** (données `[À CALIBRER]`) : `HealthConfig` (safeFallStuds 12 / damagePerStud 5 /
  downedCrawlMul 0.35), `PlayerStateCore.DOWNED_SECONDS` 60, barres `StatsConfig`. Le propriétaire ajuste.
- **Boussole** (`R-GD-58`) : direction camp / coéquipier blessé — non commencée.
- **Spectateur** confortable + **extraction « vraie »** (EXTRACTED → spectateur) : **différés au mode
  « Jouer »** (exigent le contexte no-respawn ; le bac à sable RESPAWNE volontairement, voir §3).
- Mécanismes à géométrie dédiée (vanne d'eau, porte 1-sens `R-GD-28`, puits DROP_ONLY `R-GD-29/30`,
  fermeture au COLLAPSE `R-GD-23`) : **partie du mode « Jouer »**.
- **Contrôleur d'escalade custom** (spike `T-02`) — rotation autour d'un pilier en grimpant : la Truss
  native ne le permet pas (Q/D ne contourne pas). Hors périmètre V1 strict (verbe = échelle, `R-GD-33`).

### Mode « Jouer » — TRANCHE 1 livrée ✅ (2026-08-03, sur `main`)
> Design + plan : `docs/superpowers/specs/2026-08-03-mode-jouer-tranche1-design.md` +
> `docs/superpowers/plans/2026-08-03-mode-jouer-tranche1.md`. Découpe en **5 tranches** ; **T1 = squelette
> de boucle** faite (8 tâches + revue + `/simplify`, CI verte 103 tests). Le bouton **« Jouer » est ACTIF**.

- **Sélection de mode (B-01)** : le serveur boote en **`LOBBY`** (aucune carte) ; le menu envoie `SelectMode`
  (remote), la 1ʳᵉ sélection **verrouille** le mode (`server/Session.luau`) → charge la carte + démarre le
  régime. **Un mode par session** (rejoindre pour changer). Enum `Declarations/GameMode` (TRAINING/PLAY).
- **Carte réelle** : `assets/maps/Jouer.rbxmx` (greybox éditable `R-RBX-15/R-AT-03` : camp `SpawnCamp` +
  `StartPad` + `DepositPad`/`ExtractPad` + corridor + salle + statue `HEAVY`). **Les cartes vivent
  désormais dans `Workspace.Maps`** (montées par Rojo, VISIBLES et éditables à la souris, côte à côte —
  Jouer décalé de +250 X pour ne pas chevaucher Entraînement). `MapLoader.activate(mapName)` **active la
  carte SUR PLACE** (couture par nom, plus de clone) ; spawn au camp actif via `RespawnLocation` ; les
  autres cartes restent des décors inertes. Couture `StartPad`→`StartPrompt` (`MapProps.applyStartPad`).
- **Boucle** : `PREPARATION → EXPEDITION` par **pad `StartPrompt` maintenu OU timer 30 s** (`server/PlayLoop.luau`,
  PLAY-only) ; Danger→`COLLAPSE`→`SCORING` (déjà câblé) ; **fin anticipée** quand tous résolus
  (`Core/MatchEndCore.isResolved/allResolved`, pur testé).
- **No-respawn PLAY (`R-GD-16`)** : `CharacterAutoLoads` par mode + spawn unique au camp. **Extraction vraie
  figeante (`R-GD-45`)** (ancrage HRP) + **spectateur minimal** (`client/SpectatorController`, caméra plongeante
  sur le camp, PLAY-only). TRAINING reste le banc de test (respawn) inchangé.

**À surveiller / findings parqués (revues, à traiter en tranches ultérieures) :**
- Joueur qui **rejoint en PLAY pendant COLLAPSE/SCORING** : spawné ALIVE, reste bloqué (hors périmètre :
  serveurs réservés). Fin anticipée **non ré-évaluée à l'entrée de phase** (solo extrait en PREPARATION →
  dead-air jusqu'aux timers). `freeze()` **ancre le HRP** au lieu de passer par `MovementAuthority` (writer
  unique) — à unifier si d'autres « gels » s'ajoutent. **Playtest Studio humain** encore requis (dont
  « solo meurt en dernier » → un seul écran de score).

### Gros blocs restants du mode « Jouer » (tranches 2-5, non commencées)
- **T2 — vraie carte & topologie** : hub + 3-4 branches (`R-GD-26`), profondeur, raccourci 1-sens
  (`R-GD-28`), puits `DROP_ONLY` géométrique (`R-GD-29/30`), salle signature.
- **T3 — mécanismes à géométrie + MVP-1** : `MonumentState` reflétant la carte, **vanne d'eau**,
  **événements transactionnels validés** (`§22`, validateur DÉJÀ prêt), fermeture COLLAPSE « en arrière » (`R-GD-23`).
- **T4 — spectateur confortable + boussole** (`R-GD-58/59`). **T5 — tableaux de score physiques** (SurfaceGui, `R-GD-60`).
- **Atelier / générateur** (Partie III CORE / Spec 4) — **demandé par le propriétaire** : script dev
  procédural (archétype + thème + budgets → N candidats) → **validation auto (validateur DÉJÀ FAIT)** →
  revue/retouche Studio → **REVALIDATION obligatoire** (R-AT-06) → publication versionnée. Le générateur
  et le round-trip Studio (export éditable ↔ revalidation) restent à bâtir ; le validateur est la
  fondation critique et existe déjà.
- **Contenu & 3D** (Spec 5, thème pyramide → tous les thèmes), **Bibliothèque & compétition** (Spec 6),
  **Progression méta** (Spec 7), **MVP-1** (brancher le validateur sur une carte runtime).

## 3. Décisions & déviations à connaître

| Sujet | Décision |
|---|---|
| Tests | **frktest** sous Lune (jest-lua utilise `script.Parent`, incompatible Lune). S0-02 mis à jour. |
| selene | pas d'auto-découverte des configs imbriqués → lint **par zone** avec `--config` + lint `deny` pour rendre la pureté bloquante. |
| **darklua** | **Installé + configuré** (`seaofvoices/darklua@0.19.0`, `.darklua.json`, `build.project.json`, `tools/build.luau`). Le RUNTIME peut consommer les modules purs `@Shared` (convertis au build). Débloque le câblage P0/MVP-1. |
| Dossier | renommé `PROJET EXPEDITION` → `projet_expedition`. `main.rbxl` supprimé (récupérable git `af923ae`). |
| **Pivot gameplay v2.1** | Décidé par le propriétaire au playtest, **consigné DIRECTEMENT dans le CORE** (v2.1, Annexe G — le propriétaire veut la bible à jour, les specs sont jetables). Portage universel (plus de sac, `InventoryService` supprimé), barres Vitesse/Endurance, consommables au contact, dépôt par zone. |
| **Caméra** | Caméra Roblox **NATIVE** (le custom `CameraController`/`Settings` a été **supprimé** — le propriétaire l'a exigé). Invert-Y/sensibilité = réglages Roblox natifs (Échap). Menu = **un seul** (« Entraînement ») ; pas de 2ᵉ menu par-dessus le launcher. |
| **⚠️ Bug build (corrigé)** | `darklua process` **n'efface pas sa sortie** → après un `git rm`/`git mv`, les vieux fichiers restaient dans `.build/processed` et étaient **buildés en doublon** (ancien menu + ancienne caméra tournaient en parallèle !). `tools/build.luau` **supprime maintenant `.build/processed` avant chaque build**. Toujours rebuild après un rename/delete. |
| **Studio ne recharge pas** | Studio ne recharge PAS un `.rbxl` déjà ouvert : **fermer et rouvrir** `.build/ProjetExpedition.rbxl` après chaque `lune run tools/build`. |
| **⛔ ZÉRO duplication** | Interdiction FORMELLE (exigée par le propriétaire), inscrite dans `CLAUDE.md` § Conventions. Une règle/valeur/algo a UNE source (Core/, Declarations/, helper). Factoriser tout de suite ; `/simplify` traque le résiduel. |
| **Nommage** | Suffixe `P0` PURGÉ (couplé à l'étape du plan, trompeur v2.1). Enums centralisés : clés d'attributs → `Declarations/CharacterAttributes` ; valeurs → `Declarations/CarryKind`/`ResourceKind` (même classe de bug qu'une faute de frappe silencieuse). |
| **Assets éditables (`R-RBX-15`, CORE v2.2)** | Visuel (carte/props/UI) en `.rbxmx` éditables Studio (`assets/`), logique appliquée PAR NOM au chargement (`MapLoader`/`MapProps`/`UiTemplate`) ; jamais figée dans l'asset (binaire). Catalogue des noms = `README.md` (à tenir à jour). **Tableaux de score physiques** (SurfaceGui) + **split `Main`→Launcher/Preparation/Scoring** : différés au **mode « Jouer »** (le bac à sable n'a pas de vraies phases → modules vides prématurés). |
| **Source de dégâts V1** | La **CHUTE** (`DamageCore`, `HealthConfig`) : universelle, exploite le relief, télégraphiée par la hauteur (`R-GD-57`). Les pièges (§10) viendront avec le contenu. |
| **Respawn bac à sable** | La carte ENTRAÎNEMENT est un **banc de test** → le respawn Roblox est **ACTIF** (retour au camp après la mort). Le « aucun respawn → spectateur » (`R-GD-16`/`R-GD-58`) est **réservé au mode « Jouer »**. PlayerStateService remet ALIVE au respawn ; kits rechargés au respawn (vrai mode : 2/expédition, non rechargeables). |
| **Manette dans Studio** | La manette marche (caméra) mais Roblox EFFACE `GuiService.SelectedObject` → `AutoSelectGuiEnabled=false` + ré-accroche + validation via **ContextActionService** (A/Entrée). Escalade de pilier à la manette = limite moteur (`T-02`). |
| **Tours de chute = rampes** | L'escalade Truss ne permet pas de contourner un pilier (surtout manette) → les points hauts de test se montent par **rampe** (marche, fiable). |
| Amendements CORE | `AMENDEMENTS-CORE-proposes.md` : A1-A4 (enums contenu, thème `MAYA`, sarcophage, grille) en attente ; A5-A9 (gameplay v2.1) **repliés dans le CORE**. Objectif à terme : **tous les thèmes** du backlog (l'archi le permet). |

## 4. Étape technique darklua — ✅ FAIT

Le code pur (`Validator/`, `P0Core/`, `Declarations/`) utilise `require("@Shared/...")` (résolu par
`.luaurc` sous Lune). En Roblox runtime, ces alias **ne résolvent pas**. **darklua** les convertit au
build. Config livrée :
1. `rokit add seaofvoices/darklua@0.19.0` (dans `rokit.toml`). Nécessite `rokit trust seaofvoices/darklua`.
2. **`.darklua.json`** : règle unique `convert_require`, `current` = `path` avec `sources`
   (`Shared`→`./src/shared`, `Server`, `Client`, `DevPackages`, `Packages`, `Tests`), `target` =
   `roblox` + `rojo_sourcemap: ./sourcemap.json`. (Règle unique ⇒ pas de minification, code lisible en Studio.)
3. **`tools/build.luau`** (aussi appelé par `tools/ci.luau`, étape 4) : `rojo sourcemap
   default.project.json` → `darklua process src/{shared,server,client}` → `.build/processed/*` →
   `rojo build build.project.json`. `src/atelier` **n'est pas traité** (requires `@lune` non mappables)
   ni dans l'arbre de build. Vérifié machine : `@Shared/Types/P0Types` →
   `require(script.Parent.Parent:FindFirstChild('Types'):FindFirstChild('P0Types'))`.
4. Résolution runtime finale confirmée **en Studio** (test humain) — le code généré est prouvablement
   des chemins d'instance valides.

## 5. Comment lancer / tester (rappel)

```bash
export PATH="$HOME/.rokit/bin:$PATH"     # si outils introuvables
./tools/dev                              # DÉV LIVE (défaut) : watch sourcemap+darklua + rojo serve -> Studio « Connect »
lune run tools/ci                        # qualité + build (doit finir « ✓ CI verte »)
lune run src/atelier/cli/harness -- 10000
lune run tools/build                     # build one-shot -> .build/ProjetExpedition.rbxl (CI + publication seulement)
```

## 6. Prompt de continuation (à coller dans la nouvelle session)

> Tu reprends le développement de **PROJET EXPEDITION**
> (`/Users/pasquelin/Applications/roblox/projet_expedition`) — jeu d'extraction coopératif Roblox (Luau).
>
> ⛔ **OBLIGATION NON NÉGOCIABLE — AVANT TOUTE ACTION, TOUTE QUESTION, TOUT OUTIL :**
> 1. Lis **INTÉGRALEMENT** `docs/EXPEDITION_CORE.md` — la **BIBLE** (source de vérité de design, **v2.2**,
>    enums **fermés** `R-EN-52`, éditée directement via §0.4 + changelog Annexe G).
> 2. Lis **INTÉGRALEMENT** `CLAUDE.md` — conventions, architecture, commandes, garde-fous.
>
> Tu ne produis **rien** tant que ces deux lectures ne sont pas faites **en entier**. Tu **cites les
> identifiants** (`R-GD`/`R-EN`/`D`/`T`…) dans le code et les décisions. Puis lis **ce fichier**
> (`ETAT-ET-SUITE.md`) pour l'état exact. Les `docs/superpowers/specs/` et `plans/` sont **partiellement
> obsolètes** (ancien P0 à sac/carte plate) : la vérité vit dans le **CORE + ETAT-ET-SUITE**.
>
> **Contexte (tout commité, CI verte, 96 tests)** : Validateur ✅ (17 invariants, harnais 10 000 seeds).
> Gameplay **v2.1** entièrement câblé dans le **bac à sable ENTRAÎNEMENT** (portage universel `R-GD-82`,
> barres Vitesse/Endurance `R-GD-83`, orbes au contact `R-GD-84`, dépôt par zone `R-GD-85`, chute → BLESSÉ
> → kits/réanimation `R-GD-16/17/48/74` → mort, Danger → effondrement → score ; caméra Roblox native, menu
> unique). **Architecture « assets éditables » `R-RBX-15`** (CORE v2.2) : carte (`assets/maps/`, chargée
> par `Models/MapLoader` ; l'ancien `TrainingMap` builder est **SUPPRIMÉ**), props (`assets/models/` +
> `MapProps`), UI (`assets/ui/` + `UiTemplate`) — **tout éditable à la souris**. **Workflow = DÉV LIVE
> `./tools/dev`** (une place, tout visible, live-sync ; Studio → Rojo → Connect ; l'atelier et le build/
> reopen manuels sont SUPPRIMÉS) ; guide `README.md` (catalogue des noms de couture). Entrée serveur =
> `Main.server.luau`. Toolchain **rokit** (`export PATH="$HOME/.rokit/bin:$PATH"`), `lune run tools/ci`
> (inclut le build), **frktest** (pas jest-lua), **selene** par zone pure (`deny`).
>
> **🎯 OBJECTIF DE LA SESSION : le MODE « JOUER » (le vrai jeu).** Le plus gros bloc. Boucle
> `PREPARATION (camp) → EXPEDITION → COLLAPSE → SCORING` sur une **vraie carte DISTINCTE du bac à sable**
> (construite à la main en asset éditable — `R-AT-03`, pas besoin du générateur), **no-respawn +
> spectateur + extraction vraie** (`R-GD-16/45/58`), **mécanismes à géométrie** (vanne d'eau, porte 1-sens
> `R-GD-28`, puits `DROP_ONLY` `R-GD-29`, fermeture « en arrière » au COLLAPSE `R-GD-23`), **tableaux de
> score PHYSIQUES** (SurfaceGui dans le camp, `R-GD-60` — voulu par le propriétaire, PAS un HUD 2D), et
> **MVP-1** = brancher le **validateur** sur cette carte (événements transactionnels validés, §22). Activer
> le bouton « Jouer » (aujourd'hui désactivé).
>
> ⚠️ **Ne code pas d'emblée : c'est trop gros.** Commence par un **brainstorming** (skill Superpowers) pour
> le **découper en tranches livrables** et produire un spec, puis attaque la 1ʳᵉ tranche — proposée :
> **squelette de boucle de phases + carte minimale à la main + bouton « Jouer »**, avant d'empiler
> mécanismes / spectateur / validateur. Le propriétaire tranche les priorités.
>
> **Pièges** : le **DÉV LIVE `./tools/dev`** résout `@Shared` via `darklua --watch` (le live-sync sert
> `.build/processed`, pas `src` directement) — Rojo synchronise **fichiers → Studio** (édition souris d'un
> asset → « Save to File » pour persister) ; `darklua` n'efface pas sa sortie → `tools/dev` nettoie
> `.build/processed` au démarrage (relance-le après un rename/delete de module) ; **le visuel vit en assets
> `.rbxmx` — ne le reconstruis PAS en code** (`R-RBX-15` ; métadonnées appliquées PAR NOM au chargement,
> cf. `MapLoader`/`MapProps`/`UiTemplate`) ; `InventoryService` (sac) supprimé en v2.1.
>
> **Respecte** : commits par tâche, `--!strict`, autorité serveur, cœurs purs testés / runtime en requires
> instance, `lune run tools/ci` **vert** avant chaque commit, citer les identifiants du CORE. Le
> propriétaire teste le ressenti en Studio ; toi tu livres et vérifies (CI + build).

## 6bis. Ancien prompt (P0, conservé pour historique)

> Reprends le développement de **PROJET EXPEDITION** (`/Users/pasquelin/Applications/roblox/projet_expedition`).
> Lis d'abord `CLAUDE.md` puis `docs/superpowers/ETAT-ET-SUITE.md` pour l'état exact et les
> décisions/déviations. La source de vérité de design est `docs/EXPEDITION_CORE.md` ; les specs sont
> dans `docs/superpowers/specs/`, les plans dans `docs/superpowers/plans/` (dont le plan maître).
>
> État : Fondations ✅, Validateur ✅ (17 invariants, harnais 10 000 seeds, 95 tests verts), **darklua** ✅.
> **Gameplay v2.1 câblé** : carte ENTRAÎNEMENT (`TrainingMap`, relief) jouable — portage universel
> (R-GD-82), barres Vitesse/Endurance (R-GD-83), orbes au contact (R-GD-84), dépôt par zone (R-GD-85),
> Danger→effondrement→score, caméra Roblox native, menu unique. `InventoryService` supprimé.
> Toolchain rokit (`export PATH="$HOME/.rokit/bin:$PATH"`), `lune run tools/ci` (inclut le build),
> **frktest** (pas jest-lua), **selene** par zone pure (`deny`).
>
> **⚠️ Lire d'abord le CORE amendé v2.1** (`docs/EXPEDITION_CORE.md`, changelog Annexe G) : c'est la
> BIBLE, éditée directement (les specs sont jetables). Enums fermés (R-EN-52). Pièges : `darklua` n'efface
> pas sa sortie (le build la nettoie ; toujours rebuild après rename/delete) ; Studio ne recharge pas un
> `.rbxl` ouvert (fermer/rouvrir).
>
> Objectif : selon le propriétaire — soit **peaufiner le feel** du bac à sable (portage à 2, calibrage
> barres, boussole), soit **le mode « Jouer »** (vraie boucle PREPARATION→EXPEDITION), soit
> **blessé/kits/dégâts**, soit démarrer l'**Atelier/générateur** (Spec 4, validateur déjà prêt). Respecte :
> commits par tâche, `--!strict`, autorité serveur, cœurs purs testés / runtime en requires instance,
> `lune run tools/ci` vert avant chaque commit, citer les identifiants du CORE. Je (propriétaire) teste
> le ressenti en Studio ; toi tu livres et vérifies (CI + build).
>
> Continue.

## 7. À FAIRE — feuille de route pour continuer le dev (compte rendu)

> Ordre indicatif ; **le propriétaire tranche la priorité**. « ✅ fondation prête » = la brique dure existe déjà.

### A. Confirmer le feel du bac à sable (playtest en cours)
- Calibrage : dégâts de chute (`HealthConfig`), durée BLESSÉ (`DOWNED_SECONDS`), barres (`StatsConfig`),
  portage/rampes/dépôt-zone/orbes. → ajuster les constantes (données pures) selon le ressenti.

### B. Court terme — mécaniques ✅ FAIT cette session (sauf boussole)
1. **Portage à deux** (`R-GD-15`) ✅ — aura de proximité (un coéquipier proche annule le malus de poids).
2. **Dégâts + Vie utile + blessé/kits** (`R-GD-16/17/48/74`) ✅ — source = **chute** (`DamageCore`) ;
   `BLESSÉ (rampe) → kits ×2 → réanimation auto (10 s)/allié (4 s) → sinon MORT`. Barre Vie câblée.
3. **Boussole** (`R-GD-58`) — **reste à faire** (`CompassController` : direction camp / blessé).
4. **Spectateur** + **extraction « vraie »** (`EXTRACTED → spectateur`, `R-GD-45`) — **différés au mode
   « Jouer »** (exigent le no-respawn ; le bac à sable respawne volontairement).

### C. Le MODE « JOUER » = le vrai jeu (gros bloc)
- Vraie boucle **`PREPARATION` (camp) → `EXPEDITION` → `SCORING`** (phases `§3.1`) avec une **vraie carte**
  (camp + monument), **distincte** du bac à sable ENTRAÎNEMENT. Activer le bouton « Jouer (bientôt) ».
- Mécanismes à géométrie dédiée : **vanne d'eau**, **porte 1-sens** (`R-GD-28`), **puits DROP_ONLY**
  (`R-GD-29/30`), fermeture de passages « en arrière » au COLLAPSE (`R-GD-23`).

### D. ATELIER / GÉNÉRATEUR (Partie III CORE / Spec 4) — **demandé par le propriétaire**
- Script **dev hors ligne** (Lune) : `archétype + thème + budgets → N candidats` → **validation auto**
  (les 17 invariants — **validateur DÉJÀ FAIT ✅**) → filtrage/classement → **revue + retouche Studio**
  (fichier éditable) → **REVALIDATION obligatoire** (`R-AT-06`) → **publication versionnée**.
- Reste à bâtir : le **générateur** (étapes 1-2) et le **round-trip Studio** (export éditable ↔ revalidation).
  La géométrie n'est **pas** la source de vérité (`R-EN-09`) : la logique vit dans un graphe/données.

### E. Blocs lointains (CORE Parties III/V/VII)
- **Contenu & 3D** (Spec 5) : thème **pyramide** puis **tous les thèmes** du backlog (couture `Model→MeshPart`).
- **Bibliothèque & compétition** (Spec 6), **Progression méta** (Spec 7), **MVP-1** (brancher le validateur
  sur une carte runtime).

### Rappels transverses (à chaque tâche)
- `lune run tools/ci` **vert** (lint + format + tests + **build**) avant tout commit ; un commit par tâche.
- Cœurs purs (zéro API Roblox) testés sous Lune ; runtime en requires par **instance** ; darklua convertit
  les `@Shared` des cœurs au build. Autorité **serveur** pour score/butin/Danger/états.
- Toute nouvelle règle/enum/valeur → **amender le CORE** (§0.4 : changelog + version + Annexe I si dépréciation).
