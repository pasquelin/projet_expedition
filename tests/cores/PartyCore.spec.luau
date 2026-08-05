--!strict
-- Tests du cœur pur de membership d'équipe (brique 3, design §4). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local PartyCore = require("@Shared/Core/PartyCore")

return function()
	test.suite("PartyCore (brique 3 §4)", function()
		test.case("cap = 4", function()
			check.equal(PartyCore.MAX, 4)
		end)

		test.case("contains", function()
			check.is_true(PartyCore.contains({ 1, 2, 3 }, 2))
			check.is_false(PartyCore.contains({ 1, 2, 3 }, 9))
			check.is_false(PartyCore.contains({}, 1))
		end)

		test.case("canJoin : place libre et pas déjà membre", function()
			check.is_true(PartyCore.canJoin({ 1, 2, 3 }, 4)) -- 3 < 4, nouveau
			check.is_false(PartyCore.canJoin({ 1, 2, 3, 4 }, 5)) -- plein
			check.is_false(PartyCore.canJoin({ 1, 2 }, 2)) -- déjà membre
		end)

		test.case("add : ajoute (copie), no-op si déjà membre ou plein", function()
			check.equal(#PartyCore.add({ 1, 2 }, 3), 3)
			check.is_true(PartyCore.contains(PartyCore.add({ 1, 2 }, 3), 3))
			check.equal(#PartyCore.add({ 1, 2, 3 }, 3), 3) -- déjà membre -> inchangé
			check.equal(#PartyCore.add({ 1, 2, 3, 4 }, 5), 4) -- plein -> inchangé
			-- immutabilité : la liste d'origine n'est pas mutée
			local orig = { 1, 2 }
			PartyCore.add(orig, 3)
			check.equal(#orig, 2)
		end)

		test.case("remove : retire (copie), no-op si absent", function()
			check.equal(#PartyCore.remove({ 1, 2, 3 }, 2), 2)
			check.is_false(PartyCore.contains(PartyCore.remove({ 1, 2, 3 }, 2), 2))
			check.equal(#PartyCore.remove({ 1, 2, 3 }, 9), 3) -- absent -> inchangé
			local orig = { 1, 2, 3 }
			PartyCore.remove(orig, 2)
			check.equal(#orig, 3) -- immutabilité
		end)
	end)
end
