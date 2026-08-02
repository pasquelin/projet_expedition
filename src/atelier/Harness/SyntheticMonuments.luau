--!strict
-- PROJET EXPEDITION — Générateur de monuments synthétiques déterministes pour le harnais (V13).
-- Valides par construction (topologie en étoile, arêtes symétriques WALK+HEAVY) afin de prouver le
-- validateur à grande échelle (VC-55) EN ATTENDANT le vrai générateur (Spec 4). PRNG LCG pur (pas de
-- Random Roblox sous Lune, pas de math.random). Zone PURE (atelier).
local Types = require("@Shared/Types/Validator")
local StateCodec = require("@Shared/Validator/StateCodec")
local TraversalTable = require("@Shared/Declarations/TraversalTable")

type Monument = Types.Monument

local WALK_HEAVY = TraversalTable.CAP.WALK + TraversalTable.CAP.HEAVY

local SyntheticMonuments = {}

-- LCG (MINSTD) déterministe : mêmes seeds -> mêmes monuments (R-RBX-01).
local function lcg(seed: number)
	local s = seed % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return function(): number
		s = (s * 16807) % 2147483647
		return s
	end
end

function SyntheticMonuments.generate(seed: number): Monument
	local rand = lcg(seed)
	local roomCount = 3 + (rand() % 6) -- 3..8 salles autour du camp

	local rooms = { { id = "CAMP", fn = "CAMP" :: any, depth = 0 } }
	local connections = {}
	for i = 1, roomCount do
		local id = "R" .. i
		rooms[#rooms + 1] = { id = id, fn = "TRAVERSAL" :: any, depth = 1 }
		-- Arête symétrique WALK+HEAVY camp <-> salle : tout est renvoyable et le lourd extractible.
		connections[#connections + 1] = {
			id = "c" .. i,
			fromRoomId = "CAMP",
			toRoomId = id,
			baseProfile = "DOOR_M" :: any,
			properties = { forwardBase = WALK_HEAVY, backwardBase = WALK_HEAVY },
		}
	end

	-- Un objet HEAVY dans R1 (relié au camp en WALK+HEAVY -> route porteur garantie).
	local loot = { { id = "h1", roomId = "R1", class = "HEAVY" :: any, value = 2000 } }

	-- Parfois un mécanisme réversible (variété d'états) qui ne bloque rien.
	local mechanisms = {}
	local initialState: { [string]: string } = {}
	if rand() % 2 == 0 then
		mechanisms[1] = {
			id = "M",
			roomId = "CAMP",
			scope = "GLOBAL" :: any,
			values = { "OFF", "ON" },
			initial = "OFF",
			transitions = { { from = "OFF", to = "ON" }, { from = "ON", to = "OFF" } },
		}
		initialState.M = "OFF"
	end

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
		monumentId = "synth-" .. seed,
		mapVersion = 1,
		schemaVersion = 1,
		campRoomId = "CAMP",
		rooms = rooms,
		connections = connections,
		mechanisms = mechanisms,
		loot = loot,
		objectives = {},
		roomIndex = roomIndex,
		connectionIndex = connectionIndex,
		connectionsByRoom = connectionsByRoom,
		mechanismOrder = StateCodec.build(mechanisms),
		initialState = initialState,
	} :: any
end

return SyntheticMonuments
