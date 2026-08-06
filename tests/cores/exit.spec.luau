--!strict
-- Tests de la SORTIE par le portail (CORE §1.4 amendé). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local ExitCore = require("@Shared/Core/ExitCore")

return function()
	test.suite("ExitCore.shouldExit", function()
		test.case("en expédition + portail vers le Hub -> on sort", function()
			check.is_true(ExitCore.shouldExit(true, "Hub", "Hub"))
		end)
		test.case(
			"hors expédition (Hub / prépa) -> le portail garde son rôle de navigation",
			function()
				check.is_false(ExitCore.shouldExit(false, "Hub", "Hub"))
			end
		)
		test.case("en expédition mais portail vers une autre carte -> pas une sortie", function()
			check.is_false(ExitCore.shouldExit(true, "Map08", "Hub"))
		end)
		test.case("destination vide -> pas une sortie", function()
			check.is_false(ExitCore.shouldExit(true, "", "Hub"))
		end)
	end)
end
