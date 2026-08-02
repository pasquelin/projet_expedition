# Mode « Jouer » — Tranche 1 (squelette de boucle) — Plan d'implémentation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rendre le bouton « Jouer » actif et livrer une vraie partie bout-en-bout (sélection de mode → carte réelle → boucle `PREPARATION→EXPEDITION→COLLAPSE→SCORING` → no-respawn → extraction vraie → spectateur minimal), en réutilisant les services existants.

**Architecture:** Le serveur boote en `LOBBY` sans carte ; une sélection de mode (`SelectMode`) verrouille le mode du serveur (`Session`), charge la carte du mode (`Entrainement.rbxmx` ou `Jouer.rbxmx`) et démarre le régime correspondant (respawn en TRAINING, no-respawn + boucle de phases en PLAY). Une seule liste de services ; les différences de mode sont gérées par un module `PlayLoop` PLAY-only et des gardes `Session.isPlay()`. La logique décidable (fin de partie) est un cœur pur testé sous Lune ; le reste est de l'orchestration runtime vérifiée par CI (build darklua) + observation Studio.

**Tech Stack:** Luau, Roblox, Rojo, darklua, Lune, frktest, selene (zones pures), stylua. Spec source : `docs/superpowers/specs/2026-08-03-mode-jouer-tranche1-design.md`. Design de référence : `docs/EXPEDITION_CORE.md` (v2.2).

## Global Constraints

- `--!strict` partout (copié verbatim du spec / CLAUDE.md).
- **⛔ ZÉRO DUPLICATION DE CODE** : une règle/valeur/algorithme a une seule source (Core/, Declarations/, helper). Chercher l'existant avant d'écrire.
- **Autorité serveur** pour tout score/butin/Danger/état (`R-GD-08/19`, `R-RBX-11`). Le client émet des requêtes ; le serveur seul décide et diffuse.
- **Le visuel éditable vit en assets `.rbxmx`** (`R-RBX-15`) ; le code ne reconstruit jamais un visuel. Les métadonnées (tags/attributs/prompts) sont posées **en code au chargement, par nom** (`MapLoader`/`MapProps`).
- **Zones pures** (`Declarations/`, `Core/`, `Validator/`, `atelier/`, `tests/`) : interdits `game`, `workspace`, `Instance`, `task`, `pairs`, `math.random` ; requires par **alias** `@Shared/...`. Runtime (`server/`, `client/`, `Models/`) : requires par **instance**.
- Tests : **frktest** sous Lune (jamais jest-lua). Cœurs purs testés ; runtime jugé humain en Studio.
- `lune run tools/ci` **vert** (selene par zone `deny` → stylua --check → tests → build darklua) **avant chaque commit**. Toujours `stylua src/ tests/ tools/` avant la CI.
- **Un commit par tâche.** Citer les identifiants du CORE (`R-GD`/`R-EN`/`R-RBX`/`B-0x`) dans le code.
- Enums fermés (`R-EN-52`) : statuts joueur = `ALIVE|DOWNED|DEAD|SPECTATING|EXTRACTED` ; phases = `LOBBY|LOADING|PREPARATION|EXPEDITION|COLLAPSE|SCORING`.
- **Piège build** : `darklua` n'efface pas sa sortie → rebuild après tout rename/delete (le build nettoie `build/processed`). Studio ne recharge pas un `.rbxl` ouvert (fermer/rouvrir).
- Commandes : `export PATH="$HOME/.rokit/bin:$PATH"` si outils introuvables ; `lune run tools/ci` ; `lune run tools/run-tests` ; `rojo build atelier.project.json --output atelier.rbxl`.

---

## Note sur le régime de test

Deux régimes (CLAUDE.md) :
- **Cœur pur** (Task 2) → TDD classique frktest sous Lune (test rouge → vert).
- **Orchestration runtime** (Tasks 1, 3-8) → non testable sous Lune (API Roblox). Le cycle de vérification est : **`lune run tools/ci` vert** (le build darklua doit compiler le code généré) **+ une observation Studio explicite** décrite dans la tâche. C'est le contrat établi du projet (« le runtime est jugé humain en Studio »).

---

## Task 1 : `GameMode` (enum) + remotes `SelectMode` / `Mode`

**Files:**
- Create: `src/shared/Declarations/GameMode.luau`
- Modify: `src/shared/Net.luau:12-29` (liste `EVENT_NAMES`)

**Interfaces:**
- Produces : `GameMode.TRAINING = "TRAINING"`, `GameMode.PLAY = "PLAY"` (module data pur). Remotes `"SelectMode"` (client→serveur, payload `{mode: string}`) et `"Mode"` (serveur→client, payload `{mode: string}`).

- [ ] **Step 1 : Créer l'enum de mode**

`src/shared/Declarations/GameMode.luau` :

```lua
--!strict
-- PROJET EXPEDITION — Modes de session (enum FERMÉ, esprit R-EN-52 ; décision B-01). TRAINING = bac à
-- sable (respawn actif, banc de test) ; PLAY = vrai jeu (no-respawn R-GD-16). Source UNIQUE des valeurs
-- de mode (⛔ zéro duplication). Zone PURE (data uniquement).
return {
	TRAINING = "TRAINING",
	PLAY = "PLAY",
}
```

- [ ] **Step 2 : Déclarer les deux remotes**

Dans `src/shared/Net.luau`, ajouter dans `EVENT_NAMES` : `"Mode"` près des diffusions serveur→client (après `"MatchPhase"`), et `"SelectMode"` près des requêtes client→serveur (après `"ReqSprint"`). Résultat :

