--!strict
-- PROJET EXPEDITION — MapLoader : les cartes vivent dans Workspace.Maps (montées par Rojo depuis
-- assets/maps/*, VISIBLES et éditables à la souris, posées côte à côte). `activate(mapName)` ACTIVE une
-- carte SUR PLACE : il route chaque instance nommée vers la couche de couture MapProps (R-RBX-15) — la
-- LOGIQUE (tags, attributs, prompts) est posée par nom, sans jamais cloner ni déplacer la carte. Les
-- autres cartes de Workspace.Maps ne sont pas touchées (décors inertes à côté). Conventions de nom :
-- Loot_<id>, Orb_<KIND>, ElevatorCar, Portal_<Map>, et le `Ground` du coffre. Autorité serveur (R-GD-19). La
-- géométrie n'est pas la source de vérité (R-EN-09). Runtime : require par instance.
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent.Parent.Declarations.Config)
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
		elseif
			name == Config.Maps.GROUND
			and inst.Parent
			and inst.Parent.Name == Config.Expedition.CHEST_SEAM
		then
			-- Le COFFRE est la zone de dépôt : on le remplit en y apportant du butin (CORE §3 amendé —
			-- il n'y a plus de pad séparé au camp, le coffre est le seul point de collecte).
			MapProps.applyDepositPad(inst)
		elseif name == "ElevatorCar" then
			MapProps.applyElevator(inst)
		elseif string.sub(name, 1, 7) == "Portal_" then
			MapProps.applyPortal(inst, string.sub(name, 8))
		end
	end
end

-- Active la carte `mapName`, déjà présente dans Workspace.Maps (montée par Rojo, visible/éditable). Applique
-- la couture par nom SUR PLACE (pas de clone : la carte reste où l'auteur l'a posée) et renvoie le Model.
-- Une seule source d'activation pour toute carte (⛔ zéro duplication).
function MapLoader.activate(mapName: string): Model
	local maps = Workspace:WaitForChild(Config.Maps.FOLDER)
	local map = maps:WaitForChild(mapName) :: Model
	applySeam(map)
	return map
end

return MapLoader
