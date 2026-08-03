# Sas de préparation — map intermédiaire Hub → Prép → Map — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Insérer une map de préparation physique entre le Hub et les maps de jeu : passer un portail du Hub emmène sur la map `Preparation` (destination retenue par joueur), un compte à rebours de 60 s **ou** un pad GO téléporte ensuite sur la map choisie.

**Architecture:** Un coordinateur serveur `PrepFlow` retient la destination par joueur (`pending`), lance un timer par joueur (jeton anti-course), réagit au pad GO (couture `StartPrompt` existante) et téléporte via `PortalService` (réutilisé). `HubPortals` change d'UN appel (`enter` au lieu de `teleport`). Le HUD affiche destination + décompte via un nouvel event `Net.PrepCountdown`. L'asset `Preparation.rbxm` est bootstrappé une fois via Lune (petit sol style Hub + `SpawnPoint`/`StartPad`/`ExitArch`/`DestSign`), retouché ensuite à la souris. Aucune règle de score/butin/Danger dans le sas (Approche A, boucle différée).

**Tech Stack:** Roblox / Luau `--!strict` ; rojo + darklua ; Lune (`@lune/roblox` pour bootstrapper l'asset, `@lune/fs`) ; requires par instance côté runtime, alias `@Shared` côté pur.

## Global Constraints

- **Source de vérité design** = `docs/EXPEDITION_CORE.md` **v2.4** + `docs/superpowers/specs/2026-08-03-sas-preparation-design.md` ; citer les identifiants (`R-GD-19`, `R-RBX-15`, `P-01`…) en commentaire.
- **⛔ ZÉRO DUPLICATION** : une règle/valeur/algorithme a une seule source ; réutiliser `PortalService.teleport`, la couture `StartPad`→`StartPrompt` (`MapProps.applyStartPad`), `MapCatalog`. Chercher l'existant (`grep`) avant d'écrire.
- **Autorité serveur** pour destination/timer/départ (`R-GD-19`, `R-RBX-11`) ; le client n'envoie que des requêtes (pad GO = ProximityPrompt).
- **Cœurs purs** (`Core/`, `Declarations/`) : `std = expedition-pure` (deny `pairs`/`game`/`workspace`/`Instance`/`task`/`math.random`) ; données seules, pas d'API Roblox.
- **Ne pas toucher** `Galaxy`/`SpacePortal`/`EpicPortal` (ils n'ont pas d'attribut `Destination`, donc `HubPortals` ne les câble pas — rien à faire).
- **Non destructif** sur les assets du pack ; le nouvel asset `Preparation.rbxm` doit porter un **`WorldPivot` centré** (règle CLAUDE.md, jamais `(0,0,0)`).
- `lune run tools/ci` **vert** (selene `src/` roblox + zones pures `deny` + stylua `--check src/ tests/ tools/` + tests frktest + build darklua) avant chaque commit ; **un commit par tâche** ; `stylua src/ tests/ tools/` avant la CI.
- `export PATH="$HOME/.rokit/bin:$PATH"` pour lune/rojo/selene/stylua.
- **Runtime jugé humain en Studio** (`./tools/dev` + Rojo Connect + Play) : `PrepFlow`, timer, HUD, téléport n'ont pas de test unitaire (API Roblox), mais un critère de vérification explicite. La CI (build darklua) reste le garde-fou de résolution des requires/syntaxe.

## File Structure

- `src/shared/Declarations/PrepConfig.luau` — **créé** — source unique : nom de la map de prép + durée du timer (données pures).
- `assets/maps/Preparation.rbxm` — **créé** (bootstrap Lune) — la géométrie du sas (visuel éditable, `R-RBX-15`).
- `src/shared/Net.luau` — **modifié** — + event `PrepCountdown`.
- `src/client/Hud.luau` — **modifié** — abonnement `PrepCountdown` → label de phase (destination + décompte).
- `src/server/PrepFlow.luau` — **créé** — coordinateur du sas (pending, timer, GO, téléport). Autorité serveur.
- `src/server/HubPortals.luau` — **modifié** — `wireTouch` appelle `PrepFlow.enter` au lieu de `PortalService.teleport`.
- `src/server/Main.server.luau` — **modifié** — `PrepFlow.start()`.
- `README.md` — **modifié** — catalogue de couture : map `Preparation` (`SpawnPoint`/`StartPad`/`ExitArch`/`DestSign`).

---

### Task 1: `PrepConfig` — source unique (map de prép + durée du timer)

Donnée pure, sans logique décisionnelle (pas de branche → pas de test unitaire, cf. spec §9). Zone pure `Declarations` (selene `expedition-pure`).

**Files:**
- Create: `src/shared/Declarations/PrepConfig.luau`

**Interfaces:**
- Produces:
  - `PrepConfig.MAP: string` (= `"Preparation"`) — nom de la carte dans `Workspace.Maps`.
  - `PrepConfig.COUNTDOWN: number` (= `60`) — durée du compte à rebours de départ, en secondes.

- [ ] **Step 1: Écrire `PrepConfig`**

`src/shared/Declarations/PrepConfig.luau` :
```lua
--!strict
-- PROJET EXPEDITION — PrepConfig : SOURCE UNIQUE du sas de préparation (P-01/P-03). `MAP` = nom de la carte
-- intermédiaire dans Workspace.Maps ; `COUNTDOWN` = durée du départ automatique (secondes), skippable par le
-- pad GO. Zone pure : données seules, aucune API Roblox (cf. spec 2026-08-03-sas-preparation-design §5).
local PrepConfig = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	COUNTDOWN = 60, -- [À CALIBRER] (P-03) : « une minute » avant le départ auto ; le pad GO lance plus tôt
}

return PrepConfig
```

- [ ] **Step 2: Format + CI**

Run :
```bash
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/ && lune run tools/ci
```
Expected: `✓ CI verte` (selene passe la zone pure `Declarations` ; PrepConfig ne contient que des données).

- [ ] **Step 3: Commit**

```bash
git add src/shared/Declarations/PrepConfig.luau
git commit -m "feat(prep): PrepConfig — source unique map de prép + timer (P-01/P-03)"
```

---

### Task 2: Bootstrap de l'asset `Preparation.rbxm` (Lune, one-shot)

Génère la géométrie du sas via un script Lune jetable (scratchpad, non versionné), écrit `assets/maps/Preparation.rbxm` (versionné). L'asset est monté automatiquement (`"Maps": {"$path": "assets/maps"}`), coutu­ré au boot par `Main.server` (`MapLoader.activate`) : le `StartPad` reçoit son prompt `StartPrompt` sans code dédié.

**Files:**
- Create: `assets/maps/Preparation.rbxm` (binaire, via le script ci-dessous)
- Temp (scratchpad, non commité) : `bootstrap-preparation.luau`

**Interfaces:**
- Produces: dans `Workspace.Maps`, un `Model` `Preparation` contenant `SpawnPoint` (Part, arrivée), `StartPad` (Part, pad GO), `ExitArch` (Model déco), `DestSign` (Part + BillboardGui déco), sol + murs ; `WorldPivot` centré.

- [ ] **Step 1: Écrire le script de bootstrap (scratchpad)**

Écrire `<scratchpad>/bootstrap-preparation.luau` (le chemin scratchpad exact est fourni par la session). Le sas est posé **isolé dans le ciel** (Y≈800) pour ne chevaucher aucune map du pack ; l'arrivée se fait par téléport (`PortalService`), la position absolue n'a pas d'importance de gameplay :
```lua
--!strict
-- One-shot : bootstrap de assets/maps/Preparation.rbxm (spec sas §4, P-04). Style Hub minimal « correct »,
-- à retoucher à la souris ensuite. Lancer : lune run <ce fichier>
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")

local Instance = roblox.Instance
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Color3 = roblox.Color3
local Enum = roblox.Enum

local function part(name: string, size: Vector3, pos: Vector3, color: Color3): any
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Position = pos
	p.Anchored = true
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	return p
end

local model = Instance.new("Model")
model.Name = "Preparation"

-- Sol 60x60, centré en (0, 800, 0) — plateforme style Hub.
local floor = part("Floor", Vector3.new(60, 2, 60), Vector3.new(0, 800, 0), Color3.fromRGB(70, 74, 86))
floor.Parent = model

-- Murs de périmètre (h8) pour ne pas tomber (convention « murs uniformes »).
local wallColor = Color3.fromRGB(52, 55, 64)
part("WallN", Vector3.new(60, 8, 2), Vector3.new(0, 805, -30), wallColor).Parent = model
part("WallS", Vector3.new(60, 8, 2), Vector3.new(0, 805, 30), wallColor).Parent = model
part("WallE", Vector3.new(2, 8, 60), Vector3.new(30, 805, 0), wallColor).Parent = model
part("WallW", Vector3.new(2, 8, 60), Vector3.new(-30, 805, 0), wallColor).Parent = model

-- SpawnPoint : marqueur d'arrivée depuis le Hub (lu par PortalService.arrivalCFrame par nom).
local spawn = part("SpawnPoint", Vector3.new(6, 1, 6), Vector3.new(0, 801.5, -8), Color3.fromRGB(90, 150, 210))
spawn.Parent = model

-- StartPad : le pad GO (couture existante StartPad -> StartPrompt, MapProps.applyStartPad).
local go = part("StartPad", Vector3.new(8, 1, 8), Vector3.new(0, 801.5, 12), Color3.fromRGB(240, 210, 70))
go.Parent = model

-- ExitArch : arche « portail de sortie » (décoratif).
local arch = Instance.new("Model")
arch.Name = "ExitArch"
local archColor = Color3.fromRGB(120, 90, 200)
part("PillarL", Vector3.new(3, 14, 3), Vector3.new(-7, 807, -26), archColor).Parent = arch
part("PillarR", Vector3.new(3, 14, 3), Vector3.new(7, 807, -26), archColor).Parent = arch
part("Lintel", Vector3.new(20, 3, 3), Vector3.new(0, 815, -26), archColor).Parent = arch
arch.Parent = model

-- DestSign : panneau générique « PRÉPARATION » (la destination réelle s'affiche au HUD, par joueur).
local sign = part("DestSign", Vector3.new(12, 6, 1), Vector3.new(0, 809, -25.5), Color3.fromRGB(30, 30, 38))
sign.Parent = model
local billboard = Instance.new("BillboardGui")
billboard.Name = "SignLabel"
billboard.Size = roblox.UDim2.fromOffset(300, 90)
billboard.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
billboard.AlwaysOnTop = true
local label = Instance.new("TextLabel")
label.Size = roblox.UDim2.fromScale(1, 1)
label.BackgroundTransparency = 1
label.TextScaled = true
label.Font = Enum.Font.GothamBold
label.TextColor3 = Color3.fromRGB(235, 235, 245)
label.Text = "PRÉPARATION"
label.Parent = billboard
billboard.Parent = sign

-- Pivot centré sur la bounding-box (règle CLAUDE.md : jamais (0,0,0)). Centre ≈ (0, 804, 0).
model.WorldPivot = CFrame.new(0, 804, 0)

fs.writeFile("assets/maps/Preparation.rbxm", roblox.serializeModel({ model }))
print("[bootstrap] assets/maps/Preparation.rbxm écrit.")
```

- [ ] **Step 2: Générer l'asset**

Run (depuis la racine du repo, avec le chemin scratchpad réel) :
```bash
export PATH="$HOME/.rokit/bin:$PATH"
lune run <scratchpad>/bootstrap-preparation.luau
```
Expected: `[bootstrap] assets/maps/Preparation.rbxm écrit.` et `ls -l assets/maps/Preparation.rbxm` > 0 octet.

- [ ] **Step 3: Vérifier la structure (round-trip Lune, sans Studio)**

Écrire `<scratchpad>/verify-preparation.luau` :
```lua
--!strict
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local roots = roblox.deserializeModel(fs.readFile("assets/maps/Preparation.rbxm"))
local model = roots[1]
assert(model.Name == "Preparation", "racine attendue Preparation")
local function has(name: string)
	assert(model:FindFirstChild(name, true) ~= nil, "manque : " .. name)
end
has("SpawnPoint")
has("StartPad")
has("ExitArch")
has("DestSign")
print("[verify] OK — Preparation contient SpawnPoint/StartPad/ExitArch/DestSign.")
```
Run: `lune run <scratchpad>/verify-preparation.luau`
Expected: `[verify] OK — …`.

- [ ] **Step 4: CI (le build rojo monte le nouvel asset — garde-fou)**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
lune run tools/ci
```
Expected: `✓ CI verte` (le build darklua+rojo inclut `assets/maps/Preparation.rbxm` ; un asset malformé ferait échouer `rojo build`). *(Rien à formater : l'asset est binaire, le script vit dans le scratchpad non couvert par stylua.)*

- [ ] **Step 5: Commit (l'asset seulement)**

```bash
git add assets/maps/Preparation.rbxm
git commit -m "feat(prep): asset Preparation.rbxm bootstrappé (sas style Hub, à retoucher) (P-04)"
```

---

### Task 3: `Net.PrepCountdown` + affichage HUD (destination + décompte)

Le serveur diffusera `PrepCountdown {dest, seconds}` par joueur ; le HUD l'affiche dans le label de phase existant. On suit le **pattern d'abonnement dans `Hud.init()`** (comme tous les autres remotes) plutôt qu'un setter public — cohérence avec le fichier (la spec §5 parlait d'un helper `setCountdown` ; le comportement est identique, on reste dans le style local du module).

**Files:**
- Modify: `src/shared/Net.luau:12-31` (ajouter `PrepCountdown` à `EVENT_NAMES`)
- Modify: `src/client/Hud.luau` (require `MapCatalog` + abonnement `PrepCountdown` dans `init`)

**Interfaces:**
- Consumes: `Net.event("PrepCountdown")` (nouveau), `MapCatalog` (traduction `internal → theme`).
- Produces: le HUD affiche `"Destination : <theme> — <n> s"` sur `PhaseLine` quand `seconds > 0`, et rétablit `"Phase : PREPARATION"` (texte neutre) quand `seconds = 0`.

- [ ] **Step 1: Déclarer l'event dans `Net`**

Dans `src/shared/Net.luau`, `EVENT_NAMES`, juste après la ligne `"MatchPhase", -- {phase}` (ligne 14), ajouter :
```lua
	"PrepCountdown", -- {dest, seconds} : sas de prép (P-03) — destination + décompte du joueur local ; 0 = départ
```

- [ ] **Step 2: Abonner le HUD au décompte**

Dans `src/client/Hud.luau`, ajouter le require de `MapCatalog` près des autres (après la ligne `local HealthConfig = require(...)`, ligne 12) :
```lua
local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
```
Puis, dans `Hud.init()`, juste après le bloc `Net.event("MatchPhase")...` (lignes 90-92), ajouter :
```lua
	-- Sas de préparation (P-03) : destination (thème lisible via MapCatalog) + compte à rebours de départ.
	local function themeOf(internal: string): string
		for _, e in ipairs(MapCatalog) do
			if e.internal == internal then
				return e.theme
			end
		end
		return internal
	end
	Net.event("PrepCountdown").OnClientEvent:Connect(function(p: { dest: string, seconds: number })
		if p.seconds > 0 then
			phaseLine.Text = "Destination : " .. themeOf(p.dest) .. " — " .. p.seconds .. " s"
		else
			phaseLine.Text = "Phase : PREPARATION"
		end
	end)
```

- [ ] **Step 3: Format + CI**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/ && lune run tools/ci
```
Expected: `✓ CI verte` (le build résout `require(...MapCatalog)` côté client ; aucune régression de test).

- [ ] **Step 4: Commit**

```bash
git add src/shared/Net.luau src/client/Hud.luau
git commit -m "feat(prep): Net.PrepCountdown + affichage HUD destination/décompte (P-03)"
```

---

### Task 4: `PrepFlow` (serveur) + branchement `HubPortals`/`Main` + doc

Le cœur du comportement : coordinateur serveur du sas, rebranchement des portails Hub, démarrage dans `Main`, doc de couture. Pas de test unitaire (runtime, API Roblox) → **vérification Studio** (critère de sortie de la tranche) ; la CI (build) valide requires + syntaxe.

**Files:**
- Create: `src/server/PrepFlow.luau`
- Modify: `src/server/HubPortals.luau` (require + appel `PrepFlow.enter` ; retrait du require `PortalService` devenu inutile)
- Modify: `src/server/Main.server.luau` (require + `PrepFlow.start()`)
- Modify: `README.md` (catalogue de couture : map `Preparation`)

**Interfaces:**
- Consumes: `PrepConfig.MAP`/`PrepConfig.COUNTDOWN` (Task 1), `PortalService.teleport` (existant), `Net.event("PrepCountdown")` (Task 3), couture `StartPrompt` (existante), `ProximityPromptService`.
- Produces:
  - `PrepFlow.enter(player: Player, dest: string)` — retient `dest`, téléporte au sas, lance le timer. (Appelé par `HubPortals`.)
  - `PrepFlow.start()` — branche le pad GO (`StartPrompt`) + le nettoyage `PlayerRemoving`. (Appelé par `Main`.)

- [ ] **Step 1: Écrire `PrepFlow`**

`src/server/PrepFlow.luau` :
```lua
--!strict
-- PROJET EXPEDITION — PrepFlow : coordinateur du SAS DE PRÉPARATION (spec 2026-08-03-sas-preparation, P-01/
-- P-03). Autorité serveur (R-GD-19). Passer un portail Hub appelle `enter(player, dest)` : on retient la
-- destination PAR JOUEUR (pending), on téléporte au sas (Workspace.Maps.Preparation, via PortalService
-- réutilisé), et on lance un compte à rebours PAR JOUEUR. À 0 — ou quand le joueur MAINTIENT le pad GO
-- (couture StartPrompt existante) — on téléporte vers la destination retenue. Un jeton par joueur invalide
-- tout timer en vol (départ anticipé, ré-entrée). Aucune règle de score/butin/Danger ici (Approche A : la
-- boucle est différée, cf. plan boucle-hub). Forward-compatible groupes (P-02). Runtime : require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Net = require(ReplicatedStorage.Shared.Net)
local PrepConfig = require(ReplicatedStorage.Shared.Declarations.PrepConfig)
local PortalService = require(script.Parent.PortalService)

local PrepFlow = {}

local pending: { [Player]: string } = {} -- destination retenue par joueur (nom de map)
local token: { [Player]: number } = {} -- jeton anti-course du timer par joueur

-- Départ effectif : téléporte vers la destination retenue (si présente) et nettoie. Idempotent.
local function launch(player: Player)
	local dest = pending[player]
	if not dest then
		return
	end
	token[player] = (token[player] or 0) + 1 -- invalide tout timer encore en vol
	pending[player] = nil
	Net.event("PrepCountdown"):FireClient(player, { dest = dest, seconds = 0 }) -- ferme l'affichage
	PortalService.teleport(player, dest)
end

-- Compte à rebours PAR JOUEUR : diffuse chaque seconde, part à 0 si le jeton est toujours valide.
local function startCountdown(player: Player, dest: string)
	token[player] = (token[player] or 0) + 1
	local myToken = token[player]
	task.spawn(function()
		for remaining = PrepConfig.COUNTDOWN, 1, -1 do
			if token[player] ~= myToken then
				return -- départ anticipé (GO) ou ré-entrée : ce timer est annulé
			end
			Net.event("PrepCountdown"):FireClient(player, { dest = dest, seconds = remaining })
			task.wait(1)
		end
		if token[player] == myToken then
			launch(player)
		end
	end)
end

-- Un joueur passe un portail Hub : retient la destination, l'emmène au sas, lance son compte à rebours.
function PrepFlow.enter(player: Player, dest: string)
	pending[player] = dest
	PortalService.teleport(player, PrepConfig.MAP)
	startCountdown(player, dest)
end

function PrepFlow.start()
	-- Pad GO : maintenir le StartPrompt (couture existante) lance plus tôt, si le joueur est en sas.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name == "StartPrompt" and pending[player] then
			launch(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		token[player] = nil
	end)
end

return PrepFlow
```

- [ ] **Step 2: Rebrancher `HubPortals` vers `PrepFlow.enter`**

Dans `src/server/HubPortals.luau` :

(a) Remplacer le require `PortalService` (ligne 16) — devenu inutile ici — par `PrepFlow` :
```lua
local PrepFlow = require(script.Parent.PrepFlow)
```
(b) Dans `wireTouch`, remplacer la ligne `PortalService.teleport(player, dest)` (ligne 67) par :
```lua
			PrepFlow.enter(player, dest) -- passe par le SAS de préparation (P-01) au lieu de téléporter direct
```
(c) Mettre à jour le commentaire d'en-tête : la ligne (l.7-8) « marcher sur son `Ground` → effet → téléport (PortalService) » devient « → effet → entrée dans le sas de préparation (PrepFlow) ». *(Aucune autre logique ne change : placement, effet, cooldown, attribut `Destination` intacts ; `Galaxy`/`SpacePortal`/`EpicPortal` restent non câblés.)*

- [ ] **Step 3: Démarrer `PrepFlow` dans `Main.server`**

Dans `src/server/Main.server.luau` :

(a) Ajouter le require près des autres services serveur (après la ligne `local HubPortals = require(script.Parent.HubPortals)`, ligne 15) :
```lua
local PrepFlow = require(script.Parent.PrepFlow)
```
(b) Dans la section 4 (navigation), remplacer le bloc :
```lua
-- 4. Portails de navigation : place un portail (prefab unique, paramétré Dest+Color) par carte de
-- MapCatalog dans le Hub ; marcher dessus → effet → téléport.
HubPortals.setup()
```
par :
```lua
-- 4. Navigation : sas de préparation (PrepFlow) + portails du Hub. Marcher sur un portail → effet → entrée
-- dans le sas (P-01) ; timer 60 s ou pad GO → téléport vers la map choisie.
PrepFlow.start()
HubPortals.setup()
```

- [ ] **Step 4: Documenter la couture (`README.md`)**

Dans `README.md`, § « Éditer une carte » (la table du catalogue de couture), ajouter les lignes (adapter au format exact du tableau existant) :
```
| Carte `Preparation` (Workspace.Maps) | sas de préparation (P-01) ; le portage/butin/Danger n'y tournent pas |
| `SpawnPoint` (Part) | arrivée dans le sas depuis le Hub (lu par PortalService) |
| `StartPad` (Part) | pad GO du sas — maintenir = partir tôt (couture StartPad→StartPrompt, déjà listée) |
| `ExitArch` (Model) / `DestSign` (Part) | décor du sas (l'arche de sortie et le panneau ; destination réelle au HUD) |
```

- [ ] **Step 5: Rebuild propre + CI**

`darklua` n'efface pas sa sortie et un fichier serveur a été ajouté → rebuild complet, puis CI :
```bash
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/
lune run tools/build   # régénère .build/processed avec PrepFlow
lune run tools/ci
```
Expected: `✓ CI verte` (le build résout `require(script.Parent.PrepFlow)` et `require(...PrepConfig)` → chemins d'instance ; aucune régression de test).

- [ ] **Step 6: Vérifier en Studio (critère de sortie) + commit**

Studio (`./tools/dev` + Rojo Disconnect/Connect + Play) :
1. Spawn au Hub, marcher sur un portail (ex. Samurai Land / `Map08`) → on arrive dans le **sas `Preparation`** (plateforme dans le ciel), le HUD affiche « Destination : Samurai Land — 60 s » qui décompte.
2. Attendre 0 → téléport auto sur `Map08` (l'affichage se ferme). **Ou** maintenir le **pad GO** (`StartPad`) → téléport immédiat sur `Map08`.
3. Les 9 portails du Hub passent tous par le sas ; `Galaxy`/`SpacePortal`/`EpicPortal` restent inertes ; le reste du hub fonctionne.

Puis :
```bash
git add src/server/PrepFlow.luau src/server/HubPortals.luau src/server/Main.server.luau README.md
git commit -m "feat(prep): PrepFlow — sas Hub→Prép→Map (timer 60s/GO), portails rebranchés (critère de sortie)"
```

---

## Notes d'implémentation transverses

- **Ordre de démarrage** (`Main.server`) : `PrepFlow.start()` avant `HubPortals.setup()` — les deux ne font qu'enregistrer des handlers ; l'ordre est sans effet fonctionnel (les touches ne se déclenchent qu'en jeu), mais garde une lecture logique (sas prêt avant les portails).
- **Pas de double-traitement du `StartPrompt`** : `PlayLoop` (qui écoutait aussi `StartPrompt`) n'est **pas démarré** dans `Main.server` (vérifié). `PrepFlow` ne réagit qu'aux joueurs ayant un `pending` (donc en sas) — inoffensif même si un autre `StartPad` existe ailleurs.
- **HUD visible** : le décompte s'affiche sur `PhaseLine` de l'asset `Hud`. Vérifier que le HUD est activé en mode hub (`Hud.setVisible(true)` appelé par `Gameplay.client`) ; sinon le décompte est diffusé mais masqué (corriger côté client, hors de ce plan si déjà visible).
- **`darklua` n'efface pas sa sortie** : après l'ajout de `PrepFlow.luau` (Task 4), `lune run tools/build` régénère `.build/processed` proprement (déjà dans les steps).
- **Pivot centré** (Task 2) : si Studio montre le gizmo du sas décalé, corriger `WorldPivot` dans le fichier via Lune (ne toucher que le pivot, jamais la géométrie).
- **`main.rbxl`/`map.rbxl`** : places Studio du propriétaire, non commitées — ne pas les inclure dans les `git add`.
```