```lua
	-- Serveur -> client (diffusions HUD/état)
	"MatchPhase", -- {phase}
	"Mode", -- {mode} : mode de session verrouillé (B-01), diffusé au verrouillage et à la connexion
	"PlayerState", -- {userId, status}
```

```lua
	"ReqCarryDrop",
	"ReqSprint", -- {active}
	"SelectMode", -- {mode} : requête client de choix de mode ; le serveur verrouille (R-GD-19)
```

- [ ] **Step 3 : Formater puis passer la CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte` (selene + stylua + 96 tests + build darklua compile le nouveau module et les remotes).

- [ ] **Step 4 : Commit**

```bash
git add src/shared/Declarations/GameMode.luau src/shared/Net.luau
git commit -m "feat(mode): enum GameMode + remotes SelectMode/Mode (B-01, R-GD-19)"
```

---

## Task 2 : Cœur pur `MatchEndCore` (fin de partie) + tests

**Files:**
- Create: `src/shared/Core/MatchEndCore.luau`
- Create: `tests/cores/matchend.spec.luau`

**Interfaces:**
- Produces : `MatchEndCore.allResolved(statuses: { string }): boolean` — `true` ssi la liste est **non vide** et ne contient plus aucun statut `"ALIVE"` ni `"DOWNED"` (donc tous `EXTRACTED`/`DEAD`/`SPECTATING`). Consommé par `PlayLoop` (Task 7).

- [ ] **Step 1 : Écrire le test qui échoue**

`tests/cores/matchend.spec.luau` :

```lua
--!strict
-- Tests du cœur de fin de partie (§3.2, R-GD-16/45). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local MatchEndCore = require("@Shared/Core/MatchEndCore")

return function()
	test.suite("MatchEndCore (§3.2)", function()
		test.case("liste vide -> partie non terminée", function()
			check.is_false(MatchEndCore.allResolved({}))
		end)
		test.case("un ALIVE restant -> non terminée", function()
			check.is_false(MatchEndCore.allResolved({ "EXTRACTED", "ALIVE" }))
		end)
		test.case("un DOWNED restant -> non terminée", function()
			check.is_false(MatchEndCore.allResolved({ "DOWNED", "DEAD" }))
		end)
		test.case("tous résolus (EXTRACTED/DEAD/SPECTATING) -> terminée", function()
			check.is_true(MatchEndCore.allResolved({ "EXTRACTED", "DEAD", "SPECTATING" }))
		end)
		test.case("solo extrait -> terminée", function()
			check.is_true(MatchEndCore.allResolved({ "EXTRACTED" }))
		end)
	end)
end
```

- [ ] **Step 2 : Lancer les tests pour vérifier l'échec**

Run : `lune run tools/run-tests`
Expected : ÉCHEC — `MatchEndCore` introuvable (module non créé).

- [ ] **Step 3 : Implémenter le cœur minimal**

`src/shared/Core/MatchEndCore.luau` :

```lua
--!strict
-- PROJET EXPEDITION — Fin de partie (pur, §3.2). La partie se termine quand TOUS les joueurs sont
-- « résolus » : plus aucun joueur ALIVE ni DOWNED (donc EXTRACTED/DEAD/SPECTATING). Combine extraction
-- volontaire (R-GD-45) et non-respawn (R-GD-16). Zéro API Roblox. Déterministe : ipairs sur liste ordonnée.
local MatchEndCore = {}

-- true ssi `statuses` est NON VIDE et ne contient plus aucun joueur actif (ALIVE/DOWNED).
function MatchEndCore.allResolved(statuses: { string }): boolean
	if #statuses == 0 then
		return false
	end
	for _, status in ipairs(statuses) do
		if status == "ALIVE" or status == "DOWNED" then
			return false
		end
	end
	return true
end

