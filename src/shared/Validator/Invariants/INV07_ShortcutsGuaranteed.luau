--!strict
-- INV-07 Raccourcis garantis (doc §21.1, R-GD-28, VC-36).
-- Interprétation : chaque branche (rooms partageant un branchId) DOIT avoir au moins une salle
-- renvoyable vers le camp dans au moins un état atteignable (un raccourci/retour existe). À affiner
-- si un marqueur de raccourci explicite est ajouté au modèle. Itère listes ORDONNÉES. Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV07: Facts.InvariantModule = {
	id = "INV-07",
	label = "Raccourcis garantis",
	factsUsed = { "returnableRoomsByState", "rooms.branchId" },

	check = function(monument, facts, _context)
		-- branchId -> une salle de cette branche est-elle renvoyable dans un état ?
		local branchHasReturn: { [string]: boolean } = {}
		local branchSeen: { [string]: boolean } = {}
		local branchOrder: { string } = {}

		for _, room in ipairs(monument.rooms) do
			local b = room.branchId
			if b ~= nil then
				if not branchSeen[b] then
					branchSeen[b] = true
					branchOrder[#branchOrder + 1] = b
				end
				for _, code in ipairs(facts.reachableStates) do
					if facts.returnableRoomsByState[code][room.id] then
						branchHasReturn[b] = true
						break
					end
				end
			end
		end

		local verdicts: { InvariantVerdict } = {}
		for _, b in ipairs(branchOrder) do
			if not branchHasReturn[b] then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-07",
					reasonCode = ReasonCodes.NO_SHORTCUT_ON_BRANCH,
					message = `branche {b} sans aucun retour/raccourci vers le camp`,
				})
			end
		end
		return verdicts
	end,
}

return INV07
