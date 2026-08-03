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

-- Bloc portail du hall (navigation physique) : `Portal_<Map>`. Pose (1) un prompt « carré » (ButtonX
-- manette / E clavier), PRESSION (hold 0), lu par PortalService pour téléporter vers `<Map>` ; (2) un
-- label flottant toujours visible = le nom de la destination. `mapName` = ce qui suit `Portal_`.
function MapProps.applyPortal(part: BasePart, mapName: string)
	Prompt.attach(part, {
		name = "PortalPrompt",
		actionText = "Y aller",
		objectText = mapName,
		hold = 0, -- pression (carré / E), pas de maintien
		distance = 10,
	})
	if not part:FindFirstChild("PortalLabel") then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "PortalLabel"
		billboard.Size = UDim2.fromOffset(200, 48)
		billboard.StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0)
		billboard.AlwaysOnTop = true
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.4
		label.Text = mapName
		label.Parent = billboard
		billboard.Parent = part
	end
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
