--!strict
-- PROJET EXPEDITION — PortalService : HELPER de téléportation (autorité serveur R-GD-19). Téléporte un
-- joueur au point d'arrivée d'une carte de `Workspace.Maps` : la couture de CAMP
-- (`Config.Expedition.CAMP_SEAM`), sinon son `SpawnLocation`, sinon son pivot. Porte aussi la SOURCE UNIQUE
-- de l'ORIENTATION d'arrivée (`facing`) : on débarque toujours face au CENTRE de la carte, jamais le nez
-- dans un mur — réutilisée par ExpeditionStart (arrivée en expédition + respawn au camp). Le PLACEMENT et le
-- déclenchement des portails vivent dans HubPortals ; ce module ne fait que le déplacement. Require instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local PortalService = {}

local ARRIVAL_LIFT = Vector3.new(0, 5, 0) -- on arrive un peu au-dessus pour ne pas s'encastrer

-- Le CENTRE d'une carte (bounding-box), ou nil si ce n'est pas un Model. À calculer UNE fois par carte :
-- GetBoundingBox parcourt tous ses descendants.
function PortalService.centerOf(map: Instance): Vector3?
	return if map:IsA("Model") then map:GetBoundingBox().Position else nil
end

-- Oriente une CFrame d'arrivée vers le CENTRE de la carte (regard HORIZONTAL : on ne pique pas du nez).
-- Repli sur la CFrame d'origine si le centre est inconnu ou confondu avec le point. SOURCE UNIQUE de
-- l'orientation d'arrivée (⛔ zéro recopie côté ExpeditionStart). Prend le centre, PAS la carte : la
-- fonction n'a aucun besoin de connaître l'arbre, et l'appelant ne paie la bounding-box qu'une fois.
function PortalService.facing(center: Vector3?, cf: CFrame): CFrame
	if not center then
		return cf
	end
	local from = cf.Position
	local flat = Vector3.new(center.X - from.X, 0, center.Z - from.Z)
	if flat.Magnitude < 1 then
		return cf
	end
	return CFrame.lookAt(from, from + flat.Unit)
end

-- CFrame d'arrivée d'une carte : la couture de CAMP, sinon son SpawnLocation, sinon son pivot. (⛔ plus de
-- repli `Arrivee` : ce nom n'existait dans aucune carte, n'était pas au catalogue du README, et aurait
-- court-circuité en silence le `SpawnPoint` érigé en couture unique.)
local function arrivalCFrame(map: Instance): CFrame?
	local center = PortalService.centerOf(map) -- une seule bounding-box pour tous les replis
	local arrivee = map:FindFirstChild(Config.Expedition.CAMP_SEAM, true)
	if arrivee and arrivee:IsA("BasePart") then
		return PortalService.facing(center, arrivee.CFrame + ARRIVAL_LIFT)
	end
	local spawn = map:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return PortalService.facing(center, spawn.CFrame + ARRIVAL_LIFT)
	end
	if map:IsA("Model") then
		return map:GetPivot() + ARRIVAL_LIFT
	end
	return nil
end

-- Téléporte `player` à l'arrivée de la carte `mapName`. true si le déplacement a eu lieu.
function PortalService.teleport(player: Player, mapName: string): boolean
	local maps = Workspace:FindFirstChild(Config.Maps.FOLDER)
	local map = maps and maps:FindFirstChild(mapName)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (map and root and root:IsA("BasePart")) then
		return false
	end
	local cf = arrivalCFrame(map)
	if cf then
		root.CFrame = cf -- root narrowé en BasePart par la garde ci-dessus
		return true
	end
	return false
end

return PortalService
