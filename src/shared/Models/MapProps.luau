--!strict
-- PROJET EXPEDITION — MapProps : instancie les PROPS d'une carte depuis les assets ÉDITABLES
-- (assets/models/*.rbxmx montés sous ReplicatedStorage.Assets.Models). Séparation R-EN-09 : le VISUEL
-- vit dans les .rbxmx (éditables à la souris dans Studio) ; les MÉTADONNÉES (attributs, tags, prompt)
-- sont appliquées ICI, en code — elles ne se sérialisent pas lisiblement dans un .rbxmx. Couture lue par
-- CarryService/DepositService (enfant "CarryPrompt", attributs LootId/LootClass/LootWeight/LootValue) et
-- StatsService (tag "ResourceOrb", attributs ResourceType/Active). 2 visuels de butin (R-GD-82) : HEAVY
-- -> Model_Statue, sinon Model_Caisse ; 2 orbes (R-GD-84). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local LootTable = require(ReplicatedStorage.Shared.Declarations.LootTable)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)
local ResourceKind = require(ReplicatedStorage.Shared.Declarations.ResourceKind)

local MapProps = {}

local function models(): Instance
	return ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Models")
end

local function cloneModel(name: string): BasePart
	local template = models():FindFirstChild(name)
	assert(template, "MapProps : asset introuvable — " .. name)
	return template:Clone() :: BasePart
end

-- Objet de butin portable (R-GD-82) : visuel cloné depuis l'asset, métadonnées appliquées ici.
function MapProps.placeLoot(parent: Instance, id: string, pos: Vector3): BasePart
	local entry = LootTable[id]
	local part = cloneModel(if entry.class == "HEAVY" then "Model_Statue" else "Model_Caisse")
	part.Name = "Loot_" .. id
	part.CFrame = CFrame.new(pos)
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CarryPrompt"
	prompt.ActionText = "Porter (maintenir)"
	prompt.ObjectText = id
	prompt.HoldDuration = CarryConfig.promptHoldSeconds
	prompt.MaxActivationDistance = CarryConfig.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	part.Parent = parent
	return part
end

-- Orbe de ressource ramassée au CONTACT (R-GD-84). kind = "SPEED" | "ENDURANCE".
function MapProps.placeOrb(parent: Instance, kind: string, pos: Vector3): BasePart
	local part = cloneModel(if kind == ResourceKind.SPEED then "Orbe_Vitesse" else "Orbe_Endurance")
	part.Name = "Orb_" .. kind
	part.CFrame = CFrame.new(pos)
	part:SetAttribute("ResourceType", kind)
	part:SetAttribute("Active", true)
	CollectionService:AddTag(part, "ResourceOrb")
	part.Parent = parent
	return part
end

return MapProps
