--!strict
-- INV-16 Lourd en transport (doc §21.2, §21.3 : actif en COLLAPSE, VC-36). L'événement ne supprime
-- pas l'unique route porteur du trajet en cours, SAUF si une soupape DROP_ONLY reste accessible
-- depuis la position du porteur. => salle du porteur ∈ heavyCarry OU heavyExtract (état courant). Zone PURE.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local ReasonCodes = require("@Shared/Validator/ReasonCodes")

type InvariantVerdict = Types.InvariantVerdict

local INV16: Facts.InvariantModule = {
	id = "INV-16",
	label = "Lourd en transport",
	factsUsed = { "heavyCarryRoomsByState", "heavyExtractRoomsByState", "carriedHeavyLoot" },

	check = function(_monument, facts, context)
		local verdicts: { InvariantVerdict } = {}
		local carriedList = context.carriedHeavyLoot
		local playerRooms = context.playerRooms
		if carriedList == nil or playerRooms == nil then
			return verdicts
		end
		local code = facts.reachableStates[1]
		local carry = facts.heavyCarryRoomsByState[code]
		local extract = facts.heavyExtractRoomsByState[code]
		for _, c in ipairs(carriedList) do
			local room = playerRooms[c.carrierId]
			-- Route porteur vers le camp OU soupape (puits) accessible depuis la position du porteur.
			if room ~= nil and not (carry[room] or extract[room]) then
				table.insert(verdicts, {
					ok = false,
					invariantId = "INV-16",
					reasonCode = ReasonCodes.CARRIER_STRANDED,
					message = `porteur de {c.lootId} bloqué en {room} : ni route porteur ni soupape`,
					context = { lootId = c.lootId, roomId = room },
				})
			end
		end
		return verdicts
	end,
}

return INV16
