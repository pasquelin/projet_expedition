--!strict
-- INV-06 Verticalité bidirectionnelle (doc §21.1, R-GD-34, VC-36). Toute connexion verticale du
-- chemin d'exploration (CLIMB) DOIT être franchissable dans les DEUX sens. Analyse statique des
-- masques de base (les puits DROP_ONLY, non-CLIMB, ne sont pas concernés). Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local CLIMB = Traversal.CAP.CLIMB

local function hasClimb(mask: number): boolean
	return bit32.band(mask, CLIMB) ~= 0
end

local INV06: Facts.InvariantModule = {
	id = "INV-06",
	label = "Verticalité bidirectionnelle",
	factsUsed = { "connections" },

	check = function(monument, _facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, c in ipairs(monument.connections) do
			local fwd = c.properties.forwardBase
			local bwd = c.properties.backwardBase
			-- Connexion verticale "joueur" = CLIMB présent dans au moins un sens.
			if hasClimb(fwd) or hasClimb(bwd) then
				if
					not (Traversal.canTraverseNormally(fwd) and Traversal.canTraverseNormally(bwd))
				then
					table.insert(verdicts, {
						ok = false,
						invariantId = "INV-06",
						reasonCode = ReasonCodes.VERTICAL_ONE_WAY,
						message = `connexion verticale {c.id} non franchissable dans les deux sens`,
						context = { blockingConnections = { c.id } },
					})
				end
			end
		end
		return verdicts
	end,
}

return INV06
