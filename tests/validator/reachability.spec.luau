--!strict
-- Tests Reachability (doc cœur §52 « Accessibilité »). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Reachability = require("@Shared/Validator/Reachability")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local CAP = Traversal.CAP
local WALK = CAP.WALK

return function()
	test.suite("Reachability (§45)", function()
		test.case("chemin simple : forwardFrom atteint toute la chaîne", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B"), MB.room("C") },
				connections = {
					MB.conn("ab", "A", "B", WALK, WALK),
					MB.conn("bc", "B", "C", WALK, WALK),
				},
			})
			local r = Reachability.forwardFrom(m, {}, "A", Traversal.canTraverseNormally)
			check.truthy(r.A)
			check.truthy(r.B)
			check.truthy(r.C)
		end)

		test.case("salle atteignable sans retour possible", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", WALK, 0) }, -- aller walk, retour 0
			})
			local reach = Reachability.forwardFrom(m, {}, "A", Traversal.canTraverseNormally)
			local ret = Reachability.backwardTo(m, {}, "A", Traversal.canTraverseNormally)
			check.truthy(reach.B) -- atteignable
			check.falsy(ret.B) -- mais aucun retour
		end)

		test.case("salle isolée absente des parcours", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B"), MB.room("ISO") },
				connections = { MB.conn("ab", "A", "B", WALK, WALK) },
			})
			local reach = Reachability.forwardFrom(m, {}, "A", Traversal.canTraverseNormally)
			check.falsy(reach.ISO)
		end)

		test.case(
			"le parcours arrière ne remonte jamais un puits (joueur), mais l'objet sort",
			function()
				local m = MB.build({
					campRoomId = "A",
					rooms = { MB.room("A", "CAMP"), MB.room("S") },
					connections = { MB.conn("sa", "S", "A", CAP.DROP_ONLY, 0) }, -- S->A objet lâché seul
				})
				local extract = Reachability.backwardTo(m, {}, "A", Traversal.canMoveHeavyObject)
				local ret = Reachability.backwardTo(m, {}, "A", Traversal.canTraverseNormally)
				check.truthy(extract.S) -- l'objet peut sortir S -> A
				check.falsy(ret.S) -- le joueur ne remonte pas le puits
			end
		)
	end)
end
