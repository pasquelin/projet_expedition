--!strict
-- PROJET EXPEDITION — StatsService : GLUE d'autorité des barres Vitesse + Endurance (R-GD-83, v2.1).
-- Toute la RÈGLE vit dans StatsCore (pur, testé) ; ce service ne fait que lire/écrire les attributs du
-- contrat (CharacterAttributes), diffuser les barres et déclencher le lâche forcé. Vitesse : remonte,
-- se vide au sprint ; sprint impossible à 0 (CanSprint lu par MovementAuthority). Endurance : remonte,
-- se vide en portant (× poids) ; à 0, l'objet est lâché. Consommables au contact (R-GD-84) : orbes
-- taggées "ResourceOrb". Autorité serveur (R-GD-19). Runtime : require par instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local ResourceKind = require(ReplicatedStorage.Shared.Declarations.ResourceKind)
local StatsCore = require(ReplicatedStorage.Shared.Core.StatsCore)
local GameTypes = require(ReplicatedStorage.Shared.Types.GameTypes)
local MovementAuthority = require(script.Parent.MovementAuthority)
local CarryService = require(script.Parent.CarryService)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)

local StatsService = {}

type Stats = GameTypes.Stats
local stats: { [Player]: Stats } = {}
local lastSent: { [Player]: Stats } = {} -- dernières barres diffusées (dirty-check)
local sinceBroadcast = 0

local function get(player: Player): Stats
	local s = stats[player]
	if not s then
		s = StatsCore.default(Config.Stats)
		stats[player] = s
	end
	return s
end

local function broadcast(player: Player)
	local s = get(player)
	lastSent[player] = { speed = s.speed, endurance = s.endurance }
	Net.event("Stats"):FireClient(player, { speed = s.speed, endurance = s.endurance })
end

function StatsService.addResource(player: Player, kind: GameTypes.ResourceKind, amount: number)
	stats[player] = StatsCore.addResource(get(player), kind, amount, Config.Stats)
	broadcast(player)
end

local function step(dt: number)
	-- Fenêtre de diffusion (throttle), évaluée une fois : la même boucle simule ET diffuse.
	sinceBroadcast += dt
	local doBroadcast = sinceBroadcast >= Config.Stats.broadcastSeconds
	if doBroadcast then
		sinceBroadcast = 0
	end

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if not char then
			continue
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid")
		local result = StatsCore.step(get(player), {
			dt = dt,
			sprinting = char:GetAttribute(Attr.Sprinting) == true,
			moving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0, -- se déplace réellement
			carryKind = char:GetAttribute(Attr.CarryKind) :: GameTypes.CarryKind?,
			carryWeight = (char:GetAttribute(Attr.CarryWeight) :: number?)
				or Config.Stats.carryRefWeight,
		}, Config.Stats)
		stats[player] = result.stats

		-- Sprint impossible à 0 de Vitesse -> coupe le sprint (attribut lu par MovementAuthority).
		-- Écrit seulement au basculement 0↔>0 : pas d'écriture par frame.
		if char:GetAttribute(Attr.CanSprint) ~= result.canSprint then
			char:SetAttribute(Attr.CanSprint, result.canSprint)
			if not result.canSprint then
				char:SetAttribute(Attr.Sprinting, false)
			end
			MovementAuthority.apply(char)
		end

		-- Porter impossible à 0 d'Endurance (R-GD-83) : attribut lu par CarryService.grab, au basculement.
		if char:GetAttribute(Attr.CanCarry) ~= result.canCarry then
			char:SetAttribute(Attr.CanCarry, result.canCarry)
		end

		-- Épuisé en portant -> lâche forcé (R-GD-83).
		if result.forceDrop then
			CarryService.drop(player)
			Net.event("Notice"):FireClient(player, { text = "Épuisé — tu lâches l'objet !" })
		end

		-- Diffusion throttlée + dirty-check : rien sur le réseau tant qu'aucune barre ne change
		-- (au repos, barres pleines : 0 paquet).
		if doBroadcast then
			local last = lastSent[player]
			if
				not last
				or last.speed ~= result.stats.speed
				or last.endurance ~= result.stats.endurance
			then
				broadcast(player)
			end
		end
	end
end

function StatsService.start()
	-- Init au spawn (barres pleines) + gates de départ. Câblage cycle de vie via la source UNIQUE.
	PlayerLifecycle.onCharacter(function(player: Player, char: Model)
		stats[player] = StatsCore.default(Config.Stats)
		char:SetAttribute(Attr.CanSprint, true)
		char:SetAttribute(Attr.CanCarry, true)
		broadcast(player)
	end)
	PlayerLifecycle.onRemoving(function(player: Player)
		stats[player] = nil
		lastSent[player] = nil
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
			local kind = (orb:GetAttribute("ResourceType") :: GameTypes.ResourceKind?)
				or ResourceKind.SPEED
			local amount = (orb:GetAttribute("Amount") :: number?)
				or (
					if kind == ResourceKind.SPEED
						then Config.Stats.speedItemAmount
						else Config.Stats.enduranceItemAmount
				)
			StatsService.addResource(player, kind, amount)
			Net.event("Notice"):FireClient(player, { text = "+" .. amount .. " " .. kind })
			task.delay(Config.Stats.orbRespawnSeconds, function()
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
