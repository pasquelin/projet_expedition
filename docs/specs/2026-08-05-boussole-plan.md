# Boussole — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Afficher une boussole (bandeau horizontal bas-centre) qui montre **uniquement** la direction des coéquipiers et du camp, en EXPÉDITION.

**Architecture:** Cœur pur testé `CompassCore` (trigo de projection sur le ruban, zéro API Roblox) + coquille client `Compass.luau` (lit caméra/joueurs/camp, positionne des Frames chaque frame). Camp diffusé par le serveur via un remote `Camp` (source unique = `MatchSession.campCFrame`). Pastille d'icône factorisée dans `UiTemplate.badge` (réutilisée par le HUD).

**Tech Stack:** Luau `--!strict`, Roblox (ScreenGui/Frame/RenderStepped), frktest sous Lune, remotes `Net`, rojo + darklua.

## Global Constraints

- `--!strict` partout ; déterminisme des zones pures (`ipairs`, pas de `math.random`/`game`/`Instance` dans les cœurs purs).
- **Zéro duplication** (règle absolue #4) : un réglage/calcul/bloc = une seule source (`Config`, un cœur pur, un helper).
- Autorité serveur pour la donnée camp (le client ne la recalcule pas).
- Tout l'UI en `Scale` (responsive). Couleurs en triplets RGB dans `Config`, converties client via `UiTemplate.color3`.
- Boussole = **camp + coéquipiers, rien d'autre** (CORE §7) : pas de N/E/S/O, pas de distance, pas de butin.
- Un commit par tâche ; `stylua src/ tests/ tools/` avant toute CI.
- **⚠️ Avant `lune run tools/ci` : arrêter `./tools/dev`** (la CI lance `tools/build` qui efface `.build/processed`, en conflit avec le watcher). Relancer `./tools/dev` après.

---

### Task 1 : CompassCore (cœur pur + tests)

**Files:**
- Create: `src/shared/Core/CompassCore.luau`
- Test: `tests/cores/CompassCore.spec.luau`

**Interfaces:**
- Produces: `CompassCore.markerX(cameraYaw: number, targetBearing: number, fovRad: number): { x: number, clamped: boolean }`
  - `x` : 0 = bord gauche, 0.5 = droit devant, 1 = bord droit (borné à `[0,1]`).
  - `clamped` : `true` si la cible est hors du champ (`|rel| > fovRad/2`).

- [ ] **Step 1 : Écrire le test qui échoue**

Create `tests/cores/CompassCore.spec.luau` :

```luau
--!strict
-- Tests du cœur pur de la boussole (CORE §7). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local CompassCore = require("@Shared/Core/CompassCore")

local PI = math.pi
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function()
	test.suite("CompassCore (CORE §7)", function()
		test.case("droit devant -> centre, non clampé", function()
			local m = CompassCore.markerX(0, 0, PI)
			check.is_true(near(m.x, 0.5))
			check.is_false(m.clamped)
		end)

		test.case("à droite -> x > 0.5, à gauche -> x < 0.5 (symétrique)", function()
			local right = CompassCore.markerX(0, PI / 4, PI)
			local left = CompassCore.markerX(0, -PI / 4, PI)
			check.is_true(right.x > 0.5)
			check.is_true(left.x < 0.5)
			check.is_true(near(right.x + left.x, 1)) -- symétrie autour de 0.5
			check.is_false(right.clamped)
			check.is_false(left.clamped)
		end)

		test.case("bord du champ (±90° pour fov=180°) -> x≈0/1, non clampé", function()
			local edge = CompassCore.markerX(0, PI / 2, PI)
			check.is_true(near(edge.x, 1))
			check.is_false(edge.clamped) -- pile à la limite : encore visible
		end)

		test.case("pile derrière -> clampé et borné à un bord", function()
			local back = CompassCore.markerX(0, PI, PI)
			check.is_true(back.clamped)
			check.is_true(near(back.x, 0) or near(back.x, 1))
		end)

		test.case("wrap : un cap hors [-π,π] donne le même résultat que son équivalent", function()
			local a = CompassCore.markerX(0, PI / 4, PI)
			local b = CompassCore.markerX(0, PI / 4 + 2 * PI, PI)
			check.is_true(near(a.x, b.x))
			-- wrap aussi sur cameraYaw
			local c = CompassCore.markerX(2 * PI, PI / 4, PI)
			check.is_true(near(a.x, c.x))
		end)
	end)
end
```

- [ ] **Step 2 : Lancer le test, vérifier qu'il échoue**

Run: `export PATH="$HOME/.rokit/bin:$PATH"; lune run tools/run-tests`
Expected: FAIL — `CompassCore` introuvable (module manquant).

- [ ] **Step 3 : Implémenter le cœur pur**

Create `src/shared/Core/CompassCore.luau` :

```luau
--!strict
-- PROJET EXPEDITION — CompassCore : projection d'un relèvement sur le ruban de la boussole (CORE §7). PUR,
-- déterministe, sans API Roblox : ne reçoit que des nombres (radians). La conversion « position monde ->
-- caps » vit dans la coquille client (Compass.luau). Repère : 0 = bord gauche, 0.5 = droit devant, 1 = bord
-- droit ; une cible hors du champ visible est clampée au bord (le camp reste toujours trouvable).
local CompassCore = {}

export type Marker = { x: number, clamped: boolean }

-- Ramène un angle (radians) dans (-π, π]. Le % de Lua prend le signe du diviseur (positif) : sûr pour les
-- entrées négatives ou > 2π.
local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Position du marqueur pour une cible de cap absolu `targetBearing`, vue depuis un regard de cap `cameraYaw`,
-- avec un champ total `fovRad`. Seul l'ÉCART des deux caps compte (repère absolu indifférent).
function CompassCore.markerX(cameraYaw: number, targetBearing: number, fovRad: number): Marker
	local rel = wrap(targetBearing - cameraYaw)
	local half = fovRad / 2
	local x = math.clamp(0.5 + rel / fovRad, 0, 1)
	return { x = x, clamped = math.abs(rel) > half }
end

return CompassCore
```

- [ ] **Step 4 : Lancer le test, vérifier qu'il passe**

Run: `lune run tools/run-tests`
Expected: PASS (suite « CompassCore (CORE §7) » verte, plus toutes les suites existantes).

- [ ] **Step 5 : Formater + commit**

```bash
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/
git add src/shared/Core/CompassCore.luau tests/cores/CompassCore.spec.luau
git commit -m "feat(compass): cœur pur CompassCore (projection ruban) + tests"
```

---

### Task 2 : Config.Compass + Icons.CAMP

**Files:**
- Modify: `src/shared/Declarations/Config.luau` (bloc `Config.Icons` ~88-96 ; ajouter un bloc `Config.Compass` après `Config.Roles`)

**Interfaces:**
- Produces : `Config.Compass = { fovDegrees, band = { position = {x,y}, size = {x,y} }, markerScale, neutralColor = {r,g,b} }` ; `Config.Icons.CAMP: string`.

- [ ] **Step 1 : Ajouter la clé d'icône CAMP**

Dans `Config.Icons`, ajouter la ligne (après `CHRONO`) :

```luau
	CHRONO = "", -- Item/Clock White
	CAMP = "", -- Main/Flag White (repère du camp sur la boussole) — repli pastille tant que vide
```

- [ ] **Step 2 : Ajouter le bloc Config.Compass**

Juste après le bloc `Config.Roles` (avant `Config.Ui`), insérer :

```luau
-- Boussole (CORE §7) : bandeau horizontal bas-centre. Camp + coéquipiers, RIEN d'autre. Tout en Scale.
Config.Compass = {
	fovDegrees = 180, -- largeur angulaire totale du ruban (cible au bord = ±90°)
	band = {
		position = { x = 0.5, y = 0.97 }, -- ancre (0.5, 1) : centré en bas
		size = { x = 0.34, y = 0.045 }, -- ruban fin
	},
	markerScale = 0.8, -- diamètre d'un marqueur = 80 % de la hauteur du ruban
	neutralColor = { 200, 205, 215 }, -- coéquipier sans rôle choisi
}
```

- [ ] **Step 3 : Vérifier la pureté (selene deny) + format**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
selene --config selene.pure.toml src/shared/Declarations
stylua src/
```
Expected: aucun warning (que des nombres/strings/triplets, zone pure respectée).

- [ ] **Step 4 : Commit**

```bash
git add src/shared/Declarations/Config.luau
git commit -m "feat(compass): Config.Compass (ruban, fov, marqueurs) + Icons.CAMP"
```

---

### Task 3 : Extraire `buildBadge` dans `UiTemplate` et rebrancher le HUD

**But :** une seule source de la « pastille icône ». Le HUD reste **visuellement identique**.

**Files:**
- Modify: `src/client/UiTemplate.luau` (ajouter `UiTemplate.badge`)
- Modify: `src/client/Hud.luau` (supprimer le `buildBadge` local + `WHITE`, appeler `UiTemplate.badge`)

**Interfaces:**
- Produces : `UiTemplate.badge(parent: Instance, iconId: string, color: Color3): Frame` — pastille ronde (fond teinté + contour + icône blanche teintée ; repli pastille si `iconId == ""`). Comportement identique à l'ancien `Hud.buildBadge`.

- [ ] **Step 1 : Ajouter `UiTemplate.badge`**

Dans `src/client/UiTemplate.luau`, avant `return UiTemplate`, ajouter (déplacement fidèle de `Hud.buildBadge`) :

```luau
-- Pastille ronde avec l'icône (blanche) teintée à `color`. Si `iconId` est vide -> pastille de couleur seule
-- (repli). SOURCE UNIQUE de la pastille d'icône (HUD + boussole) — ⛔ zéro duplication.
local BADGE_STROKE = Color3.fromRGB(15, 16, 22)
local WHITE = Color3.fromRGB(255, 255, 255)

function UiTemplate.badge(parent: Instance, iconId: string, color: Color3): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.BackgroundColor3 = color
	badge.BorderSizePixel = 0
	badge.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = BADGE_STROKE
	stroke.Thickness = 2
	stroke.Parent = badge
	if iconId ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(0.62, 0.62)
		img.Image = iconId
		img.ImageColor3 = WHITE
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 4
		img.Parent = badge
	end
	badge.Parent = parent
	return badge
end
```

- [ ] **Step 2 : Rebrancher le HUD sur `UiTemplate.badge`**

Dans `src/client/Hud.luau` :
1. Supprimer la constante `local WHITE = Color3.fromRGB(255, 255, 255)` (ligne ~19) — elle n'était utilisée que par `buildBadge`.
2. Supprimer entièrement la fonction locale `buildBadge` (lignes ~39-67).
3. Remplacer les 3 appels `buildBadge(` par `UiTemplate.badge(` :
   - dans `buildStatBar` : `local badge = UiTemplate.badge(unit, iconId, col)`
   - dans `buildChip` : `local badge = UiTemplate.badge(chip, iconId, badgeColor)`
   - pour le chrono : `local chBadge = UiTemplate.badge(chronoPill, Config.Icons.CHRONO, c3(UI.HIGHLIGHT))`

- [ ] **Step 3 : Vérifier (runtime lint + format)**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
selene src/
stylua src/
```
Expected: aucun warning (pas de variable inutilisée `WHITE`/`buildBadge`).

- [ ] **Step 4 : Vérif visuelle en Studio**

Dans Studio (dév live connecté) : lancer une partie, entrer en EXPÉDITION → le HUD (3 barres + chrono + puces) est **identique** à avant (pastilles + repli couleur). Aucune régression.

- [ ] **Step 5 : Commit**

```bash
git add src/client/UiTemplate.luau src/client/Hud.luau
git commit -m "refactor(ui): extraire la pastille d'icône dans UiTemplate.badge (HUD inchangé)"
```

---

### Task 4 : Serveur — remote `Camp` diffusé à l'armement

**Files:**
- Modify: `src/shared/Net.luau` (registre : ajouter `"Camp"`)
- Modify: `src/server/MatchSession.luau` (`arm` : diffuser le camp)

**Interfaces:**
- Produces : remote `Camp`, payload `{ cf: CFrame }` — position/orientation du camp de l'expédition en cours.

- [ ] **Step 1 : Déclarer le remote**

Dans `src/shared/Net.luau`, dans la liste des remotes serveur→client (après `"Chrono"`), ajouter :

```luau
	"Camp", -- {cf} : CFrame du camp de l'expédition en cours (boussole, CORE §7) ; diffusé à l'armement
```

- [ ] **Step 2 : Diffuser à l'armement**

Dans `src/server/MatchSession.luau`, fonction `MatchSession.arm`, juste après `campCFrame = opts.campCFrame` :

```luau
	campCFrame = opts.campCFrame
	if campCFrame then
		Net.event("Camp"):FireAllClients({ cf = campCFrame })
	end
```

- [ ] **Step 3 : Vérifier (lint + format)**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
selene src/
stylua src/
```
Expected: aucun warning.

- [ ] **Step 4 : Commit**

```bash
git add src/shared/Net.luau src/server/MatchSession.luau
git commit -m "feat(compass): diffuser le camp au client (remote Camp) à l'armement de la session"
```

---

### Task 5 : Coquille client `Compass.luau` + branchement

**Files:**
- Create: `src/client/Compass.luau`
- Modify: `src/client/Gameplay.client.luau` (require + `Compass.init()`)

**Interfaces:**
- Consumes : `CompassCore.markerX`, `UiTemplate.badge`/`color3`, `Config.Compass`/`Icons.CAMP`/`Roles.RGB`/`Ui`, remotes `Camp`/`PlayerRole`/`MatchPhase`.
- Produces : `Compass.init()`.

- [ ] **Step 1 : Écrire la coquille**

Create `src/client/Compass.luau` :

```luau
--!strict
-- PROJET EXPEDITION — Compass : boussole (CORE §7). Bandeau bas-centre ; affiche UNIQUEMENT la direction du
-- camp et des coéquipiers (pas de N/E/S/O, pas de distance, pas de butin). Trigo déléguée au cœur pur
-- CompassCore ; ici on lit caméra/joueurs/camp et on positionne des marqueurs chaque frame. Visible en
-- EXPÉDITION seulement. Lecture seule (le client ne fait jamais autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local Role = require(ReplicatedStorage.Shared.Declarations.Role)
local CompassCore = require(ReplicatedStorage.Shared.Core.CompassCore)
local UiTemplate = require(script.Parent.UiTemplate)

local Compass = {}

local CFG = Config.Compass
local c3 = UiTemplate.color3
local player = Players.LocalPlayer

local band: Frame? = nil
local markers: { [string]: Frame } = {} -- clé "camp" | tostring(userId) -> marqueur
local roleColor: { [number]: Color3 } = {} -- userId -> couleur de rôle (coéquipiers)
local campPos: Vector3? = nil
local active = false

-- Cap (radians) d'une direction projetée sur le plan XZ. Repère absolu indifférent : seul l'écart compte.
local function bearingXZ(dx: number, dz: number): number
	return math.atan2(dx, dz)
end

local function markerKeyOfPlayer(other: Player): string
	return tostring(other.UserId)
end

-- Crée (ou récupère) un marqueur nommé `key`, teinté `color`, avec l'icône `iconId` (repli pastille).
local function ensureMarker(key: string, iconId: string, color: Color3): Frame
	local existing = markers[key]
	if existing then
		return existing
	end
	local m = UiTemplate.badge(band :: Instance, iconId, color)
	m.Name = "Marker_" .. key
	m.AnchorPoint = Vector2.new(0.5, 0.5)
	m.Size = UDim2.fromScale(0.1, CFG.markerScale) -- largeur fixée par l'aspect ci-dessous
	m.ZIndex = 5
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = m
	markers[key] = m
	return m
end

local function removeMarker(key: string)
	local m = markers[key]
	if m then
		m:Destroy()
		markers[key] = nil
	end
end

-- Positionne un marqueur selon le cap absolu de sa cible ; l'estompe légèrement si elle est derrière.
local function placeMarker(m: Frame, originXZ: Vector3, target: Vector3, cameraYaw: number)
	local bearing = bearingXZ(target.X - originXZ.X, target.Z - originXZ.Z)
	local res = CompassCore.markerX(cameraYaw, bearing, math.rad(CFG.fovDegrees))
	m.Position = UDim2.new(res.x, 0, 0.5, 0)
	m.BackgroundTransparency = if res.clamped then 0.45 else 0
end

local function update()
	if not active or not band then
		return
	end
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if not hrp or not camera then
		return
	end
	local origin = hrp.Position
	local look = camera.CFrame.LookVector
	local cameraYaw = bearingXZ(look.X, look.Z)

	-- Camp (une cible fixe, si connue).
	if campPos then
		local m = ensureMarker("camp", Config.Icons.CAMP, c3(Config.Ui.HIGHLIGHT))
		placeMarker(m, origin, campPos, cameraYaw)
	else
		removeMarker("camp")
	end

	-- Coéquipiers présents dans le monde.
	local present: { [string]: boolean } = {}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local oc = other.Character
			local ohrp = oc and oc:FindFirstChild("HumanoidRootPart") :: BasePart?
			if ohrp then
				local key = markerKeyOfPlayer(other)
				present[key] = true
				local color = roleColor[other.UserId] or c3(CFG.neutralColor)
				local m = ensureMarker(key, "", color)
				m.BackgroundColor3 = color -- suit un changement de rôle en cours de partie
				placeMarker(m, origin, ohrp.Position, cameraYaw)
			end
		end
	end
	-- Retirer les marqueurs de coéquipiers absents (partis / plus de personnage).
	for key in markers do
		if key ~= "camp" and not present[key] then
			removeMarker(key)
		end
	end
end

function Compass.setVisible(visible: boolean)
	active = visible
	if band then
		local gui = band.Parent :: ScreenGui
		gui.Enabled = visible
	end
end

function Compass.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Compass"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local strip = Instance.new("Frame")
	strip.Name = "Band"
	strip.AnchorPoint = Vector2.new(0.5, 1)
	strip.Position = UDim2.fromScale(CFG.band.position.x, CFG.band.position.y)
	strip.Size = UDim2.fromScale(CFG.band.size.x, CFG.band.size.y)
	strip.BackgroundColor3 = c3(Config.Ui.PANEL_BG)
	strip.BackgroundTransparency = 0.35
	strip.BorderSizePixel = 0
	strip.ClipsDescendants = true
	strip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = strip

	-- Repère « droit devant » : fin trait vertical au centre.
	local center = Instance.new("Frame")
	center.Name = "Center"
	center.AnchorPoint = Vector2.new(0.5, 0.5)
	center.Position = UDim2.fromScale(0.5, 0.5)
	center.Size = UDim2.new(0, 2, 0.6, 0)
	center.BackgroundColor3 = c3(Config.Ui.HIGHLIGHT)
	center.BackgroundTransparency = 0.3
	center.BorderSizePixel = 0
	center.ZIndex = 2
	center.Parent = strip

	band = strip

	-- Position du camp (diffusée à l'armement, CORE §7).
	Net.event("Camp").OnClientEvent:Connect(function(p: { cf: CFrame })
		campPos = p.cf.Position
	end)
	-- Couleur de rôle des coéquipiers (remote existant).
	Net.event("PlayerRole").OnClientEvent:Connect(function(p: { userId: number, role: string })
		if p.role ~= "" and Config.Roles.RGB[p.role :: Role.Role] then
			roleColor[p.userId] = c3(Config.Roles.RGB[p.role :: Role.Role])
		else
			roleColor[p.userId] = nil
		end
	end)
	-- Visible en EXPÉDITION seulement ; oubli du camp à la sortie.
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		Compass.setVisible(p.phase == "EXPEDITION")
		if p.phase ~= "EXPEDITION" then
			campPos = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(other: Player)
		roleColor[other.UserId] = nil
		removeMarker(tostring(other.UserId))
	end)

	RunService.RenderStepped:Connect(update)
end

return Compass
```

> **Vérifier le type de rôle** : si `Role` n'exporte pas un type `Role.Role`, remplacer `p.role :: Role.Role`
> par `(p.role :: any)` pour le clef de table (le repli neutre reste correct). Adapter le `require(... .Role)`
> au chemin réel (cf. `Config.luau` qui fait `require("@Shared/Declarations/Role")`).

- [ ] **Step 2 : Brancher dans Gameplay.client**

Dans `src/client/Gameplay.client.luau` :
1. Après `local ExpeditionIntro = require(script.Parent.ExpeditionIntro)`, ajouter :
   `local Compass = require(script.Parent.Compass)`
2. Après la ligne `Hud.init()`, ajouter :
   `Compass.init() -- boussole (camp + coéquipiers), visible en EXPÉDITION (CORE §7)`

- [ ] **Step 3 : Vérifier (lint + format)**

Run:
```bash
export PATH="$HOME/.rokit/bin:$PATH"
selene src/
stylua src/
```
Expected: aucun warning ni erreur de type non résolu.

- [ ] **Step 4 : Commit**

```bash
git add src/client/Compass.luau src/client/Gameplay.client.luau
git commit -m "feat(compass): coquille client (bandeau bas-centre) + branchement Gameplay"
```

---

### Task 6 : CI verte + vérif Studio + roadmap

**Files:**
- Modify: `docs/EXPEDITION_CORE.md` (cocher « Boussole (joueurs + camp) » dans la roadmap PARTIE IV)

- [ ] **Step 1 : CI complète (arrêter le dév live d'abord)**

```bash
# 1) arrêter ./tools/dev (le watcher) — sinon tools/build efface .build/processed en conflit
# 2) puis :
export PATH="$HOME/.rokit/bin:$PATH"
stylua src/ tests/ tools/
lune run tools/ci
```
Expected: `✓ CI verte` (selene + stylua + tests + build).

- [ ] **Step 2 : Vérif Studio (dév live)**

Relancer `./tools/dev`, dans Studio → Rojo → Disconnect/Connect → Play. En EXPÉDITION :
- le marqueur **camp** (pastille highlight) pointe le camp et **glisse** quand on tourne ; il **colle au bord** et s'estompe quand le camp est derrière ;
- chaque **coéquipier** apparaît à sa **teinte de rôle** et suit ses déplacements ;
- **rien** ne s'affiche au Hub / en préparation / au scoring.

- [ ] **Step 3 : Cocher la roadmap**

Dans `docs/EXPEDITION_CORE.md`, PARTIE IV : `- [ ] Boussole (joueurs + camp)` → `- [x] Boussole (joueurs + camp)`.

- [ ] **Step 4 : Commit**

```bash
git add docs/EXPEDITION_CORE.md
git commit -m "docs(core): cocher Boussole (joueurs + camp) — livrée"
```

---

## Self-Review

- **Spec coverage** : CompassCore pur (T1, spec §3.1/§6) ; Config.Compass + Icons.CAMP (T2, §5) ; extraction badge (T3, §3.3) ; remote Camp serveur (T4, §4) ; coquille + visibilité EXPÉDITION + couleurs de rôle + clamp (T5, §3.2) ; CI + Studio + roadmap (T6, §8). Contrainte « rien d'autre » respectée (aucun N/E/S/O ni distance). ✔
- **Placeholders** : aucun — code complet à chaque étape. La seule note conditionnelle (type `Role.Role`) est explicitée avec repli concret. ✔
- **Type consistency** : `markerX` renvoie `{ x, clamped }` (T1) et est consommé tel quel (T5) ; `UiTemplate.badge(parent, iconId, color)` défini (T3) et appelé partout avec cette signature (T3, T5) ; remote `Camp` payload `{ cf: CFrame }` produit (T4) et lu (T5). ✔
