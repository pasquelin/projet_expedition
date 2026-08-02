--!strict
-- Tests Facts.buildFacts (doc cœur §45.1/§47.1, VC-27/35). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local StateCodec = require("@Shared/Validator/StateCodec")
local MB = require("@Tests/support/MonumentBuilder")

local CAP = Traversal.CAP
local LIMITS = { maxReachableStates = 128 }

-- Camp A + salle B. Échelle A<->B (CLIMB, jamais le lourd) + puits B->A (DROP_ONLY).
-- => B est atteignable (climb), renvoyable (climb), extractible (puits) mais PAS portable (heavy).
local function build()
	return MB.build({
		campRoomId = "A",
		rooms = { MB.room("A", "CAMP"), MB.room("B") },
		connections = {
			MB.conn("ab", "A", "B", CAP.CLIMB, CAP.CLIMB),
			MB.conn("sa", "B", "A", CAP.DROP_ONLY, 0),
		},
	})
end

return function()
	test.suite("Facts.buildFacts (§47.1)", function()
		test.case(
			"heavyExtract ⊇ heavyCarry : B extractible par puits mais non portable (VC-27)",
			function()
				local m = build()
				local f = Facts.buildFacts(m, m.initialState, LIMITS) :: any
				check.is_true(f.ok)
				local code = StateCodec.encode(m.initialState, m.mechanismOrder)
				check.truthy(f.heavyExtractRoomsByState[code].B)
				check.falsy(f.heavyCarryRoomsByState[code].B)
			end
		)

		test.case("returnable inclut B (échelle franchissable dans les deux sens)", function()
			local m = build()
			local f = Facts.buildFacts(m, m.initialState, LIMITS) :: any
			local code = StateCodec.encode(m.initialState, m.mechanismOrder)
			check.truthy(f.returnableRoomsByState[code].B)
		end)

		test.case("everReachableRooms est l'union ; métriques cohérentes", function()
			local m = build()
			local f = Facts.buildFacts(m, m.initialState, LIMITS) :: any
			check.truthy(f.everReachableRooms.A)
			check.truthy(f.everReachableRooms.B)
			check.equal(f.metrics.roomCount, 2)
			check.equal(f.metrics.connectionCount, 2)
		end)

		test.case("dépassement propagé -> ok=false RC-STATES-EXCEEDED", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = {
					MB.conn("ab", "A", "B", CAP.WALK, CAP.WALK, "DOOR", {
						CLOSED = { forward = 0, backward = 0 },
						OPEN = { forward = CAP.WALK, backward = CAP.WALK },
					}),
				},
				mechanisms = {
					{
						id = "DOOR",
						roomId = "A",
						scope = "GLOBAL",
						values = { "CLOSED", "OPEN" },
						initial = "CLOSED",
						transitions = { { from = "CLOSED", to = "OPEN" } },
					},
				},
				initialState = { DOOR = "CLOSED" },
			})
			local f = Facts.buildFacts(m, m.initialState, { maxReachableStates = 1 }) :: any
			check.is_false(f.ok)
			check.equal(f.reasonCode, "RC-STATES-EXCEEDED")
		end)
	end)
end
