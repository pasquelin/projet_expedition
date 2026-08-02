--!strict
-- PROJET EXPEDITION — MapProps : applique la COUTURE de jeu aux props d'une carte dont le VISUEL vient
-- d'un asset .rbxmx éditable (R-RBX-15). Séparation R-EN-09 : le visuel vit dans l'asset (retouchable à
-- la souris) ; les MÉTADONNÉES (attributs, tags, prompt) sont (RÉ)appliquées ICI, en code, PAR NOM —
-- jamais figées dans l'asset (elles s'y sérialisent en binaire illisible). Idempotent et écrasant : une
-- map éditée à la souris reste jouable sans code (dupliquer un Loot_coin puis le renommer Loot_gem suffit,
-- le loader réécrit les bonnes données). Lu par CarryService (CarryPrompt + LootClass/LootWeight),
-- DepositService (LootValue), StatsService (tag ResourceOrb + ResourceType/Active). Runtime : require par
-- instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local LootTable = require(ReplicatedStorage.Shared.Declarations.LootTable)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)

local MapProps = {}

-- Butin portable (R-GD-82) sur une Part nommée "Loot_<id>" : réécrit les attributs depuis LootTable et
-- garantit le CarryPrompt. `id` inconnu de LootTable -> ignoré (part laissée telle quelle).
function MapProps.applyLoot(part: BasePart, id: string)
	local entry = LootTable[id]
	if not entry then
		return
	end
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
	if not part:FindFirstChild("CarryPrompt") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CarryPrompt"
		prompt.ActionText = "Porter (maintenir)"
		prompt.ObjectText = id
		prompt.HoldDuration = CarryConfig.promptHoldSeconds
		prompt.MaxActivationDistance = CarryConfig.promptDistance
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end
end

-- Orbe ramassée au CONTACT (R-GD-84) sur une Part nommée "Orb_<KIND>" (KIND = "SPEED" | "ENDURANCE").
function MapProps.applyOrb(part: BasePart, kind: string)
	part:SetAttribute("ResourceType", kind)
	part:SetAttribute("Active", true)
	CollectionService:AddTag(part, "ResourceOrb")
end

return MapProps
