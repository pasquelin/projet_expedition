--!strict
-- Tests du cœur de fin de partie (§3.2, R-GD-16/45). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local MatchEndCore = require("@Shared/Core/MatchEndCore")

return function()
	test.suite("MatchEndCore (§3.2)", function()
		test.case("liste vide -> partie non terminée", function()
			check.is_false(MatchEndCore.allResolved({}))
		end)
		test.case("un ALIVE restant -> non terminée", function()
			check.is_false(MatchEndCore.allResolved({ "SPECTATING", "ALIVE" }))
		end)
		test.case("un DOWNED restant -> non terminée", function()
			check.is_false(MatchEndCore.allResolved({ "DOWNED", "DEAD" }))
		end)
		test.case("tous résolus (DEAD/SPECTATING) -> terminée", function()
			check.is_true(MatchEndCore.allResolved({ "SPECTATING", "DEAD", "SPECTATING" }))
		end)
		test.case("solo sorti -> terminée", function()
			check.is_true(MatchEndCore.allResolved({ "SPECTATING" }))
		end)
	end)

	test.suite("MatchEndCore.isResolved (§3.2)", function()
		test.case("ALIVE / DOWNED -> non résolu (joueur actif)", function()
			check.is_false(MatchEndCore.isResolved("ALIVE"))
			check.is_false(MatchEndCore.isResolved("DOWNED"))
		end)
		test.case("SPECTATING / DEAD / SPECTATING -> résolu (joueur sorti)", function()
			check.is_true(MatchEndCore.isResolved("SPECTATING"))
			check.is_true(MatchEndCore.isResolved("DEAD"))
			check.is_true(MatchEndCore.isResolved("SPECTATING"))
		end)
	end)
end
