--!strict
-- INV-02 Solvabilité (doc §21.1, VC-36). Chaque objectif est réalisable par une succession d'états
-- valides : salle atteignable (union), mécanisme actionnable dans un état, ou lourd extractible.
-- Itère des listes ORDONNÉES (objectives, reachableStates, loot) -> déterministe. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV02: Facts.InvariantModule = {
	id = "INV-02",
	label = "Solvabilité",
	factsUsed = { "everReachableRooms", "everHeavyExtractRooms", "actionableMechanismsByState" },

	check = function(monument, facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, obj in ipairs(monument.objectives) do
			local satisfiable = false

			if obj.kind == "REACH_ROOM" and obj.targetRoomId ~= nil then
				satisfiable = facts.everReachableRooms[obj.targetRoomId] == true
			elseif obj.kind == "ACTIVATE_MECHANISM" and obj.targetMechanismId ~= nil then
				for _, code in ipairs(facts.reachableStates) do
					for _, mid in ipairs(facts.actionableMechanismsByState[code]) do
						if mid == obj.targetMechanismId then
							satisfiable = true
							break
						end
					end
					if satisfiable then
						break
					end
				end
			elseif obj.kind == "EXTRACT_LOOT" and obj.targetLootId ~= nil then
				for _, item in ipairs(monument.loot) do
					if item.id == obj.targetLootId then
						if item.class == "HEAVY" then
							satisfiable = facts.everHeavyExtractRooms[item.roomId] == true
						else
							satisfiable = facts.everReachableRooms[item.roomId] == true
						end
						break
					end
				end
			end

			if not satisfiable then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-02",
					reasonCode = ReasonCodes.UNREACHABLE_OBJECTIVE,
					message = `objectif {obj.id} non réalisable dans aucun état atteignable`,
					context = { roomId = obj.targetRoomId, lootId = obj.targetLootId },
				})
			end
		end
		return verdicts
	end,
}

return INV02
