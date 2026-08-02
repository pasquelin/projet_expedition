--!strict
-- INV-04 Ordre des mécanismes (doc §21.1, VC-36).
-- Interprétation : tout mécanisme global DOIT être actionnable dans au moins un état atteignable
-- (aucun levier mort, jamais atteignable dans un état où il peut être actionné). À affiner si le doc
-- précise « requis pour la progression ». Itère listes ORDONNÉES -> déterministe. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV04: Facts.InvariantModule = {
	id = "INV-04",
	label = "Ordre des mécanismes",
	factsUsed = { "actionableMechanismsByState" },

	check = function(monument, facts, _context)
		-- Ensemble des mécanismes actionnables dans au moins un état.
		local everActionable: { [string]: boolean } = {}
		for _, code in ipairs(facts.reachableStates) do
			for _, mid in ipairs(facts.actionableMechanismsByState[code]) do
				everActionable[mid] = true
			end
		end

		local verdicts: { InvariantVerdict } = {}
		for _, mechanism in ipairs(monument.mechanisms) do
			if not everActionable[mechanism.id] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-04",
					reasonCode = ReasonCodes.MECHANISM_UNREACHABLE,
					message = `mécanisme {mechanism.id} jamais actionnable (salle {mechanism.roomId} inaccessible ?)`,
					context = { roomId = mechanism.roomId },
				})
			end
		end
		return verdicts
	end,
}

return INV04
