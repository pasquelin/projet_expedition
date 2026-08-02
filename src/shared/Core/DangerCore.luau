--!strict
-- PROJET EXPEDITION — Danger scripté (doc §6). Entier 0..5 MONOTONE CROISSANT (R-GD-22).
-- Le dépôt n'ajoute rien (R-GD-21) : advance ne prend que le temps + impulsions explicites. Pur.
local Types = require("@Shared/Types/GameTypes")

type DangerState = Types.DangerState
type DangerConfig = Types.DangerConfig

local MAX_LEVEL = 5

local DangerCore = {}
DangerCore.MAX_LEVEL = MAX_LEVEL

local function levelFrom(elapsed: number, config: DangerConfig): number
	local raw = math.floor((elapsed / config.timeToMax) * MAX_LEVEL)
	return math.clamp(raw, 0, MAX_LEVEL)
end

-- Avance du temps. Le niveau ne DÉCROÎT jamais (monotonie, R-GD-22).
function DangerCore.advance(state: DangerState, dt: number, config: DangerConfig): DangerState
	local elapsed = state.elapsed + dt
	local level = math.max(state.level, levelFrom(elapsed, config))
	return { level = level, elapsed = elapsed }
end

-- Impulsion ponctuelle (relique prise, coffre, boss…) : monte le niveau, jamais ne le baisse.
function DangerCore.impulse(state: DangerState, amount: number): DangerState
	return { level = math.min(MAX_LEVEL, state.level + amount), elapsed = state.elapsed }
end

return DangerCore
