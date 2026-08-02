--!strict
-- PROJET EXPEDITION — Inventaire (sac) : ramassage/dépôt, comptabilité poids (doc §4.3).
-- HEAVY n'entre JAMAIS dans le sac (R-GD-14) — géré par CarryService, pas ici. Pur, zéro Roblox.
local Types = require("@Shared/Types/P0Types")
local ChargeTiers = require("@Shared/Declarations/ChargeTiers")

type Bag = Types.Bag
type Item = Types.Item

local InventoryCore = {}

function InventoryCore.totalWeight(bag: Bag): number
	local total = 0
	for _, item in ipairs(bag.items) do
		total += item.weight
	end
	return total
end

-- Refuse le ramassage si le poids résultant dépasse la capacité (ratio > 1.0, R-GD-10).
function InventoryCore.tryPickup(bag: Bag, item: Item, capacity: number): (boolean, Bag, string?)
	if InventoryCore.totalWeight(bag) + item.weight > capacity then
		return false, bag, "OVERWEIGHT"
	end
	local items = table.clone(bag.items)
	table.insert(items, item)
	return true, { items = items }, nil
end

function InventoryCore.drop(bag: Bag, itemId: string): (Bag, Item?)
	local items = {}
	local dropped: Item? = nil
	for _, item in ipairs(bag.items) do
		if dropped == nil and item.id == itemId then
			dropped = item
		else
			table.insert(items, item)
		end
	end
	return { items = items }, dropped
end

InventoryCore.defaultCapacity = ChargeTiers.capacityBase

return InventoryCore
