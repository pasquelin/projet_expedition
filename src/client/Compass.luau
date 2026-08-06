--!strict
-- PROJET EXPEDITION — Compass : boussole (CORE §7 amendé). Bandeau bas-centre ; affiche la direction du camp,
-- des coéquipiers et les points cardinaux N/E/S/O (pas de distance, pas de butin). Trigo déléguée au cœur pur
-- CompassCore ; ici on lit caméra/joueurs/camp et on positionne des marqueurs chaque frame. Visible en
-- EXPÉDITION seulement. Lecture seule (le client ne fait jamais autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local CompassCore = require(ReplicatedStorage.Shared.Core.CompassCore)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)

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

-- Invariants pré-calculés une fois (⛔ pas de math.rad / conversion Color3 par frame dans update).
local FOV_RAD = math.rad(CFG.fovDegrees) -- champ visible du ruban (radians)
local CAMP_COLOR = c3(Config.Ui.HIGHLIGHT) -- teinte du marqueur camp
local NEUTRAL_COLOR = c3(Config.Ui.TEXT_NEUTRAL) -- coéquipier sans rôle (source unique = palette UI)

-- Points cardinaux (CORE §7 amendé) : directions FIXES du monde -> cap PRÉCALCULÉ (jamais recalculé par
-- frame). Convention : N = -Z, E = +X, S = +Z, O = -X (bearingXZ, même repère que caméra/cibles).
local CARDINALS = {
	{ text = Loc.get("compass_n"), bearing = bearingXZ(0, -1) },
	{ text = Loc.get("compass_e"), bearing = bearingXZ(1, 0) },
	{ text = Loc.get("compass_s"), bearing = bearingXZ(0, 1) },
	{ text = Loc.get("compass_o"), bearing = bearingXZ(-1, 0) },
}
local cardinalLabels: { TextLabel } = {}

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
	local res = CompassCore.markerX(cameraYaw, bearing, FOV_RAD)
	m.Position = UDim2.fromScale(res.x, 0.5)
	m.BackgroundTransparency = if res.clamped then 0.45 else 0
end

local function update()
	if not active or not band then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local look = camera.CFrame.LookVector
	local cameraYaw = bearingXZ(look.X, look.Z)

	-- Points cardinaux : n'ont besoin QUE de la caméra (pas de l'origine joueur). Glissent sur le ruban ;
	-- masqués hors du champ visible (comportement de boussole — pas d'épinglage au bord comme les marqueurs).
	for i, lbl in ipairs(cardinalLabels) do
		local res = CompassCore.markerX(cameraYaw, CARDINALS[i].bearing, FOV_RAD)
		lbl.Position = UDim2.fromScale(res.x, 0.5)
		lbl.Visible = not res.clamped
	end

	-- Marqueurs camp + coéquipiers : besoin de l'ORIGINE (HRP). Absente (respawn) -> cardinaux déjà posés.
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	local origin = hrp.Position

	-- Camp (une cible fixe, si connue).
	if campPos then
		local m = ensureMarker("camp", Config.Icons.CAMP, CAMP_COLOR)
		placeMarker(m, origin, campPos, cameraYaw)
	else
		removeMarker("camp")
	end

	-- Coéquipiers : passe UNIQUE — présent avec personnage -> (place) ; sinon -> retire son marqueur (mort/
	-- respawn). Le départ définitif de la partie est géré par Players.PlayerRemoving (pas de sweep par frame).
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local key = tostring(other.UserId)
			local oc = other.Character
			local ohrp = oc and oc:FindFirstChild("HumanoidRootPart") :: BasePart?
			if ohrp then
				local color = roleColor[other.UserId] or NEUTRAL_COLOR
				local m = ensureMarker(key, "", color)
				m.BackgroundColor3 = color -- suit un changement de rôle en cours de partie
				placeMarker(m, origin, ohrp.Position, cameraYaw)
			else
				removeMarker(key)
			end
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

	-- Points cardinaux N/E/S/O (CORE §7 amendé) : labels persistants, repositionnés chaque frame.
	for _, card in ipairs(CARDINALS) do
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Card_" .. card.text
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Size = UDim2.fromScale(0.08, 0.8)
		lbl.BackgroundTransparency = 1
		lbl.Text = card.text
		lbl.TextColor3 = c3(CFG.cardinalColor)
		lbl.TextTransparency = 0.15
		lbl.TextScaled = true
		lbl.Font = Theme.FONT_BODY
		lbl.ZIndex = 3
		lbl.Visible = false
		lbl.Parent = strip
		local lblMax = Instance.new("UITextSizeConstraint")
		lblMax.MaxTextSize = 14
		lblMax.Parent = lbl
		cardinalLabels[#cardinalLabels + 1] = lbl
	end

	-- Position du camp (diffusée à l'armement, CORE §7).
	Net.event("Camp").OnClientEvent:Connect(function(p: { cf: CFrame })
		campPos = p.cf.Position
	end)
	-- Couleur de rôle des coéquipiers (remote existant) — repli neutre si rôle vide (source unique : roleColor).
	Net.event("PlayerRole").OnClientEvent:Connect(function(p: { userId: number, role: string })
		roleColor[p.userId] = UiTemplate.roleColor(p.role)
	end)
	-- Visible seulement si JE suis EN EXPÉDITION (participation réelle, attribut serveur) ET phase EXPEDITION —
	-- PAS la phase globale partagée (sinon en LOCAL, un joueur du Hub verrait la boussole du match d'un autre).
	local currentPhase = ""
	local function refreshVisible()
		local inExp = player:GetAttribute(Config.Expedition.IN_EXPEDITION_ATTR) == true
		local show = inExp and currentPhase == "EXPEDITION"
		Compass.setVisible(show)
		if not show then
			campPos = nil
		end
	end
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		currentPhase = p.phase
		refreshVisible()
	end)
	player:GetAttributeChangedSignal(Config.Expedition.IN_EXPEDITION_ATTR):Connect(refreshVisible)
	refreshVisible()
	Players.PlayerRemoving:Connect(function(other: Player)
		roleColor[other.UserId] = nil
		removeMarker(tostring(other.UserId))
	end)

	RunService.RenderStepped:Connect(update)
end

return Compass
