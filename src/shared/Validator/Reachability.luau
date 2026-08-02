--!strict
-- PROJET EXPEDITION — Parcours d'accessibilité avant/arrière (doc cœur §45, VC-28/29).
-- Le parcours ARRIÈRE ne retourne PAS les arêtes : il demande, pour chaque voisin, le sens qui MÈNE
-- à la salle courante. C'est ce qui fait qu'un puits apparaît dans heavyExtract mais jamais dans
-- returnable. Zone PURE : aucun game/workspace/Instance/pairs ; file consommée par index (VC-33).
local Types = require("@Shared/Types/Validator")
local Traversal = require("@Shared/Validator/Traversal")

type Monument = Types.Monument
type GlobalState = Types.GlobalState
type RoomId = Types.RoomId
type RoomSet = Types.RoomSet
type TraversalMask = Types.TraversalMask
type Direction = Traversal.TraversalDirection
type Predicate = (mask: TraversalMask) -> boolean

local Reachability = {}

-- Parcours AVANT depuis originId : on regarde le sens qui QUITTE la salle courante.
function Reachability.forwardFrom(
	monument: Monument,
	state: GlobalState,
	originId: RoomId,
	predicate: Predicate
): RoomSet
	local visited: RoomSet = { [originId] = true }
	local queue = { originId }
	local head = 1

	while head <= #queue do
		local roomId = queue[head]
		head += 1
		for _, cid in ipairs(monument.connectionsByRoom[roomId]) do
			local c = monument.connections[monument.connectionIndex[cid]]
			local neighbourId: RoomId
			local direction: Direction
			if c.fromRoomId == roomId then
				neighbourId, direction = c.toRoomId, "FORWARD"
			else
				neighbourId, direction = c.fromRoomId, "BACKWARD"
			end
			if
				not visited[neighbourId]
				and predicate(Traversal.resolveCapabilities(c, state, direction))
			then
				visited[neighbourId] = true
				queue[#queue + 1] = neighbourId
			end
		end
	end

	return visited
end

-- Parcours ARRIÈRE vers targetId : on cherche le sens qui MÈNE à la salle courante (VC-28).
function Reachability.backwardTo(
	monument: Monument,
	state: GlobalState,
	targetId: RoomId,
	predicate: Predicate
): RoomSet
	local visited: RoomSet = { [targetId] = true }
	local queue = { targetId }
	local head = 1

	while head <= #queue do
		local roomId = queue[head]
		head += 1
		for _, cid in ipairs(monument.connectionsByRoom[roomId]) do
			local c = monument.connections[monument.connectionIndex[cid]]
			local predecessorId: RoomId
			local direction: Direction
			if c.toRoomId == roomId then
				predecessorId, direction = c.fromRoomId, "FORWARD"
			else
				predecessorId, direction = c.toRoomId, "BACKWARD"
			end
			if
				not visited[predecessorId]
				and predicate(Traversal.resolveCapabilities(c, state, direction))
			then
				visited[predecessorId] = true
				queue[#queue + 1] = predecessorId
			end
		end
	end

	return visited
end

return Reachability
