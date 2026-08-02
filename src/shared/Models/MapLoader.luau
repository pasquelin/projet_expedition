--!strict
-- PROJET EXPEDITION — MapLoader : charge une carte depuis un asset .rbxmx ÉDITABLE (assets/maps/*, monté
-- sous ReplicatedStorage.Assets.Maps) et ROUTE chaque instance nommée vers la couche de couture MapProps
-- (R-RBX-15). Le VISUEL vit dans l'asset (retouchable à la souris) ; la LOGIQUE (tags, attributs, prompts)
-- est posée par MapProps au chargement, donc une map éditée à la main reste jouable sans code. Conventions
-- de nom : Loot_<id>, Orb_<KIND>, DepositPad, ExtractPad, ElevatorCar. Autorité serveur (R-GD-19). La
-- géométrie n'est pas la source de vérité (R-EN-09). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapProps = require(script.Parent.MapProps)

local MapLoader = {}

-- Route chaque BasePart nommée de la carte vers sa couture (MapProps).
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
			MapProps.applyDepositPad(inst)
		elseif name == "ExtractPad" then
			MapProps.applyExtractPad(inst)
		elseif name == "ElevatorCar" then
			MapProps.applyElevator(inst)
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
