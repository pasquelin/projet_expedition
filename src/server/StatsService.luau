--!strict
-- PROJET EXPEDITION — StatsService : autorité des barres Vitesse + Endurance (R-GD-83, amendement v2.1).
-- Vitesse : remonte, se vide au sprint ; sprint impossible à 0 (attribut CanSprint lu par
-- MovementAuthority). Endurance : remonte, se vide en portant (× poids) ; à 0, l'objet est lâché.
-- Consommables au contact (R-GD-84) : orbes taggées "ResourceOrb" -> rechargent la barre. Autorité
-- serveur (R-GD-19). Runtime : require par instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local StatsConfig = require(ReplicatedStorage.Shared.Declarations.StatsConfig)
local MovementAuthority = require(script.Parent.MovementAuthority)
local CarryService = require(script.Parent.CarryService)

local StatsService = {}

type Stats = { speed: number, endurance: number }
local stats: { [Player]: Stats } = {}
local sinceBroadcast = 0

local function defaultStats(): Stats
	return { speed = StatsConfig.maxSpeed, endurance = StatsConfig.maxEndurance }
end

local function get(player: Player): Stats
	local s = stats[player]
	if not s then
		s = defaultStats()
		stats[player] = s
	end
	return s
end

local function broadcast(player: Player)
	local s = get(player)
	Net.event("Stats"):FireClient(player, { speed = s.speed, endurance = s.endurance })
end

-- Recharge une barre (item au contact). kind = "SPEED" | "ENDURANCE".
function StatsService.addResource(player: Player, kind: string, amount: number)
	local s = get(player)
	if kind == "SPEED" then
		s.speed = math.min(StatsConfig.maxSpeed, s.speed + amount)
	elseif kind == "ENDURANCE" then
		s.endurance = math.min(StatsConfig.maxEndurance, s.endurance + amount)
	end
	broadcast(player)
end

local function step(dt: number)
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if not char then
			continue
		end
		local s = get(player)
		local carryKind = char:GetAttribute("CarryKind") :: string?
		local sprinting = char:GetAttribute("Sprinting") == true

		-- Régénérations.
		s.speed = math.min(StatsConfig.maxSpeed, s.speed + StatsConfig.speedRegenPerSec * dt)
		s.endurance =
			math.min(StatsConfig.maxEndurance, s.endurance + StatsConfig.enduranceRegenPerSec * dt)

		-- Sprint -> consomme la Vitesse (sauf en portage HEAVY, où le sprint est de toute façon interdit).
		if sprinting and carryKind ~= "HEAVY" then
			s.speed = math.max(0, s.speed - StatsConfig.sprintDrainPerSec * dt)
		end

		-- Portage -> draine l'Endurance (× poids de l'objet / poids de référence).
		if carryKind ~= nil then
			local weight = (char:GetAttribute("CarryWeight") :: number?)
				or StatsConfig.carryRefWeight
			local factor = weight / StatsConfig.carryRefWeight
			s.endurance = math.max(0, s.endurance - StatsConfig.carryDrainPerSec * factor * dt)
		end

		-- Sprint impossible à 0 de Vitesse -> coupe le sprint (attribut lu par MovementAuthority).
		local canSprint = s.speed > 0
		if char:GetAttribute("CanSprint") ~= canSprint then
			char:SetAttribute("CanSprint", canSprint)
			if not canSprint then
				char:SetAttribute("Sprinting", false)
			end
			MovementAuthority.apply(char)
		end

		-- Porter impossible à 0 d'Endurance (R-GD-83) : attribut lu par CarryService.grab.
		-- Écrit seulement au basculement 0↔>0 (comme CanSprint) : pas d'écriture par frame.
		local canCarry = s.endurance > 0
		if char:GetAttribute("CanCarry") ~= canCarry then
			char:SetAttribute("CanCarry", canCarry)
		end

		-- Épuisé en portant -> lâche forcé (R-GD-83).
		if carryKind ~= nil and s.endurance <= 0 then
			CarryService.drop(player)
			Net.event("Notice"):FireClient(player, { text = "Épuisé — tu lâches l'objet !" })
		end
	end

	-- Diffusion throttlée (~8 Hz) pour les barres.
	sinceBroadcast += dt
	if sinceBroadcast >= 0.12 then
		sinceBroadcast = 0
		for _, player in ipairs(Players:GetPlayers()) do
			broadcast(player)
		end
	end
end

function StatsService.start()
	-- Init au spawn (barres pleines) + attribut CanSprint.
	local function bindPlayer(player: Player)
		local function onChar(char: Model)
			stats[player] = defaultStats()
			char:SetAttribute("CanSprint", true)
			char:SetAttribute("CanCarry", true)
			broadcast(player)
		end
		if player.Character then
			onChar(player.Character)
		end
		player.CharacterAdded:Connect(onChar)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		stats[player] = nil
	end)

	-- Consommables au contact (R-GD-84) : orbes taggées "ResourceOrb".
	local function bindOrb(orb: Instance)
		if not orb:IsA("BasePart") then
			return
		end
		orb.Touched:Connect(function(hit: BasePart)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character)
			if not player or not orb:GetAttribute("Active") then
				return
			end
			orb:SetAttribute("Active", false)
			orb.Transparency = 1
			local kind = (orb:GetAttribute("ResourceType") :: string?) or "SPEED"
			local amount = (orb:GetAttribute("Amount") :: number?)
				or (
					if kind == "SPEED"
						then StatsConfig.speedItemAmount
						else StatsConfig.enduranceItemAmount
				)
			StatsService.addResource(player, kind, amount)
			Net.event("Notice"):FireClient(player, { text = "+" .. amount .. " " .. kind })
			task.delay(StatsConfig.orbRespawnSeconds, function()
				if orb.Parent then
					orb:SetAttribute("Active", true)
					orb.Transparency = 0
				end
			end)
		end)
	end
	for _, orb in ipairs(CollectionService:GetTagged("ResourceOrb")) do
		bindOrb(orb)
	end
	CollectionService:GetInstanceAddedSignal("ResourceOrb"):Connect(bindOrb)

	RunService.Heartbeat:Connect(step)
end

return StatsService
