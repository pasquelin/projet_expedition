--!strict
-- INV-17 Sanctuaire du camp (doc §21.2, §21.3 : actif en COLLAPSE, VC-36). Aucun événement ne peut
-- atteindre le camp ni couper sa dernière arête entrante : dans l'état courant, au moins une
-- connexion adjacente au camp doit être franchissable VERS le camp. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local StateCodec = require("@Shared/Validator/StateCodec")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV17: Facts.InvariantModule = {
	id = "INV-17",
	label = "Sanctuaire du camp",
	factsUsed = { "connections" },

	check = function(monument, facts, _context)
		local camp = monument.campRoomId
		local adjacency = monument.connectionsByRoom[camp]
		if adjacency == nil or #adjacency == 0 then
			return {} -- camp sans arête (monument dégénéré) : hors sujet ici
		end

		local state = StateCodec.decode(facts.reachableStates[1], facts.order)
		local hasIncoming = false
		for _, cid in ipairs(adjacency) do
			local c = monument.connections[monument.connectionIndex[cid]]
			-- Sens qui MÈNE au camp.
			local dir = if c.toRoomId == camp then "FORWARD" else "BACKWARD"
			if Traversal.canTraverseNormally(Traversal.resolveCapabilities(c, state, dir)) then
				hasIncoming = true
				break
			end
		end

		if not hasIncoming then
			return {
				{
					ok = false,
					invariantId = "INV-17",
					reasonCode = ReasonCodes.CAMP_ISOLATED,
					message = "dernière arête entrante du camp coupée : le camp devient inatteignable",
					context = { roomId = camp },
				},
			}
		end
		return {}
	end,
}

return INV17
