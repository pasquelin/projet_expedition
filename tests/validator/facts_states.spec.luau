--!strict
-- Tests Facts.exploreStates (doc cœur §52 « Transitions », VC-30/32/33). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local WALK = Traversal.CAP.WALK
local DOOR_OVERRIDES =
	{ CLOSED = { forward = 0, backward = 0 }, OPEN = { forward = WALK, backward = WALK } }
local LIMITS = { maxReachableStates = 128 }

-- Monument : camp A relié à B par une porte DOOR ; DOOR placée dans `doorRoom`.
local function build(doorRoom: string)
	return MB.build({
		campRoomId = "A",
		rooms = { MB.room("A", "CAMP"), MB.room("B") },
		connections = { MB.conn("ab", "A", "B", 0, 0, "DOOR", DOOR_OVERRIDES) },
		mechanisms = {
			{
				id = "DOOR",
				roomId = doorRoom,
				scope = "GLOBAL",
				values = { "CLOSED", "OPEN" },
				initial = "CLOSED",
				transitions = { { from = "CLOSED", to = "OPEN" } },
			},
		},
		initialState = { DOOR = "CLOSED" },
	})
end

return function()
	test.suite("Facts.exploreStates (§46)", function()
		test.case("mécanisme accessible -> transition produite (2 états)", function()
			local m = build("A") -- DOOR dans le camp, actionnable dès le départ
			local r = Facts.exploreStates(m, m.initialState, LIMITS)
			check.is_true(r.ok)
			check.equal(#(r.reachableStates :: any), 2)
		end)

		test.case(
			"VC-30 : mécanisme dans une salle inaccessible -> transition ABSENTE (1 état)",
			function()
				local m = build("B") -- DOOR dans B, mais B inaccessible tant que DOOR est fermée
				local r = Facts.exploreStates(m, m.initialState, LIMITS)
				check.is_true(r.ok)
				check.equal(#(r.reachableStates :: any), 1)
			end
		)

		test.case("déterminisme : deux exécutions -> mêmes états, même ordre", function()
			local m = build("A")
			local r1 = Facts.exploreStates(m, m.initialState, LIMITS)
			local r2 = Facts.exploreStates(m, m.initialState, LIMITS)
			check.array.equal(r1.reachableStates :: any, r2.reachableStates :: any)
		end)

		test.case("dépassement -> RC-STATES-EXCEEDED", function()
			local m = build("A")
			local r = Facts.exploreStates(m, m.initialState, { maxReachableStates = 1 })
			check.is_false(r.ok)
			check.equal(r.reasonCode, "RC-STATES-EXCEEDED")
		end)
	end)
end
