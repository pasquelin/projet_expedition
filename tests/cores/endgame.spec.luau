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
		inMap = o.inMap or 0,
		exitedAlive = o.exitedAlive or 0,
		chronoLeft = o.chronoLeft or 600,
	}
end

return function()
	test.suite("MatchEndCore.resolve — fin de partie (§1.4 amendé)", function()
		test.case("aucun joueur -> nil (pas de partie)", function()
			check.is_true(MatchEndCore.resolve(counts({ players = 0 })) == nil)
		end)
		test.case("il reste du monde dans la carte -> la partie continue", function()
			check.is_true(
				MatchEndCore.resolve(counts({ players = 3, inMap = 2, exitedAlive = 1 })) == nil
			)
		end)
		test.case("le DERNIER sorti termine la partie -> EXTRACTION", function()
			local r = MatchEndCore.resolve(counts({ players = 3, inMap = 0, exitedAlive = 3 }))
			check.equal(r, MatchIssue.EXTRACTION)
		end)
		test.case("un seul sorti, les autres morts -> EXTRACTION (le coffre compte)", function()
			local r = MatchEndCore.resolve(counts({ players = 3, inMap = 0, exitedAlive = 1 }))
			check.equal(r, MatchIssue.EXTRACTION)
		end)
		test.case("personne n'est sorti et la carte est vide -> WIPE", function()
			local r = MatchEndCore.resolve(counts({ players = 3, inMap = 0, exitedAlive = 0 }))
			check.equal(r, MatchIssue.WIPE)
		end)
		test.case(
			"chrono à zéro avec quelqu'un ENCORE dedans -> TIMEOUT (échec, 0 point)",
			function()
				local r = MatchEndCore.resolve(
					counts({ players = 2, inMap = 1, exitedAlive = 1, chronoLeft = 0 })
				)
				check.equal(r, MatchIssue.TIMEOUT)
			end
		)
		test.case(
			"tous sortis pile à t=0 -> EXTRACTION (le chrono ne condamne que ceux restés)",
			function()
				local r = MatchEndCore.resolve(
					counts({ players = 2, inMap = 0, exitedAlive = 2, chronoLeft = 0 })
				)
				check.equal(r, MatchIssue.EXTRACTION)
			end
		)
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
