--!strict
-- Tests INV-01 (doc §52 : 1 positif + 1 négatif, VC-54). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local INV01 = require("@Shared/Validator/Invariants/INV01_ReturnToCamp")
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local WALK = Traversal.CAP.WALK
local LIMITS = { maxReachableStates = 128 }
local CTX = { phase = "GENERATION" :: any }

local function factsFor(m): any
	return Facts.buildFacts(m, m.initialState, LIMITS)
end

return function()
	test.suite("INV-01 Retour au camp", function()
		test.case("respecté : aucune violation quand tout est renvoyable", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", WALK, WALK) },
			})
			local v = INV01.check(m, factsFor(m), CTX)
			check.equal(#v, 0)
		end)

		test.case(
			"violé : salle atteignable sans retour -> verdict INV-01 avec état fautif",
			function()
				local m = MB.build({
					campRoomId = "A",
					rooms = { MB.room("A", "CAMP"), MB.room("B") },
					connections = { MB.conn("ab", "A", "B", WALK, 0) }, -- aller walk, aucun retour
				})
				local v = INV01.check(m, factsFor(m), CTX)
				check.greater(#v, 0)
				check.equal(v[1].invariantId, "INV-01")
				check.equal(v[1].reasonCode, "RC-NO-RETURN-PATH")
				check.equal((v[1].context :: any).roomId, "B")
				check.not_nil((v[1].context :: any).stateKey)
			end
		)
	end)
end
