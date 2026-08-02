--!strict
-- INV-05 Logistique du lourd (doc §21.1, R-EN-07, VC-36). Tout objet HEAVY possède, dans AU MOINS
-- un état atteignable, une route porteur (ou puits) vers le camp -> everHeavyExtractRooms.
-- Zone PURE. Scénarios §52 : statue extractible seulement après ascenseur / seulement via puits.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV05: Facts.InvariantModule = {
	id = "INV-05",
	label = "Logistique du lourd",
	factsUsed = { "everHeavyExtractRooms" },

	check = function(monument, facts, _context)
		local verdicts: { InvariantVerdict } = {}
		for _, item in ipairs(monument.loot) do
			if item.class == "HEAVY" and not facts.everHeavyExtractRooms[item.roomId] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-05",
					reasonCode = ReasonCodes.HEAVY_NO_EXTRACTION,
					message = `objet lourd {item.id} (salle {item.roomId}) sans route d'extraction dans aucun état`,
					context = { lootId = item.id, roomId = item.roomId },
				})
			end
		end
		return verdicts
	end,
}

return INV05
