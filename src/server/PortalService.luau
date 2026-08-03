--!strict
-- PROJET EXPEDITION — PortalService : HELPER de téléportation (autorité serveur R-GD-19). Téléporte un
-- joueur au point d'arrivée d'une carte de `Workspace.Maps` : Part `Arrivee` ou `SpawnPoint` (pack), sinon
-- son `SpawnLocation`, sinon son pivot. Le PLACEMENT et le déclenchement des portails vivent dans
-- HubPortals (touch → effet → téléport) ; ce module ne fait que le déplacement. Runtime : require instance.
local Workspace = game:GetService("Workspace")

local PortalService = {}

local ARRIVAL_LIFT = Vector3.new(0, 5, 0) -- on arrive un peu au-dessus pour ne pas s'encastrer

-- CFrame d'arrivée d'une carte : Part "Arrivee"/"SpawnPoint", sinon son SpawnLocation, sinon son pivot.
local function arrivalCFrame(map: Instance): CFrame?
	local arrivee = map:FindFirstChild("Arrivee", true) or map:FindFirstChild("SpawnPoint", true)
	if arrivee and arrivee:IsA("BasePart") then
		return arrivee.CFrame + ARRIVAL_LIFT
	end
	local spawn = map:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		return spawn.CFrame + ARRIVAL_LIFT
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
