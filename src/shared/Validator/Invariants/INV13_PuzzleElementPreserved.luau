--!strict
-- INV-13 Élément d'énigme préservé (doc §21.2, §47.3 : suspendu en COLLAPSE, VC-43).
-- Interprétation : aucun mécanisme global ne doit devenir inaccessible (sa salle reste atteignable
-- dans au moins un état). À affiner avec un modèle explicite d'éléments de puzzle. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV13: Facts.InvariantModule = {
	id = "INV-13",
	label = "Élément d'énigme préservé",
	factsUsed = { "everReachableRooms" },

	check = function(monument, facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, mechanism in ipairs(monument.mechanisms) do
			if not facts.everReachableRooms[mechanism.roomId] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-13",
					reasonCode = ReasonCodes.MECHANISM_UNREACHABLE,
					message = `élément d'énigme {mechanism.id} devenu inaccessible (salle {mechanism.roomId})`,
					context = { roomId = mechanism.roomId },
				})
			end
		end
		return verdicts
	end,
}

return INV13
