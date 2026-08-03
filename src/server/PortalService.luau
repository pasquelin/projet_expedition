--!strict
-- PROJET EXPEDITION — PortalService : NAVIGATION PAR BLOCS PHYSIQUES (hall + portails). Remplace le menu.
-- Un bloc nommé `Portal_<Map>` porte un prompt « PortalPrompt » (action carré manette / E clavier, posé
-- par MapProps.applyPortal). PRESSER le prompt TÉLÉPORTE le joueur au point d'arrivée de
-- `Workspace.Maps.<Map>` : une Part `Arrivee` si présente, sinon le `SpawnLocation` de la carte, sinon son
-- pivot. Autorité serveur (R-GD-19). Runtime : require par instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local Workspace = game:GetService("Workspace")

local PortalService = {}

local PREFIX = "Portal_"
local ARRIVAL_LIFT = Vector3.new(0, 5, 0) -- on arrive un peu au-dessus du point pour ne pas s'encastrer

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
	local maps = Workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(mapName)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (map and root and root:IsA("BasePart")) then
		return
	end
	local cf = arrivalCFrame(map)
	if cf then
		root.CFrame = cf -- root narrowé en BasePart par la garde ci-dessus
	end
end

function PortalService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "PortalPrompt" then
			return
		end
		local part = prompt.Parent
		if part and part:IsA("BasePart") and string.sub(part.Name, 1, #PREFIX) == PREFIX then
			teleport(player, string.sub(part.Name, #PREFIX + 1))
		end
	end)
end

return PortalService