return MatchEndCore
```

- [ ] **Step 4 : Lancer les tests pour vérifier le succès**

Run : `lune run tools/run-tests`
Expected : SUCCÈS — les 5 cas passent, aucun test existant cassé.

- [ ] **Step 5 : Formater + CI + commit**

```bash
stylua src/ tests/ tools/ && lune run tools/ci
git add src/shared/Core/MatchEndCore.luau tests/cores/matchend.spec.luau
git commit -m "feat(core): MatchEndCore.allResolved — fin de partie pure (§3.2, R-GD-16/45)"
```
Expected CI : `✓ CI verte`.

---

## Task 3 : Carte `Jouer.rbxmx` (greybox écrit à la main) + montage atelier

**Files:**
- Create: `assets/maps/Jouer.rbxmx`
- Modify: `atelier.project.json:8-13` (monter la carte Jouer dans la place d'atelier)

**Interfaces:**
- Produces : un asset monté sous `ReplicatedStorage.Assets.Maps.Jouer` (nom = basename du fichier) contenant un greybox `Anchored` avec les instances de couture nommées : `SpawnCamp` (SpawnLocation), `StartPad`, `DepositPad`, `ExtractPad`, `Loot_coin`, `Loot_gem`, `Loot_statue`. Consommé par `MapLoader.load(_, "Jouer", "Play")` (Task 5).

- [ ] **Step 1 : Écrire le greybox `.rbxmx`**

`assets/maps/Jouer.rbxmx` (tout `Anchored`, `R-RBX-09` ; noms = contrat de couture ; camp = zone sûre `R-GD-20` ; une branche courte camp→corridor→salle avec la statue `HEAVY`) :

```xml
<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
	<Meta name="ExplicitAutoJoints">true</Meta>
	<External>null</External>
	<External>nil</External>
	<Item class="Model" referent="RBXjouerroot">
		<Properties>
			<string name="Name">Jouer</string>
		</Properties>
		<Item class="Part" referent="RBXjouercampfloor">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>0</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">CampFloor</string>
				<Vector3 name="size"><X>60</X><Y>2</Y><Z>60</Z></Vector3>
			</Properties>
		</Item>
		<Item class="SpawnLocation" referent="RBXjouerspawn">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>1.5</Y><Z>10</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<bool name="Enabled">true</bool>
				<string name="Name">SpawnCamp</string>
				<bool name="Neutral">true</bool>
				<Vector3 name="size"><X>6</X><Y>1</Y><Z>6</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouerstartpad">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>1.5</Y><Z>-22</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">StartPad</string>
				<Vector3 name="size"><X>6</X><Y>1</Y><Z>6</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouerdeposit">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>-16</X><Y>1.25</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">DepositPad</string>
				<Vector3 name="size"><X>8</X><Y>0.5</Y><Z>8</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouerextract">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>16</X><Y>1.25</Y><Z>0</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">ExtractPad</string>
				<Vector3 name="size"><X>8</X><Y>0.5</Y><Z>8</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouercorridor">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>0</Y><Z>-52</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">Corridor</string>
				<Vector3 name="size"><X>12</X><Y>2</Y><Z>48</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouerroom">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>0</Y><Z>-96</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">RoomFloor</string>
				<Vector3 name="size"><X>44</X><Y>2</Y><Z>40</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouercoin">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>-8</X><Y>2</Y><Z>-96</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">Loot_coin</string>
				<Vector3 name="size"><X>2</X><Y>2</Y><Z>2</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouergem">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>0</X><Y>2</Y><Z>-96</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">Loot_gem</string>
				<Vector3 name="size"><X>2</X><Y>2</Y><Z>2</Z></Vector3>
			</Properties>
		</Item>
		<Item class="Part" referent="RBXjouerstatue">
			<Properties>
				<bool name="Anchored">true</bool>
				<CoordinateFrame name="CFrame"><X>12</X><Y>4.5</Y><Z>-96</Z><R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22></CoordinateFrame>
				<string name="Name">Loot_statue</string>
				<Vector3 name="size"><X>4</X><Y>7</Y><Z>4</Z></Vector3>
			</Properties>
		</Item>
	</Item>
</roblox>
```

> ⚠️ En recopiant, vérifier que **chaque** `CoordinateFrame` a bien la matrice identité complète `R00..R22` (une coquille casse la rotation). Les `referent` doivent rester **uniques** dans le fichier.

- [ ] **Step 2 : Monter la carte dans la place d'atelier**

Dans `atelier.project.json`, sous `Workspace`, ajouter la carte Jouer à côté d'`Entrainement` :

```json
			"Entrainement": { "$path": "assets/maps/Entrainement.rbxmx" },
			"Jouer": { "$path": "assets/maps/Jouer.rbxmx" },
			"Palette": { "$path": "assets/models" }
```

- [ ] **Step 3 : Vérifier que Rojo parse le `.rbxmx` (XML valide)**

Run : `rojo build atelier.project.json --output /tmp/atelier-check.rbxl && echo OK`
Expected : `OK` sans erreur (si Rojo signale un XML malformé, corriger la balise fautive). Puis `lune run tools/ci` (la carte n'est pas dans l'arbre de build jouable mais la CI doit rester verte).

- [ ] **Step 4 : Commit**

```bash
git add assets/maps/Jouer.rbxmx atelier.project.json
git commit -m "feat(map): carte Jouer greybox minimale (asset éditable, R-RBX-15/R-AT-03, R-GD-20)"
```

---

## Task 4 : `MapLoader` paramétré + couture `StartPad` + README

**Files:**
- Modify: `src/shared/Models/MapLoader.luau:14-44`
- Modify: `src/shared/Models/MapProps.luau` (ajout `applyStartPad`)
- Modify: `src/server/Main.server.luau:36` (mettre à jour l'appel, comportement TRAINING inchangé)
- Modify: `README.md` (catalogue de couture : `StartPad`, `SpawnCamp`)

**Interfaces:**
- Consumes : `MapProps` (Task existante), `Prompt.attach` (existant).
- Produces : `MapLoader.load(parent: Instance, mapName: string, worldName: string): Model` ; `MapProps.applyStartPad(part: BasePart)` (pose un `ProximityPrompt` nommé `StartPrompt`).

- [ ] **Step 1 : Ajouter la couture du pad de départ**

Dans `src/shared/Models/MapProps.luau`, après `applyExtractPad` (l.57), ajouter :

```lua
-- Pad de lancement d'expédition (B-03) : prompt maintenu, lu par PlayLoop (PREPARATION -> EXPEDITION).
function MapProps.applyStartPad(part: BasePart)
	Prompt.attach(part, {
		name = "StartPrompt",
		actionText = "Lancer l'expédition (maintenir)",
		objectText = "Départ",
	})
end
```

- [ ] **Step 2 : Router `StartPad` et paramétrer le chargement**

Dans `src/shared/Models/MapLoader.luau`, ajouter le cas dans `applySeam` (après le cas `ElevatorCar`, l.29-31) :

```lua
		elseif name == "StartPad" then
			MapProps.applyStartPad(inst)
