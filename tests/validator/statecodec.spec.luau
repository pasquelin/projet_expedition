--!strict
-- Tests StateCodec (doc cœur §52 « Encodage »). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local StateCodec = require("@Shared/Validator/StateCodec")

local mechs = {
	{
		id = "ELEVATOR",
		roomId = "R1",
		scope = "GLOBAL",
		values = { "BROKEN", "FIXED" },
		initial = "BROKEN",
		transitions = {},
	},
	{
		id = "WATER",
		roomId = "R2",
		scope = "GLOBAL",
		values = { "LOW", "HIGH" },
		initial = "LOW",
		transitions = {},
	},
}

return function()
	test.suite("StateCodec (§43)", function()
		test.case("decode(encode(s)) == s sur tout le domaine", function()
			local order = StateCodec.build(mechs)
			for _, e in { "BROKEN", "FIXED" } do
				for _, w in { "LOW", "HIGH" } do
					local s = { ELEVATOR = e, WATER = w }
					check.table.equal(StateCodec.decode(StateCodec.encode(s, order), order), s)
				end
			end
		end)

		test.case("clé stable indépendante de l'ordre d'insertion", function()
			local order = StateCodec.build(mechs)
			local a = { ELEVATOR = "FIXED", WATER = "HIGH" }
			local b = {}
			b.WATER = "HIGH"
			b.ELEVATOR = "FIXED"
			check.equal(StateCodec.encode(a, order), StateCodec.encode(b, order))
		end)

		test.case("états distincts -> codes distincts", function()
			local order = StateCodec.build(mechs)
			local seen: { [number]: boolean } = {}
			for _, e in { "BROKEN", "FIXED" } do
				for _, w in { "LOW", "HIGH" } do
					local code = StateCodec.encode({ ELEVATOR = e, WATER = w }, order)
					check.equal(seen[code], nil)
					seen[code] = true
				end
			end
		end)

		test.case("toKey canonique dans l'ordre de mechanismOrder", function()
			local order = StateCodec.build(mechs)
			check.equal(
				StateCodec.toKey({ ELEVATOR = "BROKEN", WATER = "HIGH" }, order),
				"ELEVATOR=BROKEN;WATER=HIGH"
			)
		end)
	end)
end
