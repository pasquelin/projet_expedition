--!strict
-- PROJET EXPEDITION — MapVisibility (client) : n'affiche que la carte OÙ SE TROUVE le joueur local ;
-- masque les autres. Invisibilité LOCALE (LocalTransparencyModifier sur les Part + .Enabled sur les
-- BillboardGui/SurfaceGui) : ne touche NI les fichiers, NI le serveur, NI les autres joueurs. La carte
-- courante = celle dont la boîte englobante est la plus proche (rafraîchi périodiquement). Répond à
-- « sur une map je ne vois pas les autres ». Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer

local MapVisibility = {}

local INTERVAL = 0.4
local currentMap: Instance? = nil

local function setMapShown(map: Instance, shown: boolean)
	for _, inst in ipairs(map:GetDescendants()) do
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if shown then 0 else 1
		elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
			inst.Enabled = shown
		end
	end
end

local function nearestMap(pos: Vector3): Instance?
	local maps = Workspace:FindFirstChild("Maps")
	if not maps then
		return nil
	end
	local best: Instance? = nil
	local bestDist = math.huge
	for _, map in ipairs(maps:GetChildren()) do
		if map:IsA("Model") then
			local center: Vector3? = nil
			pcall(function()
				local cf = map:GetBoundingBox()
				center = cf.Position
			end)
			if center then
				local d = (center - pos).Magnitude
				if d < bestDist then
					bestDist = d
					best = map
				end
			end
		end
	end
	return best
end

local function refresh()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local near = nearestMap(root.Position)
	if near and near ~= currentMap then
		local maps = Workspace:FindFirstChild("Maps")
		if maps then
			for _, map in ipairs(maps:GetChildren()) do
				setMapShown(map, map == near)
			end
		end
		currentMap = near
	end
end

function MapVisibility.init()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc >= INTERVAL then
			acc = 0
			refresh()
		end
	end)
end

return MapVisibility
