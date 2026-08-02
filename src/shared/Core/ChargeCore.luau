--!strict
-- PROJET EXPEDITION — Charge : poids -> palier + modificateurs (doc §4.2). Pur, testable, zéro Roblox.
local Types = require("@Shared/Types/GameTypes")
local ChargeTiers = require("@Shared/Declarations/ChargeTiers")

type ChargeInfo = Types.ChargeInfo

local ChargeCore = {}

function ChargeCore.tierOf(weight: number, capacity: number): ChargeInfo
	local ratio = if capacity > 0 then weight / capacity else math.huge
	for i, t in ipairs(ChargeTiers.tiers) do
		if ratio <= t.maxRatio then
			return {
				tier = i - 1,
				ratio = ratio,
				walkMul = t.walkMul,
				sprintAllowed = t.sprintAllowed,
				climbAllowed = t.climbAllowed,
				pickupAllowed = true,
			}
		end
	end
	-- Surcharge (> dernier palier) : ramassage refusé (R-GD).
	local last = ChargeTiers.tiers[#ChargeTiers.tiers]
	return {
		tier = #ChargeTiers.tiers,
		ratio = ratio,
		walkMul = last.walkMul,
		sprintAllowed = false,
		climbAllowed = false,
		pickupAllowed = false,
	}
end

return ChargeCore
