--!strict
-- INV-03 Absence d'état mort (doc §21.1, VC-36).
-- Interprétation : un état atteignable TERMINAL (aucun mécanisme actionnable) depuis lequel une salle
-- atteignable ne peut pas revenir au camp est un « état mort » (on s'y est enfermé sans recours).
-- À affiner si le doc précise la sémantique. Itère listes ORDONNÉES -> déterministe. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")
local StateCodec = require("@Shared/Validator/StateCodec")

type InvariantVerdict = Types.InvariantVerdict

local INV03: Facts.InvariantModule = {
	id = "INV-03",
	label = "Absence d'état mort",
	factsUsed = { "reachableStates", "actionableMechanismsByState", "returnableRoomsByState" },

	check = function(monument, facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, code in ipairs(facts.reachableStates) do
			-- Terminal = aucune transition possible depuis cet état.
			if #facts.actionableMechanismsByState[code] == 0 then
				local reach = facts.reachableRoomsByState[code]
				local ret = facts.returnableRoomsByState[code]
				for _, room in ipairs(monument.rooms) do
					if reach[room.id] and not ret[room.id] then
						local stateKey =
							StateCodec.toKey(StateCodec.decode(code, facts.order), facts.order)
						table.insert(verdicts, {
							ok = false,
							invariantId = "INV-03",
							reasonCode = ReasonCodes.DEAD_STATE,
							message = `état terminal mort : {room.id} enfermée dans {stateKey}`,
							context = { roomId = room.id, stateKey = stateKey },
						})
					end
				end
			end
		end
		return verdicts
	end,
}

return INV03
