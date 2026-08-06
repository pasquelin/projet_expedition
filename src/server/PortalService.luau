--!strict
-- PROJET EXPEDITION — PortalService : HELPER de téléportation (autorité serveur R-GD-19). Téléporte un
-- joueur au point d'arrivée d'une carte de `Workspace.Maps` : Part `Arrivee` ou la couture de CAMP
-- (`Config.Expedition.CAMP_SEAM`), sinon son `SpawnLocation`, sinon son pivot. Porte aussi la SOURCE UNIQUE
-- de l'ORIENTATION d'arrivée (`facing`) : on débarque toujours face au CENTRE de la carte, jamais le nez
-- dans un mur — réutilisée par ExpeditionStart (arrivée en expédition + respawn au camp). Le PLACEMENT et le
-- déclenchement des portails vivent dans HubPortals ; ce module ne fait que le déplacement. Require instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local PortalService = {}

local ARRIVAL_LIFT = Vector3.new(0, 5, 0) -- on arrive un peu au-dessus pour ne pas s'encastrer

-- Oriente une CFrame d'arrivée vers le CENTRE de la carte (regard HORIZONTAL : on ne pique pas du nez).
-- Repli sur la CFrame d'origine si la carte n'a pas de boîte (pas un Model) ou si le point est confondu
-- avec le centre. SOURCE UNIQUE de l'orientation d'arrivée (⛔ zéro recopie côté ExpeditionStart).
function PortalService.facing(map: Instance, cf: CFrame): CFrame
	if not map:IsA("Model") then
		return cf
	end
	local center = map:GetBoundingBox().Position
	local from = cf.Position
	local flat = Vector3.new(center.X - from.X, 0, center.Z - from.Z)
	if flat.Magnitude < 1 then
		return cf
	end
	return CFrame.lookAt(from, from + flat.Unit)
end

-- CFrame d'arrivée d'une carte : Part "Arrivee"/couture de camp, sinon son SpawnLocation, sinon son pivot.
local function arrivalCFrame(map: Instance): CFrame?
	local arrivee = map:FindFirstChild("Arrivee", true)
		or map:FindFirstChild(Config.Expedition.CAMP_SEAM, true)
	if arrivee and arrivee:IsA("BasePart") then
		return PortalService.facing(map, arrivee.CFrame + ARRIVAL_LIFT)
	end
	local spawn = map:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return PortalService.facing(map, spawn.CFrame + ARRIVAL_LIFT)
	end
	if map:IsA("Model") then
		return map:GetPivot() + ARRIVAL_LIFT
	end
	return nil
end

-- Téléporte `player` à l'arrivée de la carte `mapName`. true si le déplacement a eu lieu.
function PortalService.teleport(player: Player, mapName: string): boolean
	local maps = Workspace:FindFirstChild("Maps")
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
