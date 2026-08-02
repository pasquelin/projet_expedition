--!strict
-- Tests du harnais (doc §52/§55, VC-55). frktest sous Lune. La grande passe (10 000) se lance via
-- `lune run src/atelier/cli/harness`; ici on prouve la mécanique sur 200 seeds + le déterminisme.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Harness = require("@Atelier/Harness/TenThousand")
local SyntheticMonuments = require("@Atelier/Harness/SyntheticMonuments")
local StateCodec = require("@Shared/Validator/StateCodec")

return function()
	test.suite("Harnais synthétique (VC-55)", function()
		test.case("200 seeds : zéro violation d'invariant", function()
			local r = Harness.run(200)
			check.is_true(r.ok)
			check.equal(r.violations, 0)
			check.equal(r.seedsRun, 200)
		end)

		test.case("reproductible à la seed : même monument", function()
			local a = SyntheticMonuments.generate(42)
			local b = SyntheticMonuments.generate(42)
			check.equal(#a.rooms, #b.rooms)
			check.equal(#a.connections, #b.connections)
			check.equal(
				StateCodec.encode(a.initialState, a.mechanismOrder),
				StateCodec.encode(b.initialState, b.mechanismOrder)
			)
		end)
	end)
end
