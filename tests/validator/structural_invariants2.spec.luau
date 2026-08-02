--!strict
-- Tests INV-03/04/07 (interprétations documentées ; 1 positif + 1 négatif, VC-54). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local INV03 = require("@Shared/Validator/Invariants/INV03_NoDeadState")
local INV04 = require("@Shared/Validator/Invariants/INV04_MechanismOrder")
local INV07 = require("@Shared/Validator/Invariants/INV07_ShortcutsGuaranteed")

local WALK = Traversal.CAP.WALK
local LIMITS = { maxReachableStates = 128 }
local CTX = { phase = "GENERATION" :: any }

local function factsFor(m): any
	return Facts.buildFacts(m, m.initialState, LIMITS)
end

-- Camp A -> B ; retour B->A contrôlé par GATE. `reversible` décide si on peut rouvrir.
local function gateMonument(reversible: boolean)
	local transitions = { { from = "OPEN", to = "CLOSED" } }
	if reversible then
		table.insert(transitions, { from = "CLOSED", to = "OPEN" })
	end
	return MB.build({
		campRoomId = "A",
		rooms = { MB.room("A", "CAMP"), MB.room("B") },
		connections = {
			MB.conn("ab", "A", "B", WALK, 0, "GATE", {
				OPEN = { forward = WALK, backward = WALK },
				CLOSED = { forward = WALK, backward = 0 },
			}),
		},
		mechanisms = {
			{
				id = "GATE",
				roomId = "A",
				scope = "GLOBAL",
				values = { "OPEN", "CLOSED" },
				initial = "OPEN",
				transitions = transitions,
			},
		},
		initialState = { GATE = "OPEN" },
	})
end

return function()
	test.suite("INV-03 Absence d'état mort", function()
		test.case("respecté : porte réversible (on peut toujours rouvrir)", function()
			check.equal(#INV03.check(gateMonument(true), factsFor(gateMonument(true)), CTX), 0)
		end)
		test.case("violé : fermeture irréversible -> état terminal enfermant B", function()
			local m = gateMonument(false)
			local v = INV03.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-DEAD-STATE")
		end)
	end)

	test.suite("INV-04 Ordre des mécanismes", function()
		test.case("respecté : mécanisme dans une salle accessible", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP") },
				connections = {},
				mechanisms = {
					{
						id = "LEVER",
						roomId = "A",
						scope = "GLOBAL",
						values = { "OFF", "ON" },
						initial = "OFF",
						transitions = { { from = "OFF", to = "ON" } },
					},
				},
				initialState = { LEVER = "OFF" },
			})
			check.equal(#INV04.check(m, factsFor(m), CTX), 0)
		end)
		test.case("violé : mécanisme dans une salle jamais accessible", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("ISO") },
				connections = {},
				mechanisms = {
					{
						id = "LEVER",
						roomId = "ISO",
						scope = "GLOBAL",
						values = { "OFF", "ON" },
						initial = "OFF",
						transitions = { { from = "OFF", to = "ON" } },
					},
				},
				initialState = { LEVER = "OFF" },
			})
			local v = INV04.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-MECHANISM-UNREACHABLE")
		end)
	end)

	test.suite("INV-07 Raccourcis garantis", function()
		test.case("respecté : branche avec une salle renvoyable", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B", "TRAVERSAL", 1, "X") },
				connections = { MB.conn("ab", "A", "B", WALK, WALK) },
			})
			check.equal(#INV07.check(m, factsFor(m), CTX), 0)
		end)
		test.case("violé : branche sans aucun retour", function()
			local m = MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("B", "TRAVERSAL", 1, "X") },
				connections = { MB.conn("ab", "A", "B", WALK, 0) }, -- aller seul
			})
			local v = INV07.check(m, factsFor(m), CTX)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-NO-SHORTCUT-ON-BRANCH")
		end)
	end)
end
