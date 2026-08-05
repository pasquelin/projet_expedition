--!strict
-- Tests des cœurs de fin de partie (CORE §1.4) et de budget de vies (§2.2). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local MatchEndCore = require("@Shared/Core/MatchEndCore")
local LivesCore = require("@Shared/Core/LivesCore")
local MatchIssue = require("@Shared/Declarations/MatchIssue")

-- Raccourci : construit un jeu de comptes avec des défauts « partie en cours ».
local function counts(o): any
	return {
		players = o.players or 0,
		alive = o.alive or 0,
		downed = o.downed or 0,
		aliveAtExit = o.aliveAtExit or 0,
		chronoLeft = o.chronoLeft or 600,
	}
end

return function()
	test.suite("MatchEndCore.resolve — 3 issues (§1.4)", function()
		test.case("aucun joueur -> nil (pas de partie)", function()
			check.is_true(MatchEndCore.resolve(counts({ players = 0 })) == nil)
		end)
		test.case("tous les vivants au portail, aucun blessé -> EXTRACTION", function()
			local r = MatchEndCore.resolve(counts({ players = 3, alive = 3, aliveAtExit = 3 }))
			check.equal(r, MatchIssue.EXTRACTION)
		end)
		test.case("pas tous au portail -> partie continue (nil)", function()
			check.is_true(
				MatchEndCore.resolve(counts({ players = 3, alive = 3, aliveAtExit = 2 })) == nil
			)
		end)
		test.case("un blessé (DOWNED) bloque l'extraction, même tous au portail", function()
			check.is_true(
				MatchEndCore.resolve(
					counts({ players = 3, alive = 2, downed = 1, aliveAtExit = 2 })
				) == nil
			)
		end)
		test.case("plus aucun actif (ni alive ni downed) -> WIPE", function()
			local r = MatchEndCore.resolve(counts({ players = 3, alive = 0, downed = 0 }))
			check.equal(r, MatchIssue.WIPE)
		end)
		test.case("chrono écoulé, encore des vivants pas au portail -> TIMEOUT", function()
			local r = MatchEndCore.resolve(
				counts({ players = 2, alive = 2, aliveAtExit = 0, chronoLeft = 0 })
			)
			check.equal(r, MatchIssue.TIMEOUT)
		end)
		test.case("extraction PRIME sur le chrono (au portail à t=0)", function()
			local r = MatchEndCore.resolve(
				counts({ players = 2, alive = 2, aliveAtExit = 2, chronoLeft = 0 })
			)
			check.equal(r, MatchIssue.EXTRACTION)
		end)
	end)

	test.suite("MatchIssue.countsScore (§1.4)", function()
		test.case("seule l'extraction fait compter le butin", function()
			check.is_true(MatchIssue.countsScore(MatchIssue.EXTRACTION))
			check.is_false(MatchIssue.countsScore(MatchIssue.WIPE))
			check.is_false(MatchIssue.countsScore(MatchIssue.TIMEOUT))
		end)
	end)

	test.suite("LivesCore.onDeath — budget de vies (§2.2)", function()
		test.case("il reste des vies -> respawn, une de moins", function()
			local r = LivesCore.onDeath(3)
			check.is_true(r.respawn)
			check.equal(r.livesLeft, 2)
		end)
		test.case("dernière vie -> respawn, 0 restante", function()
			local r = LivesCore.onDeath(1)
			check.is_true(r.respawn)
			check.equal(r.livesLeft, 0)
		end)
		test.case("plus de vie -> spectateur", function()
			local r = LivesCore.onDeath(0)
			check.is_false(r.respawn)
			check.equal(r.livesLeft, 0)
		end)
	end)
end
