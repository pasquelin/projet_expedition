--!strict
-- PROJET EXPEDITION — Cœur PUR des barres Vitesse/Endurance (R-GD-83, amendement v2.1). Transition
-- déterministe (stats, entrée, config) -> (stats', gates). IMMUTABLE : ne mute jamais l'entrée. Aucune
-- API Roblox : le glue (StatsService) lit/écrit les attributs et diffuse ; toute la RÈGLE vit ici, testée.
local Types = require("@Shared/Types/GameTypes")
local CarryKind = require("@Shared/Declarations/CarryKind")
local ResourceKind = require("@Shared/Declarations/ResourceKind")

type Stats = Types.Stats
type StatsConfig = Types.StatsConfig
type StatsInput = Types.StatsInput
type StatsStep = Types.StatsStep

local StatsCore = {}

-- Barres pleines au spawn.
function StatsCore.default(config: StatsConfig): Stats
	return { speed = config.maxSpeed, endurance = config.maxEndurance }
end

-- Recharge une barre (consommable au contact, R-GD-84). Retourne un NOUVEL état.
function StatsCore.addResource(
	stats: Stats,
	kind: string,
	amount: number,
	config: StatsConfig
): Stats
	local speed, endurance = stats.speed, stats.endurance
	if kind == ResourceKind.SPEED then
		speed = math.min(config.maxSpeed, speed + amount)
	elseif kind == ResourceKind.ENDURANCE then
		endurance = math.min(config.maxEndurance, endurance + amount)
	end
	return { speed = speed, endurance = endurance }
end

-- Un pas de simulation : régénérations, puis drains (sprint sur la Vitesse, portage sur l'Endurance),
-- puis dérive les gates. Le sprint ne draine pas en portage HEAVY (il y est de toute façon interdit).
function StatsCore.step(stats: Stats, input: StatsInput, config: StatsConfig): StatsStep
	local speed = math.min(config.maxSpeed, stats.speed + config.speedRegenPerSec * input.dt)
	local endurance =
		math.min(config.maxEndurance, stats.endurance + config.enduranceRegenPerSec * input.dt)

	-- La Vitesse ne se vide qu'en SPRINTANT EN MOUVEMENT (tenir Maj à l'arrêt ne draine pas). `moving`
	-- nil = supposé en mouvement (compat tests). Le sprint ne draine pas en portage HEAVY (interdit).
	if input.sprinting and input.moving ~= false and input.carryKind ~= CarryKind.HEAVY then
		speed = math.max(0, speed - config.sprintDrainPerSec * input.dt)
	end

	local carrying = input.carryKind ~= nil
	if carrying then
		local factor = input.carryWeight / config.carryRefWeight
		endurance = math.max(0, endurance - config.carryDrainPerSec * factor * input.dt)
	end

	return {
		stats = { speed = speed, endurance = endurance },
		canSprint = speed > 0,
		canCarry = endurance > 0,
		forceDrop = carrying and endurance <= 0,
	}
end

return StatsCore
