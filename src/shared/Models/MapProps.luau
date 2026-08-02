--!strict
-- PROJET EXPEDITION — MapProps : LA couche « couture » d'une carte dont le VISUEL vient d'un asset .rbxmx
-- éditable (R-RBX-15). Séparation R-EN-09 : le visuel vit dans l'asset (retouchable à la souris) ; les
-- MÉTADONNÉES (attributs, tags, prompts) sont (RÉ)appliquées ICI, en code, PAR NOM — jamais figées dans
-- l'asset (elles s'y sérialisent en binaire). Idempotent et écrasant : une map éditée à la souris reste
-- jouable sans code (dupliquer un Loot_coin puis le renommer Loot_gem suffit). MapLoader ne fait que
-- cloner la carte et router chaque instance nommée vers l'`apply*` correspondant. Lu par CarryService
-- (CarryPrompt + LootClass/LootWeight), DepositService (tag DepositVolume + LootValue), StatsService (tag
-- ResourceOrb + ResourceType/Active), ExtractionService/ElevatorController (prompts). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local LootTable = require(ReplicatedStorage.Shared.Declarations.LootTable)
local Prompt = require(script.Parent.Prompt)

-- Course par défaut de l'ascenseur si l'asset ne porte pas d'attributs LowY/HighY (studs, [À CALIBRER]).
-- Défaut de secours seulement : la carte exportée porte déjà ses bornes.
local ELEVATOR_RISE = 15

local MapProps = {}

-- Butin portable (R-GD-82) sur une Part "Loot_<id>" : réécrit les attributs depuis LootTable + CarryPrompt.
-- `id` inconnu de LootTable -> ignoré (part laissée telle quelle).
function MapProps.applyLoot(part: BasePart, id: string)
	local entry = LootTable[id]
	if not entry then
		return
	end
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
	Prompt.attach(
		part,
		{ name = "CarryPrompt", actionText = "Porter (maintenir)", objectText = id }
	)
end

-- Orbe ramassée au CONTACT (R-GD-84) sur une Part "Orb_<KIND>" (KIND = "SPEED" | "ENDURANCE").
function MapProps.applyOrb(part: BasePart, kind: string)
	part:SetAttribute("ResourceType", kind)
	part:SetAttribute("Active", true)
	CollectionService:AddTag(part, "ResourceOrb")
end

-- Zone de dépôt (R-GD-85) : le tag est lu par DepositService (GetTagged).
function MapProps.applyDepositPad(part: BasePart)
	CollectionService:AddTag(part, "DepositVolume")
end

-- Zone d'extraction (R-GD-45) : prompt maintenu, lu par ExtractionService (PromptTriggered).
function MapProps.applyExtractPad(part: BasePart)
	Prompt.attach(
		part,
		{ name = "ExtractPrompt", actionText = "S'extraire (maintenir)", objectText = "Sortie" }
	)
end

-- Pad de lancement d'expédition (B-03) : prompt maintenu, lu par PlayLoop (PREPARATION -> EXPEDITION).
function MapProps.applyStartPad(part: BasePart)
	Prompt.attach(part, {
		name = "StartPrompt",
		actionText = "Lancer l'expédition (maintenir)",
		objectText = "Départ",
	})
end

-- Cabine d'ascenseur (T-03) : bornes basse/haute (défaut de secours si l'asset ne les porte pas) + prompt.
function MapProps.applyElevator(part: BasePart)
	if part:GetAttribute("LowY") == nil then
		part:SetAttribute("LowY", part.Position.Y)
	end
	if part:GetAttribute("HighY") == nil then
		part:SetAttribute("HighY", (part:GetAttribute("LowY") :: number) + ELEVATOR_RISE)
	end
	Prompt.attach(part, {
		name = "ElevatorPrompt",
		actionText = "Appeler / envoyer l'ascenseur",
		objectText = "Ascenseur",
	})
end

return MapProps
