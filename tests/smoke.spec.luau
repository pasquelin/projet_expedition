--!strict
-- Smoke test des Fondations (Spec 0 §12) : prouve que la chaîne de test tourne sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

return function()
	test.suite("smoke", function()
		test.case("l'arithmétique fonctionne", function()
			check.equal(2 + 2, 4)
		end)
	end)
end
