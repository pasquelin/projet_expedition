--!strict
-- Tests du cœur pur de routage d'équipe (brique 3, design §6/§9). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local PartyRouteCore = require("@Shared/Core/PartyRouteCore")

return function()
	test.suite("PartyRouteCore (brique 3 §6)", function()
		test.case("solo (hors équipe) -> GO_SOLO, quel que soit le reste", function()
			check.equal(PartyRouteCore.decide(false, "NONE", true), "GO_SOLO")
			check.equal(PartyRouteCore.decide(false, "PREPARATION", false), "GO_SOLO")
			check.equal(PartyRouteCore.decide(false, "EXPEDITION", true), "GO_SOLO")
		end)

		test.case("équipe sans partie en cours -> GO_REFERENT", function()
			check.equal(PartyRouteCore.decide(true, "NONE", false), "GO_REFERENT")
			check.equal(PartyRouteCore.decide(true, "NONE", true), "GO_REFERENT")
		end)

		test.case(
			"équipe en préparation : même map -> JOIN_PREP ; autre -> POPUP_JOIN_OR_LEAVE",
			function()
				check.equal(PartyRouteCore.decide(true, "PREPARATION", true), "JOIN_PREP")
				check.equal(
					PartyRouteCore.decide(true, "PREPARATION", false),
					"POPUP_JOIN_OR_LEAVE"
				)
			end
		)

		test.case(
			"équipe en expédition : POPUP_LEAVE_OR_CANCEL, même map OU autre (on ne rejoint jamais en cours)",
			function()
				check.equal(
					PartyRouteCore.decide(true, "EXPEDITION", true),
					"POPUP_LEAVE_OR_CANCEL"
				)
				check.equal(
					PartyRouteCore.decide(true, "EXPEDITION", false),
					"POPUP_LEAVE_OR_CANCEL"
				)
			end
		)
	end)
end
