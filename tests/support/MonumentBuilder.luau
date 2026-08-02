--!strict
-- Support de test (PAS un .spec) : construit un Monument avec ses index dérivés à partir de listes
-- simples, pour alimenter Reachability / Facts / les invariants.
local StateCodec = require("@Shared/Validator/StateCodec")

local M = {}

-- Connexion : masques par sens + éventuel mécanisme/overrides.
function M.conn(id, from, to, forwardBase, backwardBase, mechanismId, stateOverrides)
	return {
		id = id,
		fromRoomId = from,
		toRoomId = to,
		baseProfile = "DOOR_M",
		mechanismId = mechanismId,
		properties = {
			forwardBase = forwardBase,
			backwardBase = backwardBase,
			stateOverrides = stateOverrides,
		},
	}
end

function M.room(id, fn, depth, branchId)
	return { id = id, fn = fn or "TRAVERSAL", depth = depth or 0, branchId = branchId }
end

-- spec = { campRoomId, rooms, connections, mechanisms?, loot?, objectives?, initialState?, budget? }
function M.build(spec)
	local rooms = spec.rooms
	local connections = spec.connections
	local mechanisms = spec.mechanisms or {}

	local roomIndex = {}
	local connectionIndex = {}
	local connectionsByRoom = {}
	for i, r in ipairs(rooms) do
		roomIndex[r.id] = i
		connectionsByRoom[r.id] = {}
	end
	for i, c in ipairs(connections) do
		connectionIndex[c.id] = i
		table.insert(connectionsByRoom[c.fromRoomId], c.id)
		table.insert(connectionsByRoom[c.toRoomId], c.id)
	end

	return {
		monumentId = "test",
		mapVersion = 1,
		schemaVersion = 1,
		campRoomId = spec.campRoomId,
		rooms = rooms,
		connections = connections,
		mechanisms = mechanisms,
		loot = spec.loot or {},
		objectives = spec.objectives or {},
		roomIndex = roomIndex,
		connectionIndex = connectionIndex,
		connectionsByRoom = connectionsByRoom,
		mechanismOrder = StateCodec.build(mechanisms),
		initialState = spec.initialState or {},
		budget = spec.budget,
	}
end

return M
