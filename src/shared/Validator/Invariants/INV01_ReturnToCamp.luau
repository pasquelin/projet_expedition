--!strict
-- INV-01 Retour au camp (doc §21.1, VC-29/36). Depuis toute salle atteignable et tout état
-- atteignable, il existe un chemin vers le camp : violations = reachable \ returnable (VC-29).
-- La différence itère la liste ORDONNÉE monument.rooms (déterministe, pas de pairs). Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")
local StateCodec = require("@Shared/Validator/StateCodec")

type InvariantVerdict = Types.InvariantVerdict

local INV01: Facts.InvariantModule = {
	id = "INV-01",
	label = "Retour au camp",
	factsUsed = { "reachableRoomsByState", "returnableRoomsByState" },

	check = function(monument, facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, code in ipairs(facts.reachableStates) do
			local reach = facts.reachableRoomsByState[code]
			local ret = facts.returnableRoomsByState[code]
			local stateKey = StateCodec.toKey(StateCodec.decode(code, facts.order), facts.order)
			for _, room in ipairs(monument.rooms) do
				if reach[room.id] and not ret[room.id] then
					table.insert(verdicts, {
						ok = false,
						invariantId = "INV-01",
						reasonCode = ReasonCodes.NO_RETURN_PATH,
						message = `salle {room.id} sans retour vers le camp dans l'état {stateKey}`,
						context = { roomId = room.id, stateKey = stateKey },
					})
				end
			end
		end
		return verdicts
	end,
}

return INV01
