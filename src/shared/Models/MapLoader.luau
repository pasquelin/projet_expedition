--!strict
-- PROJET EXPEDITION — MapLoader : charge une carte depuis un asset .rbxmx ÉDITABLE (assets/maps/*, monté
-- sous ReplicatedStorage.Assets.Maps) et (RÉ)APPLIQUE la couture de jeu PAR NOM (R-RBX-15). Le VISUEL vit
-- dans l'asset (retouchable à la souris dans Studio) ; la LOGIQUE (tags, attributs, prompts) est posée ICI
-- au chargement — une map éditée à la main reste donc jouable sans toucher au code. Conventions de nom :
-- Loot_<id>, Orb_<KIND>, DepositPad, ExtractPad, ElevatorCar. Autorité serveur (R-GD-19). La géométrie
-- n'est pas la source de vérité (R-EN-09). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local MapProps = require(script.Parent.MapProps)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)

local MapLoader = {}

local function ensurePrompt(part: BasePart, name: string, actionText: string, objectText: string)
	local existing = part:FindFirstChild(name)
	if existing and existing:IsA("ProximityPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = CarryConfig.promptHoldSeconds
	prompt.MaxActivationDistance = CarryConfig.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
end

-- (Ré)applique la couture sur chaque BasePart nommée de la carte.
local function applySeam(root: Instance)
	for _, inst in ipairs(root:GetDescendants()) do
		if not inst:IsA("BasePart") then
			continue
		end
		local name = inst.Name
		if string.sub(name, 1, 5) == "Loot_" then
			MapProps.applyLoot(inst, string.sub(name, 6))
		elseif string.sub(name, 1, 4) == "Orb_" then
			MapProps.applyOrb(inst, string.sub(name, 5))
		elseif name == "DepositPad" then
			CollectionService:AddTag(inst, "DepositVolume")
		elseif name == "ExtractPad" then
			ensurePrompt(inst, "ExtractPrompt", "S'extraire (maintenir)", "Sortie")
		elseif name == "ElevatorCar" then
			if inst:GetAttribute("LowY") == nil then
				inst:SetAttribute("LowY", inst.Position.Y)
			end
			if inst:GetAttribute("HighY") == nil then
				inst:SetAttribute("HighY", (inst:GetAttribute("LowY") :: number) + 15)
			end
			ensurePrompt(inst, "ElevatorPrompt", "Appeler / envoyer l'ascenseur", "Ascenseur")
		end
	end
end

-- Clone l'asset de la carte ENTRAÎNEMENT dans `parent` et applique la couture. Renvoie le Model.
function MapLoader.load(parent: Instance): Model
	local maps = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Maps")
	local template = maps:WaitForChild("Entrainement")
	local map = template:Clone() :: Model
	map.Name = "Training"
	applySeam(map)
	map.Parent = parent
	return map
end

return MapLoader
