--!strict
-- INV-11 Aucun joueur supprimé (doc §21.2, VC-36). Aucun joueur ne se trouve dans une salle
-- supprimée / rendue inaccessible : sa salle doit rester atteignable dans l'état courant. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV11: Facts.InvariantModule = {
	id = "INV-11",
	label = "Aucun joueur supprimé",
	factsUsed = { "reachableRoomsByState", "playerRooms" },

	check = function(_monument, facts, context)
		local verdicts: { InvariantVerdict } = {}
		local order = context.playerOrder
		local rooms = context.playerRooms
		if order == nil or rooms == nil then
			return verdicts
		end
		local reach = facts.reachableRoomsByState[facts.reachableStates[1]]
		for _, pid in ipairs(order) do
			local room = rooms[pid]
			if room ~= nil and not reach[room] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-11",
					reasonCode = ReasonCodes.PLAYER_IN_DELETED_ROOM,
					message = `joueur {pid} dans une salle supprimée / inaccessible : {room}`,
					context = { roomId = room },
				})
			end
		end
		return verdicts
	end,
}

return INV11
