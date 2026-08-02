# Spec 2 — `P0` : la carte manuelle jouable (prototype de plaisir)

> **Statut :** proposé · **Date :** 2026-08-02 · **Auteur :** préparation de session
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) (v2.0), en particulier
> **§ 54** (`P0`), **§ 3-8** (règles de jeu), **§ 12** (trésors), **§ 57-58** (périmètre et ordre),
> **Annexe F** (spikes `T-02`, `T-03`, `T-10`).
> **Socle :** [`Spec 0 — Architecture & Fondations`](./2026-08-02-architecture-fondations-design.md).
> **Rôle de ce document :** décrire **comment construire** le bloc `P0` — modules, fichiers,
> interfaces, structures de données, plan de tests, ordre, critères de sortie. Ce spec **ne
> redéfinit aucun design** : il cite les identifiants (`R-GD-xx`, `T-xx`) et exécute.
> **Dépend de :** Spec 0 (toolchain rokit/rojo/lune/wally, garde-fous selene, couche `Declarations/`,
> structure `src/{shared,server,client,atelier}`, greybox par builders Luau, conventions). Ce spec
> **hérite** de Spec 0 et ne le contredit jamais.

## 0. Rappel : la dépendance humaine non automatisable

`P0` est le **prototype de plaisir** (`R-GD-79`). L'agent de code livre **tout le Luau + le blockout
greybox** ; il **ne peut pas** livrer la seule chose qui compte vraiment ici :

- **Le jugement de fun à 4 joueurs** (`R-GD-80`, `R-GD-81`). Les cinq questions du § 54.2 ne se
  répondent **sur aucun document** ni aucun test automatisé. Si `P0` n'est pas amusant à quatre, le
  projet **s'arrête ou se reconçoit** — c'est le seul point du plan où l'arrêt est acceptable.
- **Le ressenti des trois spikes bloquants** de `P0` (Annexe F) : `T-02` (escalade), `T-03`
  (ascenseur ancré `CFrame` avec joueur dessus), `T-10` (**sensation du portage lourd — priorité
  absolue**). Le code produit une implémentation jouable ; **l'humain juge la sensation**.

> Conséquence pour ce spec : les critères de sortie sont scindés en **automatiques** (vérifiables par
> machine) et **humains** (§ 7, § 12). Aucun critère automatique ne peut valider `P0` seul.

## 1. Objectif et périmètre

### 1.1 Objectif

Produire **une seule carte, faite à la main, laide et fonctionnelle** (`R-GD-79`, § 54.1), jouable de
bout en bout à 3-4 joueurs, contenant juste assez de systèmes pour répondre aux cinq questions du
§ 54.2. `P0` est **scripté** : aucun système émergent, aucune donnée générée.

### 1.2 Dans le périmètre (in-scope)

Repris strictement de la table § 54.1 :

- Carte manuelle **~8 salles**, blockout greybox (builders Luau, `models/`, § 6 de ce spec).
- **Camp** fonctionnel avec **dépôt définitif** (`R-GD-20`, `R-GD-40`).
- Une **branche** de profondeur réelle (§ 7.4, mais posée à la main).
- **Vanne d'eau** scriptée : `WATER_LOW` / `WATER_HIGH` (`R-EN-02`).
- **Ascenseur à réparer** ouvrant une route porteur (`R-GD-07` heavy, spike `T-03`).
- Un objet **`HEAVY`** : une **statue** (§ 12, `R-GD-14`).
- Joueur **`DOWNED` (BLESSÉ) portable**, mêmes règles de traversée que le `HEAVY` (§ 4.4).
- **Raccourci** : une **porte à sens unique** (`R-GD-28`).
- Un **puits d'extraction** `DROP_ONLY` (`R-GD-29`).
- **Danger scripté 0 → 5** avec **effondrement final** (`COLLAPSE`) (§ 6, § 54.1).
- **Décision réelle** : « déposer maintenant » vs « repartir chercher la relique » (§ 54.1).
- Déplacements : **marche / sprint / saut** (base `Humanoid`) + **escalade / échelle**
  (contrôleur custom, spike `T-02`) (`R-GD-32`, § 8).
- **Charge en poids** (§ 4.2), **états joueur** `ALIVE/DOWNED/DEAD/SPECTATING/EXTRACTED` (§ 4.4,
  Annexe B), **kits de réanimation ×2** (§ 4.5), **extraction volontaire** (§ 3.2), **score serveur
  simplifié** (§ 3.4).

### 1.3 Hors périmètre (hors-scope) — explicite

Par `R-GD-79` et le § 54, `P0` n'a **NI** :

