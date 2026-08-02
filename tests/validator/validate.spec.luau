--!strict
-- Tests validate() (doc §48/§52, VC-03/41/44/50). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Validator = require("@Shared/Validator")
local Policies = require("@Shared/Validator/Policies")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local WH = Traversal.CAP.WALK + Traversal.CAP.HEAVY
local WALK = Traversal.CAP.WALK
local GEN = Policies.forPhase("GENERATION")

local function healthy()
	return MB.build({
		campRoomId = "A",
		rooms = { MB.room("A", "CAMP"), MB.room("B") },
		connections = { MB.conn("ab", "A", "B", WH, WH) },
	})
end

return function()
	test.suite("Validator.validate (§48)", function()
		test.case("monument sain sous GENERATION -> ok=true, 8 invariants vérifiés", function()
			local m = healthy()
			local r = Validator.validate(m, m.initialState, { phase = "GENERATION" } :: any, GEN)
			check.is_true(r.ok)
			check.equal(#r.checkedInvariants, 8) -- INV-01..08 (VC-44)
		end)

		test.case("monument cassé (retour coupé) -> ok=false avec échec INV-01", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B") },
				connections = { MB.conn("ab", "A", "B", WALK, 0) },
			})
			local r = Validator.validate(m, m.initialState, { phase = "GENERATION" } :: any, GEN)
			check.is_false(r.ok)
			check.greater(#r.failures, 0)
		end)

		test.case("déterminisme : deux validate -> rapports identiques (VC-03)", function()
			local m = healthy()
			local r1 = Validator.validate(m, m.initialState, { phase = "GENERATION" } :: any, GEN)
			local r2 = Validator.validate(m, m.initialState, { phase = "GENERATION" } :: any, GEN)
			check.table.equal(r1, r2)
		end)

		test.case("entrée malformée (camp absent) -> erreur de contrat (VC-50)", function()
			local m = healthy();
			(m :: any).campRoomId = nil
			check.should_error(function()
				Validator.validate(m, {}, { phase = "GENERATION" } :: any, GEN)
			end)
		end)

		test.case("politique incomplète -> erreur de contrat (VC-41)", function()
			local m = healthy()
			check.should_error(function()
				Validator.validate(m, m.initialState, { phase = "GENERATION" } :: any, {} :: any)
			end)
		end)
	end)
end
