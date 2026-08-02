--!strict
-- INV-09 Intégrité géométrique (doc §21.1, §47.3 : PRE_LAUNCH uniquement, VC-36). Le rapport de
-- placement doit être complet (aucun chevauchement, connecteurs appariés, couloirs fermés).
-- Consomme context.placementReport (fourni par l'atelier). Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV09: Facts.InvariantModule = {
	id = "INV-09",
	label = "Intégrité géométrique",
	factsUsed = { "placementReport" },

	check = function(_monument, _facts, context)
		local verdicts: { InvariantVerdict } = {}
		local report = context.placementReport
		if report ~= nil and not report.complete then
			table.insert(verdicts, {
				ok = false,
				invariantId = "INV-09",
				reasonCode = ReasonCodes.PLACEMENT_INCOMPLETE,
				message = "rapport de placement incomplet (chevauchement / connecteur non apparié / couloir ouvert)",
			})
		end
		return verdicts
	end,
}

return INV09
