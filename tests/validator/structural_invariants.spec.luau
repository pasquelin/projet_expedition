--!strict
-- Tests INV-02/05/06/08/09 (doc §52 : 1 positif + 1 négatif chacun, VC-54). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local INV02 = require("@Shared/Validator/Invariants/INV02_Solvability")
local INV05 = require("@Shared/Validator/Invariants/INV05_HeavyLogistics")
local INV06 = require("@Shared/Validator/Invariants/INV06_VerticalBidirectional")
local INV08 = require("@Shared/Validator/Invariants/INV08_Budget")
local INV09 = require("@Shared/Validator/Invariants/INV09_GeometricIntegrity")

local CAP = Traversal.CAP
local WALK, CLIMB, HEAVY, DROP = CAP.WALK, CAP.CLIMB, CAP.HEAVY, CAP.DROP_ONLY
local LIMITS = { maxReachableStates = 128 }
local CTX = { phase = "GENERATION" :: any }

local function factsFor(m): any
	return Facts.buildFacts(m, m.initialState, LIMITS)
end

return function()
	test.suite("INV-02 Solvabilité", function()
		test.case("respecté : objectif vers une salle atteignable", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", WALK, WALK) },
				objectives = {
					{ id = "o1", kind = "REACH_ROOM", priority = "MANDATORY", targetRoomId = "B" },
				},
			})
			check.equal(#INV02.check(m, factsFor(m), CTX), 0)
		end)
		test.case("violé : objectif vers une salle inatteignable", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("ISO") },
				connections = {},
				objectives = {
					{
						id = "o1",
						kind = "REACH_ROOM",
						priority = "MANDATORY",
						targetRoomId = "ISO",
					},
				},
			})
			local v = INV02.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-UNREACHABLE-OBJECTIVE")
		end)
	end)

	test.suite("INV-05 Logistique du lourd", function()
		test.case("respecté : statue dans une salle avec route porteur (escalier)", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B", "TREASURE") },
				connections = { MB.conn("ab", "A", "B", WALK + HEAVY, WALK + HEAVY) },
				loot = { { id = "statue", roomId = "B", class = "HEAVY", value = 2000 } },
			})
			check.equal(#INV05.check(m, factsFor(m), CTX), 0)
		end)
		test.case(
			"violé : statue extractible via puits seulement -> OK ; via échelle seule -> refus",
			function()
				-- B relié au camp seulement par une échelle (CLIMB, jamais le lourd), aucun puits.
				local m = MB.build({
					campRoomId = "A",
					rooms = { MB.room("A", "CAMP"), MB.room("B", "TREASURE") },
					connections = { MB.conn("ab", "A", "B", CLIMB, CLIMB) },
					loot = { { id = "statue", roomId = "B", class = "HEAVY", value = 2000 } },
				})
				local v = INV05.check(m, factsFor(m), CTX)
				check.greater(#v, 0)
				check.equal(v[1].reasonCode, "RC-HEAVY-NO-EXTRACTION")
				check.equal((v[1].context :: any).lootId, "statue")
			end
		)
		test.case("statue extractible UNIQUEMENT via puits -> respecté (VC-27)", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B", "TREASURE") },
				connections = {
					MB.conn("ab", "A", "B", CLIMB, CLIMB), -- joueur monte/descend
					MB.conn("shaft", "B", "A", DROP, 0), -- puits : la statue sort
				},
				loot = { { id = "statue", roomId = "B", class = "HEAVY", value = 2000 } },
			})
			check.equal(#INV05.check(m, factsFor(m), CTX), 0)
		end)
	end)

	test.suite("INV-06 Verticalité bidirectionnelle", function()
		test.case("respecté : échelle symétrique", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", CLIMB, CLIMB) },
			})
			check.equal(#INV06.check(m, factsFor(m), CTX), 0)
		end)
		test.case("violé : échelle à sens unique", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", CLIMB, 0) },
			})
			local v = INV06.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-VERTICAL-ONE-WAY")
		end)
	end)

	test.suite("INV-08 Budget", function()
		test.case("respecté : budget total <= 1.0", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP") },
				connections = {},
				budget = { total = 0.7 },
			})
			check.equal(#INV08.check(m, factsFor(m), CTX), 0)
		end)
		test.case("violé : budget total > 1.0", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP") },
				connections = {},
				budget = { total = 1.5 },
			})
			local v = INV08.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-BUDGET-EXCEEDED")
		end)
	end)

	test.suite("INV-09 Intégrité géométrique", function()
		local m = MB.build({ campRoomId = "A", rooms = { MB.room("A", "CAMP") }, connections = {} })
		test.case("respecté : rapport de placement complet", function()
			local ctx = { phase = "PRE_LAUNCH" :: any, placementReport = { complete = true } }
			check.equal(#INV09.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : rapport de placement incomplet", function()
			local ctx = { phase = "PRE_LAUNCH" :: any, placementReport = { complete = false } }
			local v = INV09.check(m, factsFor(m), ctx)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-PLACEMENT-INCOMPLETE")
		end)
	end)
end