```

Puis remplacer `MapLoader.load` (l.36-44) par une version paramétrée :

```lua
-- Clone l'asset `mapName` (assets/maps/<mapName>.rbxmx) dans `parent`, le renomme `worldName`, applique
-- la couture par nom, renvoie le Model. Une seule source de chargement pour toute carte (⛔ zéro duplication).
function MapLoader.load(parent: Instance, mapName: string, worldName: string): Model
	local maps = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Maps")
	local template = maps:WaitForChild(mapName)
	local map = template:Clone() :: Model
	map.Name = worldName
	applySeam(map)
	map.Parent = parent
	return map
end
```

- [ ] **Step 3 : Mettre à jour l'unique appelant (TRAINING inchangé)**

Dans `src/server/Main.server.luau`, remplacer l'appel l.36 `MapLoader.load(Workspace)` par :

```lua
MapLoader.load(Workspace, "Entrainement", "Training")
```

- [ ] **Step 4 : Étendre le catalogue de couture du README**

Dans `README.md`, section « Éditer une carte » (table des noms de couture), ajouter deux lignes cohérentes avec le style existant :

```
| `StartPad`   | Part      | Pad « Lancer l'expédition » (mode Jouer) : prompt maintenu `StartPrompt` posé au chargement. |
| `SpawnCamp`  | SpawnLocation | Point d'apparition au camp (mode Jouer, no-respawn R-GD-16).                             |
```

> Si la table du README a des colonnes différentes, respecter son format exact (le nom est le contrat asset↔code — ne pas laisser dériver, CLAUDE.md).

- [ ] **Step 5 : Formater + CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte`.

- [ ] **Step 6 : Vérification Studio (TRAINING toujours identique)**

Build : `lune run tools/build` puis ouvrir (fermer/rouvrir) `build/ProjetExpedition.rbxl` → Play → cliquer « Entraînement ».
Expected : le bac à sable se charge et se joue **exactement comme avant** (aucune régression du renommage de signature).

- [ ] **Step 7 : Commit**

```bash
git add src/shared/Models/MapLoader.luau src/shared/Models/MapProps.luau src/server/Main.server.luau README.md
git commit -m "feat(map): MapLoader paramétré + couture StartPad + catalogue README (R-RBX-15, B-03)"
```

---

## Task 5 : `Session` + orchestration de sélection de mode (`Main.server`, `MatchController`)

**Files:**
- Create: `src/server/Session.luau`
- Modify: `src/server/MatchController.luau:57-70` (`start()` ne force plus `PREPARATION`)
- Modify: `src/server/Main.server.luau` (boot `LOBBY` → `SelectMode` → `beginSession`)

**Interfaces:**
- Consumes : `GameMode` (Task 1), `MapLoader.load` (Task 4), remotes `SelectMode`/`Mode` (Task 1), tous les `*.start()` existants.
- Produces : `Session.tryLock(mode: string): boolean`, `Session.getMode(): string?`, `Session.isPlay(): boolean`. `beginSession(mode)` (local à Main) : charge la carte, démarre les services, gère le spawn selon le régime, diffuse `Mode`, pilote `LOADING → PREPARATION`.

- [ ] **Step 1 : Créer le module de session (source unique du mode verrouillé)**

`src/server/Session.luau` :

```lua
--!strict
-- PROJET EXPEDITION — Session : SOURCE UNIQUE du mode VERROUILLÉ du serveur (B-01, autorité serveur
-- R-GD-19). Une session = un mode : la 1ʳᵉ sélection valide verrouille, les suivantes sont refusées.
-- PLAY = no-respawn (R-GD-16) ; TRAINING = banc de test. Lu par ExtractionService (gel PLAY) et Main.
-- Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)

local Session = {}

local locked: string? = nil

-- Verrouille le mode si aucun ne l'est déjà et si `mode` est valide. true si CE verrouillage a réussi.
function Session.tryLock(mode: string): boolean
	if locked ~= nil then
		return false
	end
	if mode ~= GameMode.TRAINING and mode ~= GameMode.PLAY then
		return false
	end
	locked = mode
	return true
end

function Session.getMode(): string?
	return locked
end

function Session.isPlay(): boolean
	return locked == GameMode.PLAY
end

return Session
```

- [ ] **Step 2 : `MatchController.start()` reste en LOBBY**

