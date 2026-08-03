--!strict
-- PROJET EXPEDITION — PortalService : NAVIGATION PAR BLOCS PHYSIQUES (hall + portails). Remplace le menu
-- de départ. Marcher sur un bloc nommé `Portal_<Map>` (ex. Portal_Entrainement, Portal_Jouer, Portal_Score,
-- Portal_Launch) TÉLÉPORTE le joueur au point d'arrivée de `Workspace.Maps.<Map>` : une Part `Arrivee` si
-- présente, sinon le `SpawnLocation` de la carte, sinon son pivot. Autorité serveur (R-GD-19). Anti-spam
-- par cooldown. Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PortalService = {}

local PREFIX = "Portal_"
local COOLDOWN = 1.5 -- s : évite de re-téléporter en boucle tant qu'on est sur le bloc [À CALIBRER]
local ARRIVAL_LIFT = Vector3.new(0, 5, 0) -- on arrive un peu au-dessus du point pour ne pas s'encastrer

local lastUse: { [Player]: number } = {}

-- CFrame d'arrivée d'une carte : Part "Arrivee", sinon son SpawnLocation, sinon son pivot.
local function arrivalCFrame(map: Instance): CFrame?
	local arrivee = map:FindFirstChild("Arrivee", true)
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

local function teleport(player: Player, mapName: string)
	local now = os.clock()
	if lastUse[player] and now - lastUse[player] < COOLDOWN then
		return
	end
	local maps = Workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(mapName)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (map and root and root:IsA("BasePart")) then
		return
	end
	local cf = arrivalCFrame(map)
	if not cf then
		return
	end
	lastUse[player] = now
	root.CFrame = cf -- root est narrowé en BasePart par la garde ci-dessus
end

local function bindPortal(part: BasePart)
	local mapName = string.sub(part.Name, #PREFIX + 1)
	part.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if player then
			teleport(player, mapName)
		end
	end)
end

function PortalService.start()
	local maps = Workspace:WaitForChild("Maps")
	for _, inst in ipairs(maps:GetDescendants()) do
		if inst:IsA("BasePart") and string.sub(inst.Name, 1, #PREFIX) == PREFIX then
			bindPortal(inst)
		end
	end
	-- Un bloc portail ajouté à la souris (ou par un import) devient actif sans redémarrer le serveur.
	maps.DescendantAdded:Connect(function(inst: Instance)
		if inst:IsA("BasePart") and string.sub(inst.Name, 1, #PREFIX) == PREFIX then
			bindPortal(inst)
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastUse[player] = nil
	end)
end

return PortalService
