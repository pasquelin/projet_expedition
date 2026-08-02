--!strict
-- PROJET EXPEDITION — Score P0 (doc §3.4, simplifié). SEUL le sécurisé compte (R-GD-07) ; serveur
-- uniquement (R-GD-08) ; la défaite conserve le déposé (R-GD-46). Pur, déterministe, zéro Roblox.
local Types = require("@Shared/Types/P0Types")
local K = require("@Shared/Declarations/ScoreConstantsP0")

type ScoreInputs = Types.ScoreInputs
type ScoreBreakdown = Types.ScoreBreakdown

local ScoreCore = {}

function ScoreCore.compute(inputs: ScoreInputs): ScoreBreakdown
	local base = inputs.securedValue + inputs.relicBonus
	local deathPenalty = inputs.deaths * K.MALUS_MORT

	local resultBonus = 0
	local subtotal = base - deathPenalty
	if inputs.result == "PERFECT" then
		resultBonus = math.floor(base * (K.BONUS_PARFAIT - 1)) -- part multiplicative au-delà de x1
	elseif inputs.result == "HEROIC" then
		resultBonus = K.BONUS_HEROIQUE
	end
	-- DEFEAT : aucun bonus, mais le butin déjà sécurisé compte toujours (R-GD-46).

	local total = math.max(0, subtotal + resultBonus)
	return {
		securedValue = inputs.securedValue,
		relicBonus = inputs.relicBonus,
		resultBonus = resultBonus,
		deathPenalty = deathPenalty,
		total = total,
	}
end

return ScoreCore