Dans `src/server/MatchController.luau`, modifier `start()` (l.58-70) pour **ne plus** sauter en `PREPARATION` (c'est `beginSession` qui pilotera les phases après le choix de mode) ; conserver la rediffusion de phase aux nouveaux venus :

```lua
-- Prépare la diffusion de phase ; reste en LOBBY. beginSession (Main) pilote LOADING -> PREPARATION
-- après le choix de mode (B-01). Aucun respawn de partie (R-GD-19).
function MatchController.start()
	if started then
		return
	end
	started = true

	-- Renvoie la phase courante à tout joueur qui rejoint (sinon il rate la diffusion faite au boot).
	Players.PlayerAdded:Connect(function(player)
		Net.event("MatchPhase"):FireClient(player, { phase = currentPhase })
	end)
end
```

- [ ] **Step 3 : Réécrire `Main.server` (boot LOBBY + orchestration de mode)**

Remplacer intégralement `src/server/Main.server.luau` par :

```lua
--!strict
-- PROJET EXPEDITION — Main serveur : point d'entrée UNIQUE (ordre garanti, autorité serveur R-GD-19).
-- Boote en LOBBY sans carte ; la 1ʳᵉ sélection de mode (SelectMode) verrouille le serveur (Session, B-01),
-- charge la carte du mode, démarre les services et gère le spawn : TRAINING = banc de test (respawn
-- actif) ; PLAY = vrai jeu (no-respawn R-GD-16). Une seule liste de services (⛔ zéro duplication) ; les
-- différences de mode sont gérées par PlayLoop (PLAY-only, Task 7) et des gardes Session.isPlay().
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MapLoader = require(ReplicatedStorage.Shared.Models.MapLoader)
local Session = require(script.Parent.Session)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local CollapseSequencer = require(script.Parent.CollapseSequencer)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local ReviveService = require(script.Parent.ReviveService)
local ExtractionService = require(script.Parent.ExtractionService)
local ScoreService = require(script.Parent.ScoreService)
local SprintService = require(script.Parent.SprintService)
local ElevatorController = require(script.Parent.ElevatorController)
local StatsService = require(script.Parent.StatsService)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- Aucun personnage tant qu'un mode n'est pas choisi (spawn au camp de la carte chargée).
Players.CharacterAutoLoads = false

-- 2. MatchController prêt (reste en LOBBY jusqu'au choix de mode).
MatchController.start()

-- Démarre TOUS les services (identique aux deux modes ; le comportement mode-spécifique est interne,
-- gardé par Session.isPlay()). Appelé une seule fois, après le chargement de la carte.
local function startServices()
	CarryService.start() -- portage universel (R-GD-82)
	DepositService.start() -- dépôt par zone (R-GD-85) ; lit les tags -> APRÈS le chargement de la carte
	DangerDirector.start() -- Danger (auto en EXPEDITION)
	CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
	PlayerStateService.start() -- états (R-GD-16)
	DamageService.start() -- dégâts de chute (R-GD-16/57)
	ReviveService.start() -- kits + réanimation (R-GD-17/48/74)
	ExtractionService.start() -- extraction volontaire (R-GD-45)
	ScoreService.start() -- score serveur (R-GD-07/08)
	SprintService.start() -- sprint
	StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes
	ElevatorController.start() -- ascenseur (T-03)
end

-- Charge un personnage pour un joueur s'il n'en a pas (spawn au SpawnLocation de la carte).
local function spawnPlayer(player: Player)
	if not player.Character then
		player:LoadCharacter()
	end
end

-- Verrouillage effectué : charge la carte du mode, démarre les services, gère le régime de spawn, puis
-- pilote LOADING -> PREPARATION. Appelé UNE seule fois (mode verrouillé).
local function beginSession(mode: string)
	MatchController.setPhase(GamePhase.LOADING)

	if mode == GameMode.PLAY then
		MapLoader.load(Workspace, "Jouer", "Play") -- vraie carte (R-AT-03)
	else
		MapLoader.load(Workspace, "Entrainement", "Training") -- banc de test
	end

	startServices() -- APRÈS le chargement (DepositService lit les tags de la carte)

	-- Régime de spawn : TRAINING = respawn auto (banc de test) ; PLAY = spawn unique, no-respawn (R-GD-16).
	Players.CharacterAutoLoads = (mode == GameMode.TRAINING)
	for _, player in ipairs(Players:GetPlayers()) do
		spawnPlayer(player)
	end
	Players.PlayerAdded:Connect(function(player)
		Net.event("Mode"):FireClient(player, { mode = mode })
		if mode == GameMode.PLAY then
			spawnPlayer(player) -- CharacterAutoLoads=false en PLAY : spawn explicite unique
		end
	end)

	Net.event("Mode"):FireAllClients({ mode = mode })
	MatchController.setPhase(GamePhase.PREPARATION)
	print("[MODE] Session " .. mode .. " démarrée — phase " .. MatchController.getPhase() .. ".")
end

-- 3. Attendre le choix de mode (B-01). La 1ʳᵉ sélection valide verrouille et démarre la session.
Net.event("SelectMode").OnServerEvent:Connect(function(player: Player, payload: any)
	local mode = typeof(payload) == "table" and payload.mode
	if type(mode) ~= "string" then
		return
	end
	if Session.tryLock(mode) then
		beginSession(Session.getMode() :: string)
	else
		-- Déjà verrouillé (ou invalide) : informer ce client du mode effectif.
		local effective = Session.getMode()
		if effective then
			Net.event("Mode"):FireClient(player, { mode = effective })
		end
	end
end)

print("[MAIN] En LOBBY — en attente d'un choix de mode (Entraînement / Jouer).")
```

- [ ] **Step 4 : Formater + CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte` (le build darklua compile Main + Session).

- [ ] **Step 5 : Vérification Studio (le serveur attend le choix de mode)**

Build : `lune run tools/build` → fermer/rouvrir le `.rbxl` → Play.
Expected : sortie serveur `[MAIN] En LOBBY…` ; **aucun personnage** tant qu'on n'a pas cliqué un bouton du menu (le menu s'affiche). *(À ce stade, le bouton « Jouer » n'envoie pas encore SelectMode — c'est la Task 6. La vérification complète du bouton se fait en Task 6.)*

- [ ] **Step 6 : Commit**

```bash
git add src/server/Session.luau src/server/MatchController.luau src/server/Main.server.luau
git commit -m "feat(mode): boot LOBBY + verrouillage de session + chargement de carte par mode (B-01, R-GD-16/19)"
```

---

## Task 6 : Activer « Jouer » + envoyer `SelectMode` (`StartMenu`, client)

**Files:**
- Modify: `src/client/StartMenu.luau`

**Interfaces:**
- Consumes : remote `SelectMode` (Task 1), `Net.event`.
- Produces : le clic sur `TrainButton`/`PlayButton` émet `SelectMode({ mode = ... })` puis ferme le menu et révèle le HUD (callback `onPlay` existant).

- [ ] **Step 1 : Câbler les deux boutons sur `SelectMode`**

Dans `src/client/StartMenu.luau` :

1. Ajouter le require Net et GameMode en tête (après `UiTemplate`) :

```lua
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)
```

2. Rendre le bouton « Jouer » actif (remplacer l.38-40) :

```lua
	playBtn.Active = true
	playBtn.AutoButtonColor = true
	playBtn.Selectable = true
	trainBtn.Selectable = true
