--!strict
-- PROJET EXPEDITION — Kits de réanimation (doc §4.5). 2 kits, non rechargeables (R-GD-17) ;
-- auto-relève plus longue que sur un équipier (R-GD-48). Pur, zéro Roblox.
local KIT_COUNT = 2 -- [À CALIBRER] (R-GD-17)
local CHANNEL_ALLY = 4 -- secondes [À CALIBRER]
local CHANNEL_SELF = 10 -- nettement plus long (R-GD-48)

local ReviveCore = {}
ReviveCore.KIT_COUNT = KIT_COUNT
ReviveCore.CHANNEL_ALLY = CHANNEL_ALLY -- durée de relève d'un allié (prompt maintenu)
ReviveCore.CHANNEL_SELF = CHANNEL_SELF -- auto-relève, nettement plus longue (R-GD-48)

function ReviveCore.beginRevive(kits: number, mode: "SELF" | "ALLY"): (boolean, number)
	if kits <= 0 then
		return false, 0
	end
	return true, if mode == "SELF" then CHANNEL_SELF else CHANNEL_ALLY
end

function ReviveCore.consumeKit(kits: number): number
	return math.max(0, kits - 1)
end

return ReviveCore
