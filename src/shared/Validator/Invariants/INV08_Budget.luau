--!strict
-- INV-08 Budget (doc §21.1, R-EN-08, VC-36). Aucun plafond n'est dépassé.
-- Interprétation : monument.budget.total est la consommation normalisée (1.0 = plafond) ; > 1.0 =
-- dépassement. À affiner quand le modèle de budget complet (§25.3) sera posé. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV08: Facts.InvariantModule = {
	id = "INV-08",
	label = "Budget",
	factsUsed = { "budget" },

	check = function(monument, _facts, _context)
		local verdicts: { InvariantVerdict } = {}
		local budget = monument.budget
		if budget ~= nil then
			local total = budget.total
			if total ~= nil and total > 1.0 then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-08",
					reasonCode = ReasonCodes.BUDGET_EXCEEDED,
					message = `budget dépassé : total = {total} (> 1.0)`,
				})
			end
		end
		return verdicts
	end,
}

return INV08