```

3. Remplacer le câblage du bouton (l.91 `trainBtn.Activated:Connect(closeMenu)`) par un envoi de mode pour chacun, `closeMenu` conservé :

```lua
	local function choose(mode: string)
		Net.event("SelectMode"):FireServer({ mode = mode })
		closeMenu()
	end
	trainBtn.Activated:Connect(function()
		choose(GameMode.TRAINING)
	end)
	playBtn.Activated:Connect(function()
		choose(GameMode.PLAY)
	end)
```

4. Étendre la confirmation manette (`CONFIRM_ACTION`, l.78-83) pour valider le bouton **actuellement sélectionné** plutôt que toujours l'entraînement. Remplacer le corps `closeMenu()` de l'action liée par :

```lua
			if state == Enum.UserInputState.Begin then
				local selected = GuiService.SelectedObject
				if selected == playBtn then
					choose(GameMode.PLAY)
				else
					choose(GameMode.TRAINING)
				end
			end
```

> `choose` doit être défini **avant** `openMenu`/`closeMenu` l'utilisent via l'action. Le placer juste après la définition de `closeMenu`. Vérifier l'ordre des `local function` (Luau : pas de hoisting) — au besoin, déclarer `local choose` en amont.

- [ ] **Step 2 : Formater + CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte`.

- [ ] **Step 3 : Vérification Studio (les deux boutons lancent leur mode)**

Build : `lune run tools/build` → fermer/rouvrir → Play.
Expected : cliquer « Entraînement » → le bac à sable se charge, respawn actif (identique à avant). Rejoindre à nouveau (Stop/Play) et cliquer « Jouer » → la carte `Jouer` (camp + corridor + salle + statue) se charge, spawn au camp. La sortie serveur affiche `[MODE] Session PLAY démarrée — phase PREPARATION.`

- [ ] **Step 4 : Commit**

```bash
git add src/client/StartMenu.luau
git commit -m "feat(mode): bouton « Jouer » actif + envoi SelectMode (clavier + manette) (B-01)"
```

---

## Task 7 : Boucle PLAY — départ d'expédition + fin de partie (`PlayLoop`, `PlayerStateService`)

**Files:**
- Create: `src/server/PlayLoop.luau`
- Modify: `src/server/PlayerStateService.luau` (exposer `allStatuses` + `onChanged`)
- Modify: `src/server/Main.server.luau` (démarrer `PlayLoop` en PLAY)

**Interfaces:**
- Consumes : `MatchController` (phase), `PlayerStateService.allStatuses()`/`onChanged()`, `MatchEndCore.allResolved` (Task 2), `GamePhase`, `ProximityPromptService`.
- Produces : `PlayLoop.start()` — arme `PREPARATION→EXPEDITION` (prompt `StartPrompt` maintenu **ou** timer 30 s, B-03) et la fin anticipée (`allResolved → SCORING`). `PlayerStateService.allStatuses(): { string }`, `PlayerStateService.onChanged(fn: () -> ())`.

- [ ] **Step 1 : Exposer les statuts et un signal de changement dans `PlayerStateService`**

Dans `src/server/PlayerStateService.luau` :

1. Ajouter une liste de listeners près des tables d'état (après `local deaths = 0`, l.25) :

```lua
local changedListeners: { () -> () } = {}
```

2. Dans `broadcast` (l.36-39), notifier les listeners après l'envoi :

```lua
local function broadcast(player: Player)
	Net.event("PlayerState")
		:FireAllClients({ userId = player.UserId, status = ensure(player).status })
	for _, fn in ipairs(changedListeners) do
		fn()
	end
end
```

3. Ajouter deux fonctions publiques (après `PlayerStateService.deaths`, l.45-47) :

```lua
-- Statuts de tous les joueurs présents (ordre indifférent : allResolved est ordre-indépendant).
function PlayerStateService.allStatuses(): { string }
	local out: { string } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		out[#out + 1] = ensure(player).status
	end
	return out
end

-- S'abonne aux changements d'état (appelé après chaque diffusion). Sert à PlayLoop (fin de partie).
function PlayerStateService.onChanged(fn: () -> ())
	table.insert(changedListeners, fn)
end
```

- [ ] **Step 2 : Créer `PlayLoop` (boucle PLAY-only)**

`src/server/PlayLoop.luau` :

