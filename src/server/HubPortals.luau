--!strict
-- PROJET EXPEDITION — HubPortals : COMPORTEMENT des portails du Hub. Les portails sont des INSTANCES RÉELLES
-- (prefab `Portal` baké dans la carte Hub, nommées `Portal_<internal>`, teintées par zone, éditables en
-- Studio — couture R-RBX-15 : le VISUEL est dans l'asset). Ce module ne fait QUE la logique au runtime :
-- pour chaque portail présent, il pose un label (thème via MapCatalog) et câble « marcher sur le Ground →
-- effet de particules → téléport » (PortalService). Aucune création/suppression de géométrie ici.
-- Le nom `Portal_<internal>` est le contrat ; `internal` doit exister dans Workspace.Maps. Autorité serveur.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
local PortalService = require(script.Parent.PortalService)

local HubPortals = {}

local PREFIX = "Portal_"
local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)
local EFFECT_LEAD = 0.35 -- s : laisse l'effet démarrer avant le téléport

-- Thème + couleur d'une carte depuis le catalogue (défaut : le nom interne / blanc).
local function entryFor(internal: string): (string, Color3)
	for _, e in ipairs(MapCatalog) do
		if e.internal == internal then
			return e.theme, Color3.fromRGB(e.color[1], e.color[2], e.color[3])
		end
	end
	return internal, Color3.new(1, 1, 1)
end

-- Label flottant du thème au-dessus du portail.
local function addLabel(portal: Model, text: string)
	local anchor = portal:FindFirstChild("Ground")
	if not (anchor and anchor:IsA("BasePart")) or portal:FindFirstChild("PortalLabel", true) then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PortalLabel"
	billboard.Size = UDim2.fromOffset(220, 52)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 10, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.35
	label.Text = text
	label.Parent = billboard
	billboard.Parent = anchor
end

-- Bouffée de particules à la couleur du portail, sur son Ground.
local function playEffect(ground: BasePart, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(9, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(1.6)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = ground
	emitter:Emit(55)
	Debris:AddItem(emitter, 2)
end

-- Marcher sur le Ground → (cooldown) effet + téléport vers `dest`.
local function wireTouch(portal: Model, dest: string, color: Color3)
	local ground = portal:FindFirstChild("Ground")
	if not (ground and ground:IsA("BasePart")) then
		return
	end
	local cooling: { [Player]: boolean } = {}
	ground.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or cooling[player] then
			return
		end
		cooling[player] = true
		task.delay(RETRIGGER_COOLDOWN, function()
			cooling[player] = nil
		end)
		playEffect(ground, color)
		task.wait(EFFECT_LEAD)
		PortalService.teleport(player, dest)
	end)
end

-- Câble tous les portails `Portal_<internal>` présents dans le Hub (baked). À appeler après le montage.
function HubPortals.setup()
	local maps = Workspace:WaitForChild("Maps")
	local hub = maps:FindFirstChild("Hub")
	if not hub then
		warn("[HubPortals] Carte 'Hub' introuvable dans Workspace.Maps.")
		return
	end
	for _, portal in ipairs(hub:GetChildren()) do
		if portal:IsA("Model") and string.sub(portal.Name, 1, #PREFIX) == PREFIX then
			local internal = string.sub(portal.Name, #PREFIX + 1)
			local theme, color = entryFor(internal)
			addLabel(portal, theme)
			wireTouch(portal, internal, color)
		end
	end
end

return HubPortals
