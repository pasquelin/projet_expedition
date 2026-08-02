--!strict
-- Tests Policies (doc §52 « Politiques », §47.3, VC-41/42/43). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Policies = require("@Shared/Validator/Policies")
local registry = require("@Shared/Validator/Invariants")

return function()
	test.suite("Policies (§47.3)", function()
		test.case("GENERATION : structurels actifs, runtime inactifs", function()
			local p = Policies.forPhase("GENERATION")
			check.is_true(p["INV-01"])
			check.is_true(p["INV-08"])
			check.is_false(p["INV-09"]) -- PRE_LAUNCH uniquement
			check.is_false(p["INV-10"])
		end)

		test.case("RUNTIME : runtime actifs, structurels inactifs", function()
			local p = Policies.forPhase("RUNTIME")
			check.is_false(p["INV-01"])
			check.is_true(p["INV-10"])
			check.is_true(p["INV-13"])
		end)

		test.case("COLLAPSE : INV-13/14/15 suspendus, INV-12/16/17 actifs (VC-42/43)", function()
			local p = Policies.forPhase("COLLAPSE")
			check.is_false(p["INV-13"])
			check.is_false(p["INV-14"])
			check.is_false(p["INV-15"])
			check.is_true(p["INV-12"])
			check.is_true(p["INV-16"])
			check.is_true(p["INV-17"])
		end)

		test.case("exhaustive : chaque invariant du registre est présent (VC-41)", function()
			for _, phase in { "GENERATION", "PRE_LAUNCH", "RUNTIME", "COLLAPSE" } do
				local p = Policies.forPhase(phase :: any)
				for _, m in ipairs(registry) do
					check.not_nil(p[m.id])
				end
			end
		end)

		test.case("phase inconnue -> erreur de contrat", function()
			check.should_error(function()
				Policies.forPhase("NOPE" :: any)
			end)
		end)
	end)
end