```lua
--!strict
-- PROJET EXPEDITION — PlayLoop : orchestration de boucle PROPRE AU MODE JOUER (B-01, PLAY-only). Deux
-- rôles : (1) départ d'expédition — PREPARATION -> EXPEDITION par le pad `StartPrompt` maintenu (B-03,
-- R-CO-60) OU un timer de secours de 30 s (R-GD-03) ; (2) fin de partie — dès que tous les joueurs sont
-- résolus (MatchEndCore, §3.2), passage direct en SCORING sans attendre le COLLAPSE. Autorité serveur.
-- Démarré uniquement en PLAY par Main (le bac à sable TRAINING reste en PREPARATION). Runtime : require instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)
local PlayerStateService = require(script.Parent.PlayerStateService)

local PlayLoop = {}

local PREPARATION_TIMEOUT = 30 -- [À CALIBRER] : secours si personne ne lance (R-GD-03, <30 s dans le monument)

local function startExpedition()
	if MatchController.getPhase() == GamePhase.PREPARATION then
		MatchController.setPhase(GamePhase.EXPEDITION)
	end
end

function PlayLoop.start()
	-- (1) Départ par le pad maintenu (couture StartPrompt, R-GD-45 esprit).
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, _player: Player)
		if prompt.Name == "StartPrompt" then
			startExpedition()
		end
	end)

	-- (1bis) Timer de secours : démarre l'expédition même si personne n'a maintenu le pad.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.PREPARATION then
			task.delay(PREPARATION_TIMEOUT, startExpedition)
		end
	end)

	-- (2) Fin anticipée : tous résolus (EXTRACTED/DEAD/SPECTATING) -> SCORING (§3.2, R-GD-16/45).
	PlayerStateService.onChanged(function()
		local phase = MatchController.getPhase()
		if phase ~= GamePhase.EXPEDITION and phase ~= GamePhase.COLLAPSE then
			return
		end
		if #Players:GetPlayers() > 0 and MatchEndCore.allResolved(PlayerStateService.allStatuses()) then
			MatchController.setPhase(GamePhase.SCORING)
		end
	end)
end

return PlayLoop
```

- [ ] **Step 3 : Démarrer `PlayLoop` en PLAY (Main)**

Dans `src/server/Main.server.luau` : ajouter le require en tête (après `StatsService`) :

```lua
local PlayLoop = require(script.Parent.PlayLoop)
```

Puis, dans `beginSession`, après `startServices()`, armer la boucle PLAY-only :

```lua
	startServices() -- APRÈS le chargement (DepositService lit les tags de la carte)

	if mode == GameMode.PLAY then
		PlayLoop.start() -- départ d'expédition (pad/timer) + fin de partie (PLAY-only, B-01)
	end
```

- [ ] **Step 4 : Formater + CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte`.

- [ ] **Step 5 : Vérification Studio (la boucle de phases tourne en PLAY)**

Build : `lune run tools/build` → fermer/rouvrir → Play → « Jouer ».
Expected :
- Au camp, maintenir le pad `StartPad` (prompt « Lancer l'expédition ») → phase passe à `EXPEDITION` (HUD « Phase : EXPEDITION »), le Danger commence à monter.
- Sinon, ne rien faire ~30 s → l'expédition démarre seule.
- Danger atteint 5 → `COLLAPSE` (alerte) → après ~75 s → `SCORING` (écran de fin).
- En solo : s'extraire (Task 8) ou mourir met fin à la partie immédiatement (`SCORING`). *(l'extraction figeante arrive en Task 8 ; ici tester au moins le passage EXPEDITION via le pad.)*

- [ ] **Step 6 : Commit**

```bash
git add src/server/PlayLoop.luau src/server/PlayerStateService.luau src/server/Main.server.luau
git commit -m "feat(play): départ d'expédition (pad+timer) + fin de partie (MatchEndCore) PLAY-only (B-03, §3.2)"
```

---

## Task 8 : Extraction vraie + spectateur minimal (`ExtractionService`, `SpectatorController`)

**Files:**
- Modify: `src/server/ExtractionService.luau`
- Create: `src/client/SpectatorController.luau`
- Modify: `src/client/Gameplay.client.luau` (init du spectateur)

**Interfaces:**
- Consumes : `Session.isPlay()` (Task 5), `PlayerStateService.extract()` (existant), `DepositService.secure`/`CarryService.isCarrying` (existants), remotes `PlayerState`/`Mode` (Tasks existante/1).
- Produces : en PLAY, l'extraction sécurise le porté (si porté), passe `ALIVE→EXTRACTED`, fige le personnage. `SpectatorController.init()` : caméra d'observation minimale quand le joueur local est `EXTRACTED`/`SPECTATING`/`DEAD` en mode PLAY.

- [ ] **Step 1 : Extraction figeante en PLAY (serveur)**

Remplacer le corps du handler de `ExtractionService.start` (l.15-28) pour distinguer PLAY / TRAINING :

```lua
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DepositService = require(script.Parent.DepositService)
local CarryService = require(script.Parent.CarryService)
local PlayerStateService = require(script.Parent.PlayerStateService)
local Session = require(script.Parent.Session)

local ExtractionService = {}

