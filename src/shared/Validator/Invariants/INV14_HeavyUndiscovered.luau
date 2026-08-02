--!strict
-- INV-14 Lourd non découvert (doc §21.2, §47.3 : suspendu en COLLAPSE, VC-43). Pour tout objet HEAVY
-- NON encore découvert, il continue d'exister au moins un état futur atteignable offrant une route
-- porteur (everHeavyExtractRooms). §52 : dernière route future supprimée -> refus. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local function toSet(list: { string }?): { [string]: boolean }
	local s: { [string]: boolean } = {}
	if list ~= nil then
		for _, x in ipairs(list) do
			s[x] = true
		end
	end
	return s
end

local INV14: Facts.InvariantModule = {
	id = "INV-14",
	label = "Lourd non découvert",
	factsUsed = { "everHeavyExtractRooms", "discoveredHeavyLoot" },

	check = function(monument, facts, context)
		local discovered = toSet(context.discoveredHeavyLoot)
		local verdicts: { InvariantVerdict } = {}
		for _, item in ipairs(monument.loot) do
			if item.class == "HEAVY" and not discovered[item.id] then
				if not facts.everHeavyExtractRooms[item.roomId] then
					table.insert(verdicts, {
						ok = false,
						invariantId = "INV-14",
						reasonCode = ReasonCodes.HEAVY_ROUTE_DESTROYED,
						message = `lourd non découvert {item.id} : plus aucune route porteur future`,
						context = { lootId = item.id, roomId = item.roomId },
					})
				end
			end
		end
		return verdicts
	end,
}

return INV14