- **NI générateur** (Partie III / atelier) — la carte est posée à la main (`R-AT-03`).
- **NI validateur** (Partie VI) ni `MonumentState` / `StateReducer` (Partie II) — l'état de la carte
  est **scripté en dur**, pas piloté par le graphe. Ceux-ci arrivent en **Spec 1** (validateur) et
  **Spec 3 / `MVP-1`** (modèle d'états). `P0` **ne dépend d'aucun** de ces deux modules.
- **NI compétition** (`FREE`/`RANKED`, classements, tentatives, DataStores, cycle UTC — § 34-40).
- **NI décor / art final** — greybox uniquement (`R-GD-79`, Spec 0 § 6).
- **NI ennemis, NI boss, NI IA de combat** — le § 54.1 n'en liste aucun ; le Danger de `P0` est une
  **pression environnementale scriptée** (voir `S2-08`), pas du peuplement (`R-GD-39`/`R-EN-06`
  relèvent de la Spec 5).
- **NI nage** (`T-01`) : l'eau de la vanne est un **état de zone scripté** qui bloque/ouvre des
  arêtes et modifie le franchissement ; on ne nage pas dans `P0` (Annexe F : `T-01` ne bloque pas
  `P0` « si l'eau y est scriptée »).
- **NI boussole complète, NI onboarding, NI musée** — une boussole **minimale** suffit (§ 5.11).
- **NI persistance** : une session `P0` ne sauvegarde rien.

## 2. Contenu de la carte `P0` (table § 54.1 → blockout concret)

Assemblage manuel de **8 salles** à des `CFrame` fixes (voir `models/maps/P0Map.luau`, § 6). Table de
correspondance élément de design → salle → système à câbler :

| # | Salle (id) | Élément § 54.1 | Fonction | Systèmes câblés (§ 5) |
|---|---|---|---|---|
| S0 | `CAMP` | Camp | Spawn, dépôt définitif, extraction, racine boussole | Dépôt (5.7), Extraction (5.8), Score (5.9) |
| S1 | `ENTRANCE_HUB` | Hub d'entrée | 3 sorties : branche eau, branche verticale, raccourci | Déplacement (5.1) |
| S2 | `WATER_ROOM` | Vanne eau `WATER_LOW/HIGH` | Baisser l'eau ouvre le passage vers S3 | Vanne (5.6c) |
| S3 | `CLIMB_ROOM` | Salle verticale (échelle) | Montée requise (bloquée si `HEAVY`) | Escalade `T-02` (5.1c) |
| S4 | `ELEVATOR_ROOM` | Ascenseur à réparer | `ELEVATOR_BROKEN→FIXED` ; seule route porteur montante | Ascenseur `T-03` (5.6a) |
| S5 | `TREASURE_ROOM` | Statue `HEAVY` | Contient la statue à rapporter | Portage `HEAVY` `T-10` (5.2) |
| S6 | `SANCTUARY` | Salle profonde | Contient la **relique** (`RELIC`) → la décision | Inventaire (5.4), Danger (5.8) |
| S7 | `SHORTCUT_ROOM` | Porte sens unique + puits | Raccourci vers camp + puits `DROP_ONLY` | Porte 1-sens (5.6b), Puits (5.8b) |

Topologie posée à la main (respecte `R-GD-26` hub, `R-GD-28` raccourci garanti, `R-GD-34`
bidirectionnalité verticale via l'ascenseur) :

```
                 ┌──────── S2 WATER ──── S3 CLIMB ──┐
   S0 CAMP ── S1 HUB ──── S4 ELEVATOR ── S5 TREASURE ┴─ S6 SANCTUARY
                 └────────────── S7 SHORTCUT (porte 1-sens → S0, puits DROP_ONLY → S0)
```

**La décision réelle** émerge de la géométrie : la statue (S5, `HEAVY`) exige l'ascenseur réparé
(S4) pour remonter (`R-EN-07` : « au moins un état atteignable » avec route porteur camp) ; la
relique (S6) est plus profonde. Le joueur doit choisir : sécuriser la statue **maintenant** via
l'ascenseur/le puits, ou pousser plus loin sous un Danger qui monte.

## 3. Architecture du bloc `P0`

`P0` s'insère dans la structure Spec 0 § 4 **sans nouvelle racine**. Il ajoute des modules sous
`src/{shared,server,client}` et des builders sous `models/`. Il **ne touche ni** `src/shared/Validator/`
**ni** `src/atelier/` (garde-fous `expedition-pure` non concernés — `P0` est du runtime, `std = roblox`).

### 3.1 Principe de découpe testable (hérité de Spec 0 § 10)

Chaque système à logique non triviale est scindé en **deux modules** :

- un **cœur pur** (`*Core.luau`) — Luau `--!strict`, **zéro API Roblox**, fonctions déterministes
  prenant/retournant des tables. **Testé par jest-lua** (§ 8).
- une **liaison runtime** (`*Service.luau` / `*Controller.luau`) — branche le cœur sur les
  `Instance`, `RemoteEvent`, `Humanoid`, physique. **Testée par l'humain** en Studio.

> Ce découpage rend le score, la charge, les états, la progression du Danger **prouvables par
> machine** tout en isolant le physique/ressenti (portage, escalade, ascenseur) pour le test humain.

### 3.2 Arborescence ajoutée

```
src/shared/
├── Declarations/               # ★ data-driven (Spec 0 § 4.1) — sous-ensemble P0
│   ├── Enums.luau              #   (réutilise Annexe B : PlayerState, LootClass, EdgeState, GamePhase…)
│   ├── ChargeTiers.luau        #   § 4.2 — paliers de charge
│   ├── LootTableP0.luau        #   § 12 — objets présents sur la carte P0
│   ├── DangerConfigP0.luau     #   § 6 — timeline scriptée 0→5 + effets par palier
│   └── ScoreConstantsP0.luau   #   § 3.4 — constantes de score (sous-ensemble)
├── Types/
│   ├── P0Types.luau            #   PlayerRecord, CarryState, DangerState, ScoreBreakdown, MapRef
│   └── NetTypes.luau           #   payloads des remotes (typés)
├── P0Core/                     # ★ cœurs purs, testés jest-lua (zéro API Roblox)
│   ├── ChargeCore.luau         #   poids → palier, modificateurs de vitesse (§ 4.2)
│   ├── InventoryCore.luau      #   ramassage/dépôt, comptabilité poids, HEAVY hors sac (§ 4.3)
│   ├── PlayerStateCore.luau    #   machine ALIVE↔DOWNED→DEAD→SPECTATING/EXTRACTED (§ 4.4)
│   ├── ReviveCore.luau         #   kits ×2, durées de canalisation (§ 4.5)
│   ├── DepositCore.luau        #   TRANSPORTED→SECURED irréversible (§ 5)
│   ├── DangerCore.luau         #   avance du Danger, monotonie, seuils de palier (§ 6)
│   └── ScoreCore.luau          #   formule simplifiée, serveur uniquement (§ 3.4)
src/server/
├── MatchController.luau        #   machine de phases LOBBY→…→SCORING (1 carte)
├── ChargeService.luau          #   applique ChargeCore au Humanoid (WalkSpeed, sprint, endurance)
├── InventoryService.luau       #   autorité sac (LIGHT/MEDIUM/RELIC), remotes ramassage
├── CarryService.luau           #   ★ portage HEAVY 2 mains + portage DOWNED (T-10) — signature
├── PlayerStateService.luau     #   applique PlayerStateCore, timer DOWNED, chute du sac à la mort
├── ReviveService.luau          #   kits, canalisation relève (soi/équipier)
├── DepositService.luau         #   dépôt au camp (irréversible, Danger inchangé — R-GD-21)
├── ExtractionService.luau      #   extraction volontaire ~3 s (R-GD-45), puits DROP_ONLY (R-GD-29)
├── DangerDirector.luau         #   déroule DangerConfigP0, publie le palier, arme les effets
├── CollapseSequencer.luau      #   Danger 5 : fermetures scriptées en arrière (R-GD-23)
├── ElevatorController.luau     #   ★ spike T-03 — ancré CFrame, joueur dessus
├── WaterValveController.luau   #   état de zone WATER_LOW/HIGH scripté (R-EN-03)
├── OneWayDoorController.luau   #   raccourci sens unique (R-GD-28)
├── ScoreService.luau           #   autorité score (R-GD-08), calcule en fin de partie
└── Net.luau                    #   registre des RemoteEvent/RemoteFunction (unique point)
src/client/
├── InputController.luau        #   verbes (marche/sprint/saut), interactions (ProximityPrompt)
├── ClimbController.luau        #   ★ spike T-02 — contrôleur d'escalade custom
├── CarryHud.luau               #   invites de prise/abandon HEAVY & portage DOWNED
├── Hud.luau                    #   palier de charge (R-GD-12), Danger, valeur sécurisée
├── CompassController.luau      #   boussole minimale (§ 5.11) — camp, équipier DOWNED
└── SpectatorController.luau    #   caméra libre après DEAD (R-GD-58, simplifié)
models/                         # § 6 — builders greybox + assemblage de la carte
├── kit/…                       #   primitives partagées (Part ancrée, wedge, échelle)
├── camp/…, rooms/…, corridors/…, props/…, mechanisms/…
└── maps/P0Map.luau             #   assemblage manuel des 8 salles (CFrame fixes)
tests/P0/                       # § 8 — specs jest-lua des cœurs purs
```

### 3.3 Interfaces (contrats de modules)

Signatures normatives des cœurs purs (le runtime les enveloppe). Types détaillés dans
`src/shared/Types/P0Types.luau`.

```lua
-- ChargeCore (§ 4.2)
ChargeCore.tierOf(weight: number, capacity: number) -> { tier: number, ratio: number,
    walkMul: number, sprintAllowed: boolean, climbAllowed: boolean, pickupAllowed: boolean }

-- InventoryCore (§ 4.3) — HEAVY n'entre jamais dans le sac (R-GD-14)
InventoryCore.tryPickup(bag: Bag, item: Item) -> (ok: boolean, bag: Bag, reason: string?)
InventoryCore.drop(bag: Bag, itemId: string) -> (bag: Bag, dropped: Item)
InventoryCore.totalWeight(bag: Bag) -> number

-- PlayerStateCore (§ 4.4) — transitions pures, aucun respawn (R-GD-16)
PlayerStateCore.transition(rec: PlayerRecord, event: StateEvent, now: number) -> PlayerRecord
-- events: HP_ZERO, DOWNED_TIMEOUT, REVIVED, DIED, EXTRACT, SPECTATE

-- ReviveCore (§ 4.5) — 2 kits, non rechargeables (R-GD-17), auto-relève plus longue (R-GD-48)
ReviveCore.beginRevive(kits: number, mode: "SELF" | "ALLY") -> (ok: boolean, channelSeconds: number)
ReviveCore.consumeKit(kits: number) -> number

-- DepositCore (§ 5) — irréversible (R-GD-40), n'affecte pas le Danger (R-GD-21)
DepositCore.deposit(secured: SecuredLoot, carried: CarriedLoot) -> SecuredLoot

-- DangerCore (§ 6) — entier 0..5 monotone croissant (R-GD-22)
DangerCore.advance(state: DangerState, dt: number, config: DangerConfig) -> DangerState  -- level jamais décroissant

-- ScoreCore (§ 3.4) — seul le sécurisé compte (R-GD-07), serveur uniquement (R-GD-08)
ScoreCore.compute(inputs: ScoreInputs, consts: ScoreConstants) -> ScoreBreakdown
```

## 4. Systèmes à implémenter

Chaque système cite ses règles ; le **cœur pur** est testé machine, la **liaison** est jugée humain.

### 4.1 Déplacement — marche / sprint / saut / escalade

- **Marche / sprint / saut** : base `Humanoid` (`R-GD-32`, § 8). Sprint gouverné par `ChargeCore`
  (`sprintAllowed`) et l'endurance. `InputController` (client) → `ChargeService` (serveur autorité
  sur `WalkSpeed`).
- **Escalade / échelle** (`ClimbController`, **spike `T-02`**) : contrôleur custom, **seul verbe
  vertical du MVP** (§ 8). Sur `P0`, une échelle en S3. Le franchissement vertical DOIT être
  **bidirectionnel garanti** (`R-GD-34`). Escalade **interdite** au palier de charge 70-100 %
  (`ChargeCore.climbAllowed = false`) et interdite en portage `HEAVY` (`R-GD-13`).
- **Anti-triche minimal** : plausibilité serveur des déplacements (`R-RBX-13`) — pour `P0`, contrôle
  de distance/vitesse basique côté `ChargeService`.
- **Jugement humain :** `T-02` — l'escalade est-elle fiable et agréable ?

### 4.2 Portage `HEAVY` à deux mains — mécanique **signature** (priorité absolue)

`CarryService` — **le cœur de `P0`** (`R-GD-73`, § 57, **spike `T-10`, priorité absolue**).

- L'objet `HEAVY` (statue) **n'entre jamais dans le sac** (`R-GD-14`), occupe **les deux mains**,
  **lâchable à tout moment** (`R-GD-14`). Attachement/weld sur le porteur, autorité serveur.
- Contraintes de traversée : en portage `HEAVY`, **escalade / nage interdites** (`R-GD-13`) → le
  porteur DOIT emprunter l'ascenseur (S4) ou le puits (S7). C'est ce qui crée la décision.
- **Portage à deux = bonus, jamais verrou** (`R-GD-15`) : deux porteurs **suppriment le malus de
  vitesse** ; un porteur seul avance mais lent. **Aucun contenu inaccessible en solo.**
- Couture d'art : la logique parle à des `Attachment`s de prise (« mains »), pas à la géométrie
  (Spec 0 § 6). Remplacer la statue greybox par un mesh ne touche pas `CarryService`.
- **Jugement humain :** `T-10` — prise en main, poids perçu, animation, contrainte de traversée,
  abandon. Question 1 du § 54.2 : « Est-ce agréable de ramasser et transporter une statue ? »

### 4.3 Portage du joueur `DOWNED` (BLESSÉ)

Réutilise `CarryService` : un joueur `DOWNED` **occupe le même emplacement qu'un `HEAVY`, avec les
mêmes restrictions de traversée** (§ 4.4). Il **rampe**, ne combat pas, n'actionne aucun mécanisme.
`R-GD-74` : l'état DOIT être **long, lisible, visible à distance** (rendu greybox + `CompassController`).

### 4.4 Charge en poids

`ChargeCore` + `ChargeService` (§ 4.2). Capacité de base **100** (`R-GD-11`, `[À CALIBRER]` →
`ChargeTiers.luau`). Paliers (`R-GD-10`, table § 4.2) :

| Ratio | Effet (données `ChargeTiers.luau`) |
|---|---|
| 0-40 % | aucun |
| 40-70 % | vitesse −15 %, endurance réduite |
| 70-100 % | vitesse −35 %, **sprint et escalade impossibles** |
| >100 % | **ramassage refusé** |

`R-GD-12` : paliers **affichés en clair** (`Hud.luau`) — jamais de surprise.

### 4.5 États du joueur

`PlayerStateCore` + `PlayerStateService` (§ 4.4, enum Annexe B `ALIVE/DOWNED/DEAD/SPECTATING/EXTRACTED`).

```
ALIVE ──(HP=0)──► DOWNED ──(timer 60 s)──► DEAD ──► SPECTATING
                    │
                    └──(relève / kit)──► ALIVE
ALIVE ──(extraction volontaire)──► EXTRACTED
```

- `DOWNED` : timer **60 s** (`[À CALIBRER]`), rampe, ne combat/actionne pas, portable (§ 4.3),
  soignable (§ 4.5). C'est la principale fenêtre de sauvetage (`R-GD-74`).
- `DEAD` : **le sac tombe au sol** avec tout son contenu et l'équipement (§ 4.4) → passage
  `SPECTATING`. **Aucun respawn** (`R-GD-16`).
- Le mort peut **quitter et relancer sans attendre l'équipe**, sans pénalité (`R-GD-59`).

### 4.6 Kits de réanimation ×2

`ReviveCore` + `ReviveService` (§ 4.5). **2 kits** pour toute l'expédition, **non rechargeables**
(`R-GD-17`). Utilisable **sur soi** en `DOWNED` avec canalisation **nettement plus longue** que sur
un équipier (`R-GD-48`) ; même règle solo/équipe.

### 4.7 Camp & dépôt définitif

`DepositCore` + `DepositService` (§ 5). Le camp (S0) est **zone sûre** (`R-GD-20`) : ni Danger, ni
piège, ni événement structurel. **Dépôt = passage `SÉCURISÉ`, irréversible** (`R-GD-40`) ; le butin
sécurisé **survit à la défaite** (`R-GD-46`). **Déposer n'augmente PAS le Danger** (`R-GD-21`,
`DangerConfigP0` : source « dépôt » = 0).

### 4.8 Danger scripté 0 → 5 + effondrement final

`DangerCore` + `DangerDirector` + `CollapseSequencer` (§ 6, § 54.1).

- **Entier serveur unique 0-5, monotone croissant** (`R-GD-22`, `R-GD-24`). Sur `P0` la progression
  est **une timeline scriptée** (`DangerConfigP0.luau`) : base temporelle + impulsions ponctuelles
  (coffre/relique pris, piège déclenché) ; **jamais** au dépôt.
- **Palier 2 → 4 DOIT changer le comportement observable** (`R-GD-75`) — critère de validation
  (question 3, § 54.2). Effets `P0` **sans ennemis** (voir `S2-08`) : secousses/gravats croissants
  (palier 3), effondrements et **fermetures de passages** + alarme (palier 4), pièges télégraphiés.
- **Tout piège létal est télégraphié** (`R-GD-57`) : son + lumière + amorçage + marque au sol.
- **Palier 5 = `COLLAPSE`** : `CollapseSequencer` ferme des passages **en arrière des joueurs,
  jamais devant** (`R-GD-23`), sur 60-90 s (`[À CALIBRER]`). Fin de partie si `COLLAPSE` arrive à
  terme (§ 3.2).

### 4.9 Mécanismes de carte

- **Ascenseur** (`ElevatorController`, **spike `T-03`**) : `ELEVATOR_BROKEN → ELEVATOR_FIXED`
  (`R-EN-02`), pièce **ancrée pilotée par `CFrame`/`Tween` avec joueur dessus** (`R-RBX-09/10`,
  spike `T-03`). Une fois réparé, ouvre l'**unique route porteur** montante pour la statue
  (`R-EN-07`). Bidirectionnel garanti (`R-GD-34`). Jugement humain : `T-03`.
- **Vanne d'eau** (`WaterValveController`) : **état de zone** `WATER_LOW/HIGH` (`R-EN-02`, `R-EN-03`),
  **scripté** (pas de nage, pas de `T-01`). Baisser l'eau franchit l'arête vers S3.
- **Porte à sens unique** (`OneWayDoorController`) : raccourci **ouvrable depuis le côté profond**
  vers le camp (`R-GD-28`), garanti.

### 4.10 Extraction volontaire & puits

`ExtractionService` (§ 3.2, § 7.5).

- **Extraction volontaire, irréversible** (`R-GD-45`) : au camp, maintenir « Terminer l'expédition »
  ~3 s → `EXTRACTED` ; le butin porté est **versé au sécurisé** (`R-GD-06`). Puis `SPECTATING`.
- **Puits d'extraction** `DROP_ONLY` (S7) : envoie au camp un **sac, un `HEAVY`, ou le sac d'un
  mort** (`R-GD-29`). **Un joueur ne peut pas l'emprunter** (`R-GD-30`). Soupape du cas « l'ascenseur
  casse pendant qu'on remonte la statue » (§ 7.5).

### 4.11 Score serveur (simplifié pour `P0`)

`ScoreCore` + `ScoreService` (§ 3.4). **Serveur uniquement** (`R-GD-08`), **seul le sécurisé compte**
(`R-GD-07`). Version `P0` simplifiée (pas de compétition) — constantes dans `ScoreConstantsP0.luau` :

```
Score = Σ valeur(butin sécurisé) + Σ bonus(reliques) + bonus_résultat − morts × MALUS_MORT
```

`P0` **omet** : `secrets`, `COEFF_TEMPS`, `bonus_coopération`, `MALUS_PIEGE`, majorant, plafonds
(`R-GD-61`) — ils relèvent des Specs 6/15. L'écran de fin affiche **la valeur sécurisée d'abord, en
grand** (`R-GD-60`, `R-GD-77`) : ceci nourrit la question 4 (« envie de relancer »).

## 5. Modèles 3D greybox concernés

Tout en **builders Luau greybox low-poly** dans `models/`, derrière la couture `Model → MeshPart` de
Spec 0 § 6 : `Anchored` (`R-RBX-09`), `CanCollide=false` par défaut sur le décor (`R-EN-46`), movers
en `CFrame`/`Tween` sur pièce ancrée (`R-RBX-10`), budget d'instances déclaré par module (`R-MOD-12`).
La logique ne référence **jamais** la géométrie : elle parle à des `Attachment`s / volumes nommés.

| Builder (`models/…`) | Rôle | Attachments / volumes logiques |
|---|---|---|
| `kit/Primitives.luau` | Part ancrée, wedge, sol, mur — briques partagées | — |
| `camp/CampModel.luau` | Camp (S0) : zone sûre, socle de dépôt, borne d'extraction | `DepositVolume`, `ExtractPrompt`, `CampRoot` |
| `rooms/RoomModel.luau` | Salle générique paramétrable (S1, S6) | `SpawnPads`, `DoorSlots` |
| `rooms/WaterRoom.luau` | S2 : bassin + volume d'eau greybox | `WaterZoneVolume` |
| `rooms/ClimbRoom.luau` | S3 : salle verticale | `ClimbSurface`, `LadderTop/Bottom` |
| `rooms/ElevatorRoom.luau` | S4 : cage d'ascenseur | `ElevatorCarSlot`, `ElevatorRail` |
| `rooms/TreasureRoom.luau` | S5 : socle de la statue | `HeavySpawn` |
| `rooms/ShortcutRoom.luau` | S7 : porte 1-sens + puits | `OneWayDoorSlot`, `ShaftDropVolume` |
| `corridors/Corridor.luau` | Couloirs de liaison | `DoorSlots` |
| `props/Statue.luau` | Objet `HEAVY` (statue) | `CarryGrip_L/R`, `CarryHitbox` |
| `props/Loot.luau` | Butin `LIGHT/MEDIUM/RELIC` (pièce, gemme, vase, masque, relique) | `PickupPrompt` |
| `mechanisms/Valve.luau` | Vanne d'eau | `ValvePrompt` |
| `mechanisms/Elevator.luau` | Cabine d'ascenseur ancrée | `RideVolume`, `RepairPrompt` |
| `mechanisms/OneWayDoor.luau` | Porte à sens unique | `OpenPrompt`(côté profond) |
| `mechanisms/ExtractionShaft.luau` | Puits `DROP_ONLY` | `ShaftDropVolume` |
| `props/Ladder.luau` | Échelle (S3) | `ClimbSurface` |
| `maps/P0Map.luau` | **Assemblage manuel** des 8 salles à `CFrame` fixes | `CampRoot` (racine boussole) |

Carte **« laide » et fonctionnelle** assumée (§ 54.1) : le blockout sert le ressenti, pas l'esthétique.

## 6. Les cinq questions de validation humaine (§ 54.2, `R-GD-80`)

Critères de test **HUMAIN** — playtest **4 joueurs**, dans cet ordre. Aucune ne se répond sur
document ni par test automatisé.

1. **Est-ce agréable de ramasser et transporter une statue ?** (valide `T-10`, § 4.2)
2. **Une équipe comprend-elle d'elle-même qu'elle devrait retourner au camp ?** (valide la lisibilité
   de la boucle logistique, § 4.7/§ 4.11)
3. **Le passage de Danger 2 à Danger 4 modifie-t-il réellement son comportement ?** (`R-GD-75`, § 4.8)
4. **Une partie perdue donne-t-elle immédiatement envie d'en relancer une ?** (§ 4.11, `R-GD-46/59`)
5. **Les joueurs racontent-ils spontanément ce qui leur est arrivé ?**

`R-GD-81` : **si `P0` n'est pas amusant à quatre, aucun ajout ne le sauvera** — arrêt ou reconception
à ce point. Ces réponses **priment sur tous les critères automatiques** du § 12.

## 7. Plan de tests automatisés (jest-lua, via Lune — Spec 0 § 10)

Seuls les **cœurs purs** (§ 3.1) sont testables machine ; le physique/ressenti est **test humain**
(§ 6). `tests/P0/*.spec.luau`. Chaque cœur : au moins un cas nominal + un cas limite.

| Cible | Cas de test |
|---|---|
| `ChargeCore` | frontières exactes des paliers 40/70/100 % ; `walkMul` par palier ; `sprintAllowed`/`climbAllowed=false` en 70-100 % ; `pickupAllowed=false` > 100 % (§ 4.2) |
| `InventoryCore` | ramassage refusé si dépasse 100 % ; poids total = somme ; **`HEAVY` jamais accepté dans le sac** (`R-GD-14`) ; drop rend l'objet |
| `PlayerStateCore` | `ALIVE→DOWNED` à HP 0 ; `DOWNED→DEAD` au timeout ; `DOWNED→ALIVE` par relève ; **aucun chemin de respawn** (`R-GD-16`) ; `EXTRACT→EXTRACTED` irréversible |
| `ReviveCore` | 2 kits → 1 → 0 ; refus à 0 ; **non-rechargeable** ; canalisation SELF > ALLY (`R-GD-48`) |
| `DepositCore` | `TRANSPORTED→SECURED` ; **irréversible** (pas de retour) ; total sécurisé cumulatif ; dépôt n'émet **aucun** delta Danger (`R-GD-21`) |
| `DangerCore` | **monotonie** (niveau jamais décroissant, `R-GD-22`) ; franchissement des seuils 0→5 ; impulsion relique ; **dépôt = +0** ; déclenche `COLLAPSE` au niveau 5 |
| `ScoreCore` | score = Σ sécurisé + bonus − morts×MALUS ; **butin porté non compté** (`R-GD-07`) ; **défaite conserve le déposé** (`R-GD-46`) ; déterministe / serveur (`R-GD-08`) |

Intégration au `tools/ci.luau` de Spec 0 : `selene` → `stylua --check` → **jest-lua `tests/P0/`**.
Le bloc est « fini côté machine » quand ce script est **vert** (mais pas validé — voir § 6).

## 8. Ordre de construction interne du bloc

Reflète § 58 (livrables 1-3) : **plaisir d'abord**, portage prioritaire.

1. **Fondations données + cœurs purs** : `Declarations/` (P0), `Types/`, `P0Core/*` + leurs specs
   jest-lua. **Zéro API Roblox, prouvable machine.** (Découple le testable du physique.)
2. **Greybox + carte** : builders `models/*` + `maps/P0Map.luau`. Le blockout charge dans Studio
   via `rojo build` (couture attachments en place).
3. **Déplacement + escalade** (`InputController`, `ChargeService`, `ClimbController` — **spike `T-02`**).
4. **Portage `HEAVY` + portage `DOWNED`** (`CarryService`, `CarryHud` — **spike `T-10`, priorité
   absolue**). *La mécanique signature ; tout le reste en dépend (§ 58 #2).*
5. **Charge + inventaire + états joueur + kits** (`InventoryService`, `PlayerStateService`,
   `ReviveService`, `Hud`).
6. **Camp + dépôt + extraction + puits** (`DepositService`, `ExtractionService`).
7. **Mécanismes** : `ElevatorController` (**spike `T-03`**), `WaterValveController`,
   `OneWayDoorController`.
8. **Danger scripté 0→5 + `COLLAPSE`** (`DangerDirector`, `CollapseSequencer`). *Vérifie que
   l'escalade change le comportement (§ 58 #3).*
9. **Score serveur + HUD/boussole + spectateur** (`ScoreService`, `CompassController`,
   `SpectatorController`, écran de fin `R-GD-60`).
10. **CI vert + build jouable** → **remise au playtest 4 joueurs** (§ 6).

## 9. Dépendances

- **Spec 0** (obligatoire) : toolchain rokit, `rojo build`, `Declarations/`, structure `src/`,
  greybox derrière couture, `tools/ci.luau`, conventions (`--!strict`, en-têtes de traçabilité).
  `P0` **hérite** de tout cela.
- **Spikes bloquants `P0`** (Annexe F, à lever dans le périmètre de `P0`) :
  - `T-02` — contrôleur d'escalade / échelle.
  - `T-03` — ascenseur ancré piloté par `CFrame` avec joueur dessus.
  - `T-10` — **sensation du portage lourd — priorité absolue.**
- **Aucune dépendance** au **validateur** (Spec 1) ni au **modèle d'états** (Spec 3) — `P0` est
  scripté (`R-AT-03`, Annexe H.3 : « `P0` peut commencer immédiatement »).
- `T-01` (eau) **ne bloque pas** `P0` : l'eau y est **scriptée** (Annexe F).

## 10. Décisions de ce spec

| ID | Décision | Justification |
|---|---|---|
| `S2-01` | `P0` est **scripté**, sans `Validator/` ni `StateModel/` ; état de carte en dur | `R-GD-79`, `R-AT-03` : le plaisir avant le moteur (§ 58, `R-GD-44`) |
| `S2-02` | Chaque système = **cœur pur testable** + **liaison runtime** jugée humain | Rend charge/états/score/Danger prouvables machine, isole le ressenti (Spec 0 § 10) |
| `S2-03` | Carte = assemblage manuel `models/maps/P0Map.luau`, 8 salles à `CFrame` fixes | Manuelle, laide, fonctionnelle (§ 54.1) |
| `S2-04` | Portage `HEAVY` et portage `DOWNED` partagent **`CarryService`** | Même emplacement, mêmes restrictions de traversée (§ 4.4) |
| `S2-05` | Eau = **état de zone scripté** `WATER_LOW/HIGH`, **pas de nage** | Évite `T-01` hors périmètre `P0` (Annexe F) |
| `S2-06` | Score `P0` **simplifié** : sécurisé + bonus résultat − morts | Pas de compétition en `P0` ; formule complète en Specs 6/15 |
| `S2-07` | Boussole **minimale** (camp + équipier `DOWNED`) uniquement | `R-GD-53` sous-ensemble ; onboarding hors `P0` |
| `S2-08` | Danger `P0` = **pression environnementale scriptée**, **sans ennemis** | § 54.1 ne liste aucun ennemi ; peuplement = Spec 5. **Risque de calibrage** de la question 3 signalé au test humain (`R-GD-75`) |
| `S2-09` | `P0` **ne persiste rien** ; pas de DataStore | Compétition/persistance = Partie V (Specs 6+) |
| `S2-10` | Tous les `[À CALIBRER]` (capacité 100, timer 60 s, seuils Danger, constantes score) vivent dans `Declarations/` | Principe P3 de Spec 0 ; ajustables pendant le playtest sans toucher au code |

## 11. Critères de sortie du bloc `P0`

### 11.1 Automatiques (vérifiables par machine)

1. `rojo build` produit un lieu chargeable **contenant la carte `P0` complète** (8 salles + camp).
2. `selene src/` passe (runtime `std = roblox` ; les zones pures ne sont pas concernées par `P0`).
3. `stylua --check src/ tests/` passe.
4. `lune run tools/ci` exécute **`tests/P0/`** vert : **chaque cœur pur** (§ 7) a ≥ 1 cas nominal
   + 1 cas limite, tous verts.
5. Tous les modules `P0` portent leur **en-tête de traçabilité** citant les identifiants du doc
   (Spec 0 § 9, principe P8).

### 11.2 Humains (obligatoires — priment, § 6)

6. Un **playtest à 4 joueurs** a été mené sur la carte `P0` complète.
7. Les **cinq questions** du § 54.2 (`R-GD-80`) ont reçu une réponse observée, pas supposée.
8. Les **spikes `T-10`, `T-02`, `T-03`** sont jugés « bons au ressenti » (portage lourd d'abord).
9. **Décision de continuation** prise sur `R-GD-81` : `P0` amusant à quatre → poursuite vers
   `MVP-1` ; sinon → **arrêt ou reconception**, seul point du plan où l'arrêt est acceptable.

> Les critères 1-5 prouvent que le code est correct et livrable. Ils **ne prouvent pas** que `P0`
> est réussi : seuls 6-9 le font.
