--!strict
-- INV-12 Objectif préservé (doc §21.2, §47.3, VC-42). Tout objectif obligatoire en cours reste
-- réalisable. En COLLAPSE, restreint aux objectifs MANDATORY (VC-42 ; la restriction est ici, la
-- politique ne pouvant pas filtrer par priorité). Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict
type Objective = Types.Objective

local function achievable(
	obj: Objective,
	monument: Types.Monument,
	facts: Facts.ValidationFacts
): boolean
	if obj.kind == "REACH_ROOM" and obj.targetRoomId ~= nil then
		return facts.everReachableRooms[obj.targetRoomId] == true
	elseif obj.kind == "EXTRACT_LOOT" and obj.targetLootId ~= nil then
		for _, item in ipairs(monument.loot) do
			if item.id == obj.targetLootId then
				if item.class == "HEAVY" then
					return facts.everHeavyExtractRooms[item.roomId] == true
				end
				return facts.everReachableRooms[item.roomId] == true
			end
		end
		return false
	elseif obj.kind == "ACTIVATE_MECHANISM" and obj.targetMechanismId ~= nil then
		for _, code in ipairs(facts.reachableStates) do
			for _, mid in ipairs(facts.actionableMechanismsByState[code]) do
				if mid == obj.targetMechanismId then
					return true
				end
			end
		end
		return false
	end
	return true
end

local INV12: Facts.InvariantModule = {
	id = "INV-12",
	label = "Objectif préservé",
	factsUsed = { "everReachableRooms", "everHeavyExtractRooms", "activeObjectives" },

	check = function(monument, facts, context)
		local verdicts: { InvariantVerdict } = {}
		local active = context.activeObjectives
		if active == nil then
			return verdicts
		end
		for _, objId in ipairs(active) do
			for _, obj in ipairs(monument.objectives) do
				if obj.id == objId then
					local skip = context.phase == "COLLAPSE" and obj.priority ~= "MANDATORY"
					if not skip and not achievable(obj, monument, facts) then
						table.insert(verdicts, {
							ok = false,
							invariantId = "INV-12",
							reasonCode = ReasonCodes.UNREACHABLE_OBJECTIVE,
							message = `objectif en cours {obj.id} n'est plus réalisable`,
							context = { roomId = obj.targetRoomId, lootId = obj.targetLootId },
						})
					end
					break
				end
			end
		end
		return verdicts
	end,
}

return INV12
