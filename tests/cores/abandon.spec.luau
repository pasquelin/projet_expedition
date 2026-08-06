--!strict
-- Tests du cœur d'ABANDON (retour Hub individuel depuis l'expédition, CORE §11 / §1.4). frktest sous Lune.
-- L'abandon n'invente AUCUNE issue : le joueur est retiré des comptes, puis MatchEndCore (déjà testé)
-- tranche normalement — ce que la 3e suite documente (sémantique, sans dupliquer la règle).
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local AbandonCore = require("@Shared/Core/AbandonCore")
local MatchEndCore = require("@Shared/Core/MatchEndCore")
local MatchIssue = require("@Shared/Declarations/MatchIssue")

return function()
	test.suite("AbandonCore.shouldReturn (CORE §11)", function()
		test.case("en expédition + portail vers le Hub -> abandon", function()
			check.is_true(AbandonCore.shouldReturn(true, "Hub", "Hub"))
		end)
		test.case("hors expédition (Hub / prépa) -> jamais d'abandon", function()
			check.is_false(AbandonCore.shouldReturn(false, "Hub", "Hub"))
		end)
		test.case("en expédition mais portail vers une autre carte -> pas d'abandon", function()
			check.is_false(AbandonCore.shouldReturn(true, "Map08", "Hub"))
		end)
		test.case("destination vide -> pas d'abandon", function()
			check.is_false(AbandonCore.shouldReturn(true, "", "Hub"))
		end)
	end)

	test.suite("AbandonCore.shouldClose (game vidée)", function()
		test.case("plus aucun participant -> fermer la game", function()
			check.is_true(AbandonCore.shouldClose(0))
		end)
		test.case("il reste des participants -> garder la game", function()
			check.is_false(AbandonCore.shouldClose(1))
			check.is_false(AbandonCore.shouldClose(3))
		end)
	end)

	test.suite("Sémantique d'abandon sur les comptes de fin (§1.4)", function()
		test.case("un DOWNED bloque l'extraction des vivants au portail", function()
			check.is_true(MatchEndCore.resolve({
				players = 3,
				alive = 2,
				downed = 1,
				aliveAtExit = 2,
				chronoLeft = 100,
			}) == nil)
		end)
		test.case("ce DOWNED abandonne (retiré des comptes) -> EXTRACTION", function()
			check.equal(
				MatchEndCore.resolve({
					players = 2,
					alive = 2,
					downed = 0,
					aliveAtExit = 2,
					chronoLeft = 100,
				}),
				MatchIssue.EXTRACTION
			)
		end)
		test.case("tous ont abandonné (game vidée) -> aucune issue, la game se ferme", function()
			check.is_true(MatchEndCore.resolve({
				players = 0,
				alive = 0,
				downed = 0,
				aliveAtExit = 0,
				chronoLeft = 0,
			}) == nil)
			check.is_true(AbandonCore.shouldClose(0))
		end)
	end)
end
