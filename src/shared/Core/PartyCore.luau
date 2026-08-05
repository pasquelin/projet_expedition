--!strict
-- PROJET EXPEDITION — PartyCore : règles pures de membership d'équipe (brique 3, design §4). PUR,
-- déterministe, sans API Roblox. Listes de userId ORDONNÉES (déterminisme zone pure) ; opérations
-- IMMUABLES (renvoient une copie). Le carnet cross-serveur (Party, MemoryStore) s'appuie dessus ; ici, que
-- les invariants (cap 4, pas de doublon).
local PartyCore = {}

local MAX = 4
PartyCore.MAX = MAX

function PartyCore.contains(members: { number }, userId: number): boolean
	for _, id in ipairs(members) do
		if id == userId then
			return true
		end
	end
	return false
end

-- Peut rejoindre si l'équipe n'est pas pleine ET que le joueur n'y est pas déjà.
function PartyCore.canJoin(members: { number }, userId: number): boolean
	return #members < MAX and not PartyCore.contains(members, userId)
end

-- Copie + ajout en fin (déterministe). No-op si déjà membre ou équipe pleine.
function PartyCore.add(members: { number }, userId: number): { number }
	local out: { number } = table.clone(members)
	if PartyCore.canJoin(members, userId) then
		out[#out + 1] = userId
	end
	return out
end

-- Copie sans `userId` (ordre préservé). No-op si absent.
function PartyCore.remove(members: { number }, userId: number): { number }
	local out: { number } = {}
	for _, id in ipairs(members) do
		if id ~= userId then
			out[#out + 1] = id
		end
	end
	return out
end

return PartyCore