-- Fige un personnage extrait (R-GD-45) : ancre le HumanoidRootPart (PAS de PlatformStand -> ragdoll qui
-- s'enfonce, cf. PlayerStateService). Le passage en spectateur est côté client (SpectatorController).
local function freeze(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
end

function ExtractionService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "ExtractPrompt" then
			return
		end
		if Session.isPlay() then
			-- Vrai jeu : sécuriser le porté (R-GD-06) PUIS s'extraire (volontaire, irréversible R-GD-45).
			if CarryService.isCarrying(player) then
				DepositService.secure(player)
			end
			if PlayerStateService.extract(player) then
				freeze(player)
				Net.event("Notice"):FireClient(player, { text = "Extrait ! Tu observes l'équipe." })
			end
		else
			-- Banc de test : l'extraction ne fige pas (on continue de tester) — comportement historique.
			if CarryService.isCarrying(player) then
				DepositService.secure(player)
				Net.event("Notice"):FireClient(player, { text = "Extrait ! Butin sécurisé." })
			else
				Net.event("Notice")
					:FireClient(player, { text = "Rien à extraire (tu ne portes rien)." })
			end
		end
	end)
end

return ExtractionService
```

> Conserver l'en-tête `--!strict` + le bandeau de commentaire en tête de fichier (adapter la 1ʳᵉ ligne de description pour mentionner le gel PLAY).

- [ ] **Step 2 : Contrôleur de spectateur minimal (client)**

`src/client/SpectatorController.luau` :

```lua
--!strict
-- PROJET EXPEDITION — SpectatorController : spectateur MINIMAL du mode Jouer (R-GD-58, version pauvre —
-- l'enrichissement caméra-libre/boussole est la tranche 4). Quand le joueur local est EXTRACTED /
-- SPECTATING / DEAD (mode PLAY uniquement, appris via le remote Mode), bascule la caméra en vue
-- d'ensemble fixe sur le camp. Le HUD (sécurisé/Danger) reste affiché par Hud. Lecture seule (le client
-- ne fait pas autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)

local SpectatorController = {}

local player = Players.LocalPlayer
local isPlay = false
local spectating = false

local function overviewCamp()
	if spectating then
		return
	end
	spectating = true
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- Cible : le camp de la carte Jouer (SpawnCamp), sinon l'origine.
	local map = Workspace:FindFirstChild("Play")
	local spawn = map and map:FindFirstChild("SpawnCamp", true)
	local target = (spawn and spawn:IsA("BasePart") and spawn.Position) or Vector3.new(0, 0, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(target + Vector3.new(0, 55, 55), target) -- vue plongeante sur le camp
end

function SpectatorController.init()
	Net.event("Mode").OnClientEvent:Connect(function(p: { mode: string })
		isPlay = p.mode == GameMode.PLAY
	end)
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		if p.userId ~= player.UserId or not isPlay then
			return
		end
		if p.status == "EXTRACTED" or p.status == "SPECTATING" or p.status == "DEAD" then
			overviewCamp()
		end
	end)
end

return SpectatorController
```

- [ ] **Step 3 : Initialiser le spectateur (client)**

Dans `src/client/Gameplay.client.luau`, ajouter le require et l'init (après `Inputs`) :

```lua
local SpectatorController = require(script.Parent.SpectatorController)
```

```lua
Inputs.init() -- sprint (Maj/L3) + lâcher statue (G/X)
SpectatorController.init() -- spectateur minimal (mode Jouer, R-GD-58)
```

- [ ] **Step 4 : Formater + CI**

Run : `stylua src/ tests/ tools/ && lune run tools/ci`
Expected : `✓ CI verte`.

- [ ] **Step 5 : Vérification Studio (partie complète bout-en-bout)**

Build : `lune run tools/build` → fermer/rouvrir → Play → « Jouer ».
Expected (le critère de sortie de la tranche 1) :
- Spawn au camp → maintenir `StartPad` → `EXPEDITION`.
- Aller dans la salle, **porter la statue** (`Loot_statue`, endurance qui descend), la ramener au camp, **déposer** (zone `DepositPad`, « Sécurisé ! +5000 ») **ou** **s'extraire** (`ExtractPad` maintenu).
- À l'extraction : le personnage se fige, la caméra passe en **vue d'ensemble du camp**, le HUD montre toujours sécurisé/Danger. En solo, la partie passe à `SCORING` (écran de fin, valeur sécurisée en grand).
- Tester aussi la **mort** (tomber d'une hauteur → BLESSÉ → mort) → **pas de respawn**, spectateur.
- Vérifier que « Entraînement » **respawne** toujours normalement (non régressé).

- [ ] **Step 6 : Commit**

```bash
git add src/server/ExtractionService.luau src/client/SpectatorController.luau src/client/Gameplay.client.luau
git commit -m "feat(play): extraction figeante + spectateur minimal (R-GD-45/58, R-GD-16)"
```

---

## Auto-revue (couverture du spec)

- **B-01 (un mode/session, choix au menu)** → Tasks 1 (enum/remotes), 5 (Session + verrouillage + boot LOBBY), 6 (menu). ✅
- **B-02 (carte `.rbxmx` à la main)** → Task 3. ✅
- **B-03 (départ pad + timer)** → Tasks 4 (couture StartPad), 7 (PlayLoop). ✅
- **No-respawn (R-GD-16)** → Task 5 (`CharacterAutoLoads` par mode, spawn unique en PLAY). ✅
- **Extraction vraie (R-GD-45/06)** → Task 8. ✅
- **Spectateur minimal (R-GD-58)** → Task 8. ✅
- **Fin de partie (§3.2)** → Task 2 (cœur pur) + Task 7 (câblage). ✅
- **Réutilisation sans duplication** → Task 5 (`startServices` unique) ; mode-spécifique via `Session.isPlay()`/`PlayLoop`. ✅
- **Autorité serveur (R-GD-08/19, R-RBX-11)** → `SelectMode` = requête, `Session` verrouille serveur ; score/butin/état serveur inchangés. ✅
- **Hors périmètre (topologie complète, mécanismes à géométrie, MVP-1 validateur, spectateur confortable, boussole, tableaux physiques)** → non couverts par ce plan (tranches 2-5), conforme au spec. ✅

**Cohérence des types** : `GameMode.TRAINING/PLAY` (Task 1) utilisés en Tasks 5/6/8 ; `MatchEndCore.allResolved({string})` (Task 2) appelé en Task 7 ; `MapLoader.load(parent, mapName, worldName)` (Task 4) appelé en Task 5 ; `PlayerStateService.allStatuses()/onChanged()` (Task 7) définis puis consommés par `PlayLoop` (Task 7) ; remote `Mode` diffusé (Task 5) consommé par `SpectatorController` (Task 8). Aucun nom divergent détecté.
