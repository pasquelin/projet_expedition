--!strict
-- INV-15 Lourd découvert, non déplacé (doc §21.2, §47.3 : suspendu en COLLAPSE, VC-43). Pour un
-- HEAVY découvert mais non porté, le moyen de restaurer une route porteur reste disponible
-- (everHeavyExtractRooms). Zone PURE.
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

local INV15: Facts.InvariantModule = {
	id = "INV-15",
	label = "Lourd découvert non déplacé",
	factsUsed = { "everHeavyExtractRooms", "discoveredHeavyLoot", "carriedHeavyLoot" },

	check = function(monument, facts, context)
		local discovered = toSet(context.discoveredHeavyLoot)
		local carried: { [string]: boolean } = {}
		if context.carriedHeavyLoot ~= nil then
			for _, c in ipairs(context.carriedHeavyLoot) do
				carried[c.lootId] = true
			end
		end

		local verdicts: { InvariantVerdict } = {}
		for _, item in ipairs(monument.loot) do
			if item.class == "HEAVY" and discovered[item.id] and not carried[item.id] then
				if not facts.everHeavyExtractRooms[item.roomId] then
					table.insert(verdicts, {
						ok = false,
						invariantId = "INV-15",
						reasonCode = ReasonCodes.HEAVY_ROUTE_DESTROYED,
						message = `lourd découvert {item.id} : impossible de restaurer une route porteur`,
						context = { lootId = item.id, roomId = item.roomId },
					})
				end
			end
		end
		return verdicts
	end,
}

return INV15
