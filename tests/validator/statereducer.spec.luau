--!strict
-- Tests StateReducer (doc §52 « Transactionnalité », §49, VC-48). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local StateReducer = require("@Shared/Validator/StateReducer")

return function()
	test.suite("StateReducer (§49)", function()
		test.case("applyMechanism ne mute pas la source", function()
			local src = { GATE = "OPEN" }
			local out = StateReducer.applyMechanism(src, "GATE", "CLOSED")
			check.equal(src.GATE, "OPEN") -- source intacte
			check.equal(out.GATE, "CLOSED") -- nouvelle table modifiée
		end)

		test.case(
			"simulate retourne une nouvelle table, source inchangée (comparaison profonde)",
			function()
				local src = { GATE = "OPEN", WATER = "LOW" }
				local out = StateReducer.simulate(src, { mechanismId = "WATER", value = "HIGH" })
				check.table.equal(src, { GATE = "OPEN", WATER = "LOW" }) -- source bit pour bit identique
				check.equal(out.WATER, "HIGH")
				check.equal(out.GATE, "OPEN")
			end
		)

		test.case("commit applique de façon immuable", function()
			local src = { GATE = "OPEN" }
			local out = StateReducer.commit(src, { mechanismId = "GATE", value = "CLOSED" })
			check.equal(src.GATE, "OPEN")
			check.equal(out.GATE, "CLOSED")
		end)
	end)
end
