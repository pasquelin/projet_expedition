--!strict
-- INV-10 Non-piégeage (doc §21.2, VC-36). Après l'événement, chaque joueur vivant conserve au moins
-- une route vers le camp (returnable dans l'état courant). État courant = reachableStates[1]. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV10: Facts.InvariantModule = {
	id = "INV-10",
	label = "Non-piégeage",
	factsUsed = { "returnableRoomsByState", "playerRooms" },

	check = function(_monument, facts, context)
		local verdicts: { InvariantVerdict } = {}
		local order = context.playerOrder
		local rooms = context.playerRooms
		if order == nil or rooms == nil then
			return verdicts
		end
		local ret = facts.returnableRoomsByState[facts.reachableStates[1]]
		for _, pid in ipairs(order) do
			local room = rooms[pid]
			if room ~= nil and not ret[room] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-10",
					reasonCode = ReasonCodes.PLAYER_TRAPPED,
					message = `joueur {pid} enfermé en {room} : aucun retour vers le camp`,
					context = { roomId = room },
				})
			end
		end
		return verdicts
	end,
}

return INV10
