# Mode « Jouer » — Boucle branchée sur le hub — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Brancher une vraie partie sur le portail Jouer — PREPARATION (chrono + join) → EXPEDITION (Danger, portage, budget de vies) → extraction/effondrement → SCORING → retour hall — en réutilisant le gameplay v2.1.

**Architecture:** Un coordinateur serveur `PlaySession` (modèle A, session globale) pilote `MatchController` et détient l'état de session, le set de participants, le chrono de PREPARATION et le budget de vies par joueur. La seule règle décidable (mort → respawn vs spectateur) est un cœur pur `LivesCore` testé ; tout le reste est de l'orchestration runtime jugée en Studio. `Session` (mode-lock de l'ère menu) est retiré.

**Tech Stack:** Roblox / Luau `--!strict` ; rojo + darklua ; tests frktest sous Lune (cœurs purs uniquement) ; requires par instance côté runtime, alias `@Shared` côté pur.

## Global Constraints

- **Source de vérité design** = `docs/EXPEDITION_CORE.md` **v2.4** ; citer les identifiants (`R-GD-86`, etc.) en commentaire.
- **⛔ ZÉRO DUPLICATION** : une règle/valeur/algorithme a une seule source ; chercher l'existant (`grep`) avant d'écrire.
- Autorité serveur pour états/score/butin/Danger/**vies** (`R-GD-08`, `R-RBX-11`, `R-GD-19`) ; le client n'envoie que des requêtes.
- **Cœurs purs** (`Core/`, `Declarations/`) : `std = expedition-pure` (deny `pairs`/`game`/`workspace`/`Instance`/`task`/`math.random`) ; itérer par `ipairs` sur liste ordonnée.
- `lune run tools/ci` **vert** (selene par zone + stylua --check + tests + build darklua) avant chaque commit ; **un commit par tâche** ; `stylua src/ tests/ tools/` avant la CI.
- Runtime **jugé humain en Studio** (`./tools/dev` + Rojo Connect) — les tâches runtime n'ont pas de test unitaire, mais un critère de vérification Studio explicite.
- `export PATH="$HOME/.rokit/bin:$PATH"` pour lune/rojo/selene/stylua.

---

### Task 1: `LivesConfig` + `LivesCore` (cœur pur, TDD)

**Files:**
- Create: `src/shared/Declarations/LivesConfig.luau`
- Create: `src/shared/Core/LivesCore.luau`
- Create: `tests/cores/lives_core.spec.luau`

**Interfaces:**
- Produces:
  - `LivesConfig.DEFAULT: number` (= 3), `LivesConfig.ATTRIBUTE: string` (= "Lives")
  - `LivesCore.onDeath(lives: number): { action: "RESPAWN" | "SPECTATE", remaining: number }`
    — `lives >= 1` → `{ action = "RESPAWN", remaining = lives - 1 }` ; `lives <= 0` → `{ action = "SPECTATE", remaining = 0 }`.

- [ ] **Step 1: Write the failing test**

`tests/cores/lives_core.spec.luau` :
```lua
--!strict
local frktest = require("@DevPackages/frktest")
local test = frktest.test
local check = frktest.assert.check
local LivesCore = require("@Shared/Core/LivesCore")

return function()
	test.suite("LivesCore", function()
		test.case("respawn tant qu'il reste des vies", function()
			local r = LivesCore.onDeath(3)
			check.equal(r.action, "RESPAWN")
			check.equal(r.remaining, 2)
		end)
		test.case("dernière vie -> respawn puis 0 restant", function()
			local r = LivesCore.onDeath(1)
			check.equal(r.action, "RESPAWN")
			check.equal(r.remaining, 0)
		end)
		test.case("à 0 vie -> spectateur", function()
			local r = LivesCore.onDeath(0)
			check.equal(r.action, "SPECTATE")
			check.equal(r.remaining, 0)
		end)
	end)
end
```

- [ ] **Step 2: Run test to verify it fails**

Run: `export PATH="$HOME/.rokit/bin:$PATH" && lune run tools/run-tests`
Expected: FAIL (module `@Shared/Core/LivesCore` introuvable).

- [ ] **Step 3: Write `LivesConfig`**

`src/shared/Declarations/LivesConfig.luau` :
```lua
--!strict
-- PROJET EXPEDITION — LivesConfig : source unique du budget de vies (R-GD-86, amendement v2.4). `DEFAULT`
-- si la map ne porte pas l'attribut `ATTRIBUTE` ; override par map via cet attribut (zéro édition de carte
-- requise). Zone pure.
local LivesConfig = {
	DEFAULT = 3, -- [À CALIBRER] (R-GD-86)
	ATTRIBUTE = "Lives", -- attribut optionnel sur le Model de la map
}

return LivesConfig
```

- [ ] **Step 4: Write `LivesCore`**

`src/shared/Core/LivesCore.luau` :
```lua
--!strict
-- PROJET EXPEDITION — LivesCore (pur, R-GD-86/87) : décide, à une mort RÉELLE, si le joueur réapparaît
-- (il lui restait des vies) ou passe spectateur (0 vie). La relève depuis BLESSÉ (R-GD-87) NE passe PAS
-- par ici (elle ne consomme pas de vie). Déterministe, zéro API Roblox.
export type Outcome = { action: "RESPAWN" | "SPECTATE", remaining: number }

local LivesCore = {}

function LivesCore.onDeath(lives: number): Outcome
	if lives >= 1 then
		return { action = "RESPAWN", remaining = lives - 1 }
	end
	return { action = "SPECTATE", remaining = 0 }
end

return LivesCore
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `export PATH="$HOME/.rokit/bin:$PATH" && lune run tools/run-tests`
Expected: PASS (106 tests : 103 + 3).

- [ ] **Step 6: Format + CI + commit**

```bash
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/ && lune run tools/ci
git add src/shared/Declarations/LivesConfig.luau src/shared/Core/LivesCore.luau tests/cores/lives_core.spec.luau
git commit -m "feat(core): LivesCore + LivesConfig — budget de vies par map (R-GD-86)"
```

---

### Task 2: `PlaySession` — machine de session + participants + autorisation d'entrée

**Files:**
- Create: `src/server/PlaySession.luau`
- Modify: `src/server/Main.server.luau` (démarrer `PlaySession` ; retirer le futur `Session`/`PlayLoop` en Task 5)

**Interfaces:**
- Consumes: `MatchController.setPhase`, `MatchController.getPhase`, `GamePhase.*`, `Workspace.Maps`.
- Produces (le reste du plan s'appuie dessus) :
  - `PlaySession.start()`
  - `PlaySession.getState(): string` — `"IDLE" | "PREPARATION" | "EXPEDITION" | "COLLAPSE" | "SCORING"`
  - `PlaySession.canEnter(): boolean` — vrai si `IDLE` ou `PREPARATION`
  - `PlaySession.onEnterJouer(player: Player)` — appelé quand un joueur entre dans Jouer (démarre/rejoint)
  - `PlaySession.isParticipant(player: Player): boolean`
  - `PlaySession.isExpedition(): boolean` — vrai si `EXPEDITION` ou `COLLAPSE`

- [ ] **Step 1: Écrire `PlaySession` (squelette état + participants)**

`src/server/PlaySession.luau` :
```lua
--!strict
-- PROJET EXPEDITION — PlaySession : coordinateur UNIQUE de l'expédition Jouer (modèle A, C-01). Détient
-- l'état de session, le set de participants et (Tasks 3-4) le chrono + le budget de vies. Pilote
-- MatchController. Autorité serveur (R-GD-19). Remplace l'ancien Session (mode-lock menu). Runtime : instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)

local PlaySession = {}

-- État interne : "IDLE" quand aucune expédition ; sinon on suit la phase de MatchController.
local state = "IDLE"
local participants: { [Player]: boolean } = {}

function PlaySession.getState(): string
	return state
end

function PlaySession.isExpedition(): boolean
	return state == GamePhase.EXPEDITION or state == GamePhase.COLLAPSE
end

function PlaySession.isParticipant(player: Player): boolean
	return participants[player] == true
end

-- On peut entrer dans Jouer seulement hors expédition en cours (C-05) : IDLE ou PREPARATION.
function PlaySession.canEnter(): boolean
	return state == "IDLE" or state == GamePhase.PREPARATION
end

-- Un joueur entre dans Jouer : démarre la PREPARATION si IDLE, sinon rejoint comme participant.
function PlaySession.onEnterJouer(player: Player)
	if state == "IDLE" then
		state = GamePhase.PREPARATION
		participants[player] = true
		MatchController.setPhase(GamePhase.PREPARATION)
		-- Task 3 : démarrer le chrono ici.
	elseif state == GamePhase.PREPARATION then
		participants[player] = true
	end
end

function PlaySession.start()
	-- Suivre la phase pilotée par MatchController (Danger 5 -> COLLAPSE, etc.) pour garder `state` à jour.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.EXPEDITION
			or phase == GamePhase.COLLAPSE
			or phase == GamePhase.SCORING
		then
			state = phase
		end
	end)
	-- Nettoyage au départ d'un joueur.
	Players.PlayerRemoving:Connect(function(player)
		participants[player] = nil
	end)
end

return PlaySession
```

- [ ] **Step 2: Démarrer `PlaySession` dans `Main.server`**

Dans `src/server/Main.server.luau`, ajouter le require près des autres services serveur :
```lua
local PlaySession = require(script.Parent.PlaySession)
```
et, dans la section 4 (navigation) juste avant `PortalService.start()` :
```lua
PlaySession.start() -- coordinateur d'expédition Jouer (C-01) ; PortalService lui délègue l'entrée
```

- [ ] **Step 3: Vérifier en Studio + CI + commit**

Studio (`./tools/dev` + Rojo Connect + Play) : le hub fonctionne toujours (spawn hall, portails). `PlaySession` est dormant tant que rien ne l'appelle (branché en Task 6). Aucune régression visible.
```bash
export PATH="$HOME/.rokit/bin:$PATH" && stylua src/ && lune run tools/ci
git add src/server/PlaySession.luau src/server/Main.server.luau
git commit -m "feat(play): PlaySession — état de session + participants (C-01)"
```

---

### Task 3: PREPARATION — chrono d'attente + StartPad + diffusion HUD

**Files:**
- Modify: `src/shared/Net.luau` (ajouter l'event `PrepCountdown`)
- Modify: `src/server/PlaySession.luau` (chrono + StartPad → EXPEDITION)
- Modify: `src/client/Hud.luau` (afficher le compte à rebours)

**Interfaces:**
- Consumes: `PlaySession.onEnterJouer` (Task 2), `ProximityPromptService`, `Net.event("PrepCountdown")`.
- Produces: diffusion `Net "PrepCountdown"` payload `{ seconds: number }` (`seconds = 0` quand la fenêtre se ferme) ; `PlaySession` passe en `EXPEDITION` via `MatchController`.

- [ ] **Step 1: Déclarer l'event `PrepCountdown`**

Dans `src/shared/Net.luau`, `EVENT_NAMES`, après `"MatchPhase",` ajouter :
```lua
	"PrepCountdown", -- {seconds} : compte à rebours de PREPARATION (C-02) ; 0 = fenêtre fermée
	"Lives", -- {count} : vies restantes du joueur local (R-GD-86) [Task 4]
```

- [ ] **Step 2: Chrono + StartPad dans `PlaySession`**

En tête de `PlaySession.luau`, requires additionnels :
```lua
local ProximityPromptService = game:GetService("ProximityPromptService")
local Net = require(ReplicatedStorage.Shared.Net)
```
Constante + jeton de chrono (invalide un chrono en vol si on lance plus tôt) :
```lua
local PREP_COUNTDOWN = 30 -- [À CALIBRER] (C-02, R-GD-03 esprit : <30 s avant d'entrer)
local prepToken = 0
```
Fonction de lancement d'expédition (source unique) et démarrage du chrono :
```lua
local function beginExpedition()
	if state ~= GamePhase.PREPARATION then
		return
	end
	prepToken += 1 -- annule un éventuel timer de chrono encore en vol
	Net.event("PrepCountdown"):FireAllClients({ seconds = 0 })
	MatchController.setPhase(GamePhase.EXPEDITION) -- Task 2 onPhase met state = EXPEDITION
end

local function startCountdown()
	prepToken += 1
	local myToken = prepToken
	task.spawn(function()
		for remaining = PREP_COUNTDOWN, 1, -1 do
			if prepToken ~= myToken then
				return -- lancé plus tôt (StartPad) : ce chrono est annulé
			end
			Net.event("PrepCountdown"):FireAllClients({ seconds = remaining })
			task.wait(1)
		end
		if prepToken == myToken then
			beginExpedition()
		end
	end)
end
```
Dans `PlaySession.onEnterJouer`, remplacer le commentaire `-- Task 3` par `startCountdown()`.
Dans `PlaySession.start()`, brancher le StartPad (lancer plus tôt, B-03) :
```lua
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, _player: Player)
		if prompt.Name == "StartPrompt" then
			beginExpedition()
		end
	end)
```

- [ ] **Step 3: Afficher le chrono côté client (`Hud`)**

Dans `src/client/Hud.luau`, s'abonner à `PrepCountdown` et écrire dans le label de phase existant (ou un label dédié). Repérer l'endroit où le Hud lit `Net.event("MatchPhase")` et ajouter, sur le même modèle :
```lua
Net.event("PrepCountdown").OnClientEvent:Connect(function(payload)
	local seconds = payload.seconds
	-- Réutilise le label de phase : "PREPARATION — départ dans 12 s" ; 0 = efface le compteur.
	Hud.setCountdown(seconds) -- helper à ajouter, cf. étape suivante
end)
```
Ajouter dans `Hud` un helper `Hud.setCountdown(seconds: number)` qui met à jour le texte du label de phase (`"PREPARATION — départ dans " .. seconds .. " s"` si `seconds > 0`, sinon le texte de phase nominal). Suivre le style d'écriture des autres setters du `Hud` (piloté par nom, `R-RBX-15`).

- [ ] **Step 4: Vérifier en Studio + CI + commit**

Studio : entrer dans Jouer (temporairement, via un appel manuel ou après Task 6) déclenche le chrono ; le HUD décompte ; maintenir le `StartPad` lance plus tôt (chrono → 0). *(Si Task 6 pas encore faite, tester en appelant `PlaySession.onEnterJouer(player)` depuis la console serveur.)*
```bash
export PATH="$HOME/.rokit/bin:$PATH" && stylua src/ && lune run tools/ci
git add src/shared/Net.luau src/server/PlaySession.luau src/client/Hud.luau
git commit -m "feat(play): PREPARATION chrono + StartPad (C-02, B-03)"
```

---

### Task 4: Budget de vies — respawn au camp vs spectateur

**Files:**
- Modify: `src/server/PlaySession.luau` (budget par joueur + `onDeath` + diffusion `Lives`)
- Modify: `src/server/PlayerStateService.luau` (déléguer l'issue de la mort à `PlaySession`)
- Modify: `src/server/Main.server.luau` (régime de respawn : `CharacterAutoLoads = false`, respawn manuel)
- Modify: `src/client/Hud.luau` (compteur de vies)

**Interfaces:**
- Consumes: `LivesCore.onDeath` (Task 1), `LivesConfig` (Task 1), `PlaySession.isParticipant`/`isExpedition` (Task 2).
- Produces:
  - `PlaySession.getLives(player: Player): number`
  - `PlaySession.resolveDeath(player: Player): "RESPAWN" | "SPECTATE" | "HALL"` — décide et **décrémente** le budget si participant en expédition ; diffuse `Lives` ; renvoie `HALL` pour un non-participant (respawn au hall).
  - `PlaySession.spawnFor(player: Player)` — (ré)apparition au bon endroit : camp Jouer si participant en expédition, sinon hall.

- [ ] **Step 1: Budget + décision dans `PlaySession`**

Requires additionnels dans `PlaySession.luau` :
```lua
local Workspace = game:GetService("Workspace")
local LivesCore = require(ReplicatedStorage.Shared.Core.LivesCore)
local LivesConfig = require(ReplicatedStorage.Shared.Declarations.LivesConfig)
```
Table de vies + lecture du budget de la map (défaut si pas d'attribut) :
```lua
local lives: { [Player]: number } = {}

local function mapLives(): number
	local maps = Workspace:FindFirstChild("Maps")
	local jouer = maps and maps:FindFirstChild("Jouer")
	local attr = jouer and jouer:GetAttribute(LivesConfig.ATTRIBUTE)
	return (typeof(attr) == "number" and attr) or LivesConfig.DEFAULT
end
```
Au verrouillage EXPEDITION (`beginExpedition`, avant `setPhase`), initialiser le budget de chaque participant et diffuser :
```lua
	for player in participants do
		lives[player] = mapLives()
		Net.event("Lives"):FireClient(player, { count = lives[player] })
	end
```
> Note : `for player in participants` itère une table associative de `Player` (runtime, `std = roblox` — `pairs` autorisé hors zones pures).

API de décision + spawn :
```lua
function PlaySession.getLives(player: Player): number
	return lives[player] or 0
end

-- Emplacement d'apparition : SpawnCamp de Jouer si participant en expédition, sinon hall Launch.
local function spawnLocation(player: Player): SpawnLocation?
	local maps = Workspace:FindFirstChild("Maps")
	if not maps then
		return nil
	end
	local mapName = (PlaySession.isParticipant(player) and PlaySession.isExpedition()) and "Jouer"
		or "Launch"
	local map = maps:FindFirstChild(mapName)
	return map and map:FindFirstChildWhichIsA("SpawnLocation", true) :: SpawnLocation?
end

function PlaySession.spawnFor(player: Player)
	local spawn = spawnLocation(player)
	if spawn then
		player.RespawnLocation = spawn
	end
	player:LoadCharacter()
end

-- Décide de l'issue d'une mort RÉELLE (une seule fois par mort ; décrémente le budget si applicable).
--  · participant + expédition active -> budget de vies (RESPAWN camp / SPECTATE à 0) ;
--  · participant en SCORING (monument fermé) -> SPECTATE (plus de respawn) ;
--  · non-participant (hall/idle) -> HALL (respawn au hall).
function PlaySession.resolveDeath(player: Player): string
	if PlaySession.isParticipant(player) then
		if PlaySession.isExpedition() then
			local outcome = LivesCore.onDeath(lives[player] or 0)
			lives[player] = outcome.remaining
			Net.event("Lives"):FireClient(player, { count = outcome.remaining })
			return outcome.action -- "RESPAWN" (au camp) | "SPECTATE"
		end
		return "SPECTATE" -- fin de partie : plus de vie qui compte
	end
	return "HALL"
end
```

- [ ] **Step 2: Déléguer l'issue de la mort dans `PlayerStateService`**

Objectif : à une mort réelle, décider AVANT de marquer `DEAD` — respawn (jamais `DEAD`, sinon « résolu » transitoire → fin de partie à tort) ou spectateur. Dans `PlayerStateService.luau`, ajouter en tête `local PlaySession = require(script.Parent.PlaySession)`, puis **remplacer toute la fonction `applyDeath`** par :
```lua
local function applyDeath(player: Player)
	local rec = ensure(player)
	if rec.status == "DEAD" or rec.status == "SPECTATING" or rec.status == "EXTRACTED" then
		return
	end
	CarryService.drop(player) -- l'objet porté retombe au sol (R-GD-82)
	local outcome = PlaySession.resolveDeath(player) -- décide + décrémente le budget (R-GD-86)
	if outcome == "SPECTATE" then
		records[player] = PlayerStateCore.transition(rec, "DIED", 0)
		deaths += 1
		broadcast(player)
		records[player] = PlayerStateCore.transition(records[player], "SPECTATE", 0)
		broadcast(player)
		local char = player.Character
		local humanoid = char and char:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Health = 0
		end
	else
		-- RESPAWN (camp) ou HALL : réapparition SANS passer par DEAD. onCharacter (PlayerLifecycle)
		-- remet le statut ALIVE. Une mort suivie de respawn ne compte pas dans `deaths` (seule la mort
		-- définitive -> SPECTATE pénalise le score, R-GD-07).
		PlaySession.spawnFor(player)
	end
end
```

- [ ] **Step 3: Régime de respawn manuel dans `Main.server`**

Dans `src/server/Main.server.luau`, section 5/6 : garder `Players.CharacterAutoLoads = false` (ne PAS le repasser à `true`), et remplacer la boucle de spawn + `PlayerAdded` par un spawn qui délègue à `PlaySession.spawnFor` :
```lua
Players.CharacterAutoLoads = false
local function sendToLaunch(player: Player)
	PlaySession.spawnFor(player) -- IDLE/non-participant -> hall (RespawnLocation = SpawnLaunch)
end
for _, player in ipairs(Players:GetPlayers()) do
	sendToLaunch(player)
end
Players.PlayerAdded:Connect(sendToLaunch)
```
> `spawnFor` d'un non-participant vise le hall (cf. `spawnLocation`). Le `launchSpawn`/désactivation des autres `SpawnLocation` reste inchangé au-dessus.

- [ ] **Step 4: Compteur de vies côté client (`Hud`)**

Dans `src/client/Hud.luau`, s'abonner à `Lives` et afficher le compteur (sur le modèle du label `Kits` existant) :
```lua
Net.event("Lives").OnClientEvent:Connect(function(payload)
	Hud.setLives(payload.count) -- helper à ajouter, style identique aux autres setters
end)
```
Ajouter `Hud.setLives(count: number)` qui met à jour un label « Vies : N » (réutiliser le gabarit d'un indicateur existant, `R-RBX-15`).

- [ ] **Step 5: Vérifier en Studio + CI + commit**

Studio : lancer une expédition (Task 6 branchée, ou appel manuel), mourir (chute Y élevée / bouton) : réapparition **au camp** avec `Vies −1` ; à 0 vie, la mort passe **spectateur** (pas de respawn). Au hall (hors expédition), la mort respawn au hall.
```bash
export PATH="$HOME/.rokit/bin:$PATH" && stylua src/ && lune run tools/ci
git add src/server/PlaySession.luau src/server/PlayerStateService.luau src/server/Main.server.luau src/client/Hud.luau
git commit -m "feat(play): budget de vies — respawn camp vs spectateur (R-GD-86/87)"
```

---

### Task 5: Extraction PLAY + fin de partie + retour hall + reset ; retrait de `Session`

**Files:**
- Modify: `src/server/ExtractionService.luau` (remplacer `Session.isPlay()` par `PlaySession.isExpedition()`)
- Modify: `src/server/PlaySession.luau` (fin anticipée + SCORING → retour hall + reset)
- Modify: `src/server/SecuredStore.luau` (ajouter `reset()`)
- Delete: `src/server/Session.luau` et `src/server/PlayLoop.luau` (absorbés par `PlaySession`)
- Modify: `src/server/Main.server.luau` (retirer les require/start de `Session`/`PlayLoop` s'il y en a)

**Interfaces:**
- Consumes: `PlaySession.isExpedition` (Task 2), `MatchEndCore.allResolved`, `PlayerStateService.allStatuses`/`onChanged`, `SecuredStore.reset`.
- Produces: `SecuredStore.reset()` ; `PlaySession` gère `SCORING → IDLE` (retour hall + reset budgets/participants).

- [ ] **Step 1: `ExtractionService` sans `Session`**

Dans `src/server/ExtractionService.luau` : remplacer `local Session = require(script.Parent.Session)` par `local PlaySession = require(script.Parent.PlaySession)`, et `if Session.isPlay() then` par `if PlaySession.isExpedition() then`. Le reste (sécuriser le porté + freeze + notice) inchangé.

- [ ] **Step 2: `SecuredStore.reset()`**

Dans `src/server/SecuredStore.luau`, ajouter avant `return SecuredStore` :
```lua
-- Réinitialise le sécurisé pour une NOUVELLE partie (retour hall). Diffuse le total remis à 0.
function SecuredStore.reset()
	secured = { total = 0 }
	Net.event("Secured"):FireAllClients({ total = 0 })
end
```

- [ ] **Step 3: Fin anticipée + retour hall + reset dans `PlaySession`**

Requires : `local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)`, `local PlayerStateService = require(script.Parent.PlayerStateService)`, `local SecuredStore = require(script.Parent.SecuredStore)`.
> ⚠ Dépendance croisée `PlaySession ↔ PlayerStateService` : `PlaySession` require `PlayerStateService` au chargement, mais `PlayerStateService` require `PlaySession` (Task 4). Pour éviter le cycle, dans `PlaySession` faire le require de `PlayerStateService` **paresseux** à l'intérieur de `start()`/des fonctions, pas au top-level.

Fin anticipée (tous résolus → SCORING), dans `PlaySession.start()` :
```lua
	PlayerStateService.onChanged(function()
		if not PlaySession.isExpedition() then
			return
		end
		if MatchEndCore.allResolved(PlayerStateService.allStatuses()) then
			MatchController.setPhase(GamePhase.SCORING)
		end
	end)
```
Retour hall + reset à l'entrée en SCORING, dans le `MatchController.onPhase` de `start()` :
```lua
		if phase == GamePhase.SCORING then
			task.delay(RETURN_DELAY, function()
				for player in participants do
					participants[player] = nil
					lives[player] = nil
					PlaySession.spawnFor(player) -- non-participant désormais -> hall
				end
				SecuredStore.reset()
				state = "IDLE"
				MatchController.setPhase(GamePhase.LOBBY)
			end)
		end
```
avec la constante `local RETURN_DELAY = 12 -- s ; laisse voir l'écran de fin avant le retour hall`.
> Note : `spawnFor` étant appelé après avoir vidé `participants`, il vise le hall (Task 4 `spawnLocation`).

- [ ] **Step 4: Supprimer `Session`/`PlayLoop`**

```bash
git rm src/server/Session.luau src/server/PlayLoop.luau
```
Dans `src/server/Main.server.luau`, retirer tout require/`.start()` de `Session`/`PlayLoop` s'il en reste (grep : `grep -n "Session\|PlayLoop" src/server/Main.server.luau`). Rebuild propre (darklua n'efface pas sa sortie) : `lune run tools/build` régénère `.build/processed`.

- [ ] **Step 5: Vérifier en Studio + CI + commit**

Studio : partie complète — extraction (`ExtractPad` maintenu) sécurise + fige + spectateur ; quand tous extraits/morts → SCORING (écran de fin) ; après ~12 s → retour hall, sécurisé remis à 0, hub jouable de nouveau.
```bash
export PATH="$HOME/.rokit/bin:$PATH" && stylua src/ && lune run tools/ci
git add -A
git commit -m "feat(play): extraction PLAY + fin de partie + retour hall/reset ; retrait Session/PlayLoop"
```

---

### Task 6: Brancher le portail Jouer + autorisation d'entrée + doc

**Files:**
- Modify: `src/server/PortalService.luau` (autoriser/refuser l'entrée Jouer via `PlaySession` + notifier l'entrée)
- Modify: `README.md` (catalogue de couture : attribut `Lives`)

**Interfaces:**
- Consumes: `PlaySession.canEnter`, `PlaySession.onEnterJouer` (Task 2).

- [ ] **Step 1: Autorisation d'entrée + notification dans `PortalService`**

Dans `src/server/PortalService.luau`, `require` `PlaySession`, et dans `teleport()` (ou dans le handler `PromptTriggered`), avant de téléporter vers `Jouer` :
```lua
	if mapName == "Jouer" then
		if not PlaySession.canEnter() then
			-- Retardataire : expédition en cours -> pas d'entrée, message, on reste au hall (C-05).
			Net.event("Notice"):FireClient(player, { text = "Expédition en cours — réessaie après." })
			return
		end
	end
```
et **après** le téléport réussi vers `Jouer` :
```lua
	if mapName == "Jouer" then
		PlaySession.onEnterJouer(player)
	end
```
> `PortalService` require déjà `Workspace` ; ajouter `local Net = require(ReplicatedStorage.Shared.Net)` et `local PlaySession = require(script.Parent.PlaySession)` (et `ReplicatedStorage` si absent).

- [ ] **Step 2: Documenter l'attribut `Lives` (README, contrat de noms)**

Dans `README.md` § « Éditer une carte », ajouter à la table de couture une ligne :
```
| Attribut `Lives` (Model de la map) | budget de vies par joueur (R-GD-86) ; optionnel, défaut 3 en code (LivesConfig) |
```

- [ ] **Step 3: Vérifier en Studio (critère de sortie) + CI + commit**

Studio (critère de sortie de la tranche) : depuis le hall, passer **Portal_Jouer** → PREPARATION (chrono, HUD) → StartPad ou chrono 0 → EXPEDITION (Danger monte, portage/dépôt marchent, **vies** : respawn au camp puis spectateur à 0) → extraction volontaire **ou** effondrement Danger 5 → **écran de score** → **retour hall** + reset. Un 2e joueur qui entre pendant PREPARATION rejoint ; s'il entre pendant l'expédition, il est renvoyé au hall avec le message.
```bash
export PATH="$HOME/.rokit/bin:$PATH" && stylua src/ && lune run tools/ci
git add src/server/PortalService.luau README.md
git commit -m "feat(play): portail Jouer branché sur PlaySession + doc attribut Lives (critère de sortie tranche)"
```

---

## Notes d'implémentation transverses

- **Cycle de require** `PlaySession ↔ PlayerStateService` : require paresseux dans `PlaySession` (Task 5, Step 3). Ne pas mettre le require de `PlayerStateService` au top-level de `PlaySession`.
- **Ordre de démarrage** dans `Main.server` : `PlaySession.start()` doit tourner avant que `PortalService` ne l'appelle ; `PlayerStateService.start()` reste avant (il s'abonne à `MatchController.onPhase`). Vérifier l'ordre après Task 5.
- **`darklua` n'efface pas sa sortie** : après `git rm` (Task 5) ou tout rename, `lune run tools/build` pour régénérer `.build/processed` propre.
- **Ne pas reconstruire de visuel éditable en code** (`R-RBX-15`) : les labels HUD (chrono, vies) sont pilotés PAR NOM sur l'asset `assets/ui/Hud.rbxmx` ; si un label manque, l'ajouter à l'asset, pas le créer en code (sauf dynamique type EndScreen).
