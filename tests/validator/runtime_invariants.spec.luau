--!strict
-- Tests INV-10..17 (runtime ; scénarios §52 + 1 positif/négatif, VC-54). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Facts = require("@Shared/Validator/Facts")
local Traversal = require("@Shared/Validator/Traversal")
local MB = require("@Tests/support/MonumentBuilder")

local INV10 = require("@Shared/Validator/Invariants/INV10_NoTrap")
local INV11 = require("@Shared/Validator/Invariants/INV11_NoDeletedPlayer")
local INV12 = require("@Shared/Validator/Invariants/INV12_ObjectivePreserved")
local INV13 = require("@Shared/Validator/Invariants/INV13_PuzzleElementPreserved")
local INV14 = require("@Shared/Validator/Invariants/INV14_HeavyUndiscovered")
local INV15 = require("@Shared/Validator/Invariants/INV15_HeavyDiscovered")
local INV16 = require("@Shared/Validator/Invariants/INV16_HeavyInTransport")
local INV17 = require("@Shared/Validator/Invariants/INV17_CampSanctuary")

local CAP = Traversal.CAP
local WALK, CLIMB, DROP = CAP.WALK, CAP.CLIMB, CAP.DROP_ONLY
local LIMITS = { maxReachableStates = 128 }

local function factsFor(m): any
	return Facts.buildFacts(m, m.initialState, LIMITS)
end

-- A(camp) - B, avec masques choisis. heavyInB place une statue HEAVY dans B ; shaft ajoute un puits.
local function ab(fwd: number, bwd: number, heavyInB: boolean, shaft: boolean)
	local connections = { MB.conn("ab", "A", "B", fwd, bwd) }
	if shaft then
		table.insert(connections, MB.conn("shaft", "B", "A", DROP, 0))
	end
	return MB.build({
		campRoomId = "A",
		rooms = { MB.room("A", "CAMP"), MB.room("B", "TREASURE") },
		connections = connections,
		loot = if heavyInB
			then { { id = "statue", roomId = "B", class = "HEAVY", value = 2000 } }
			else {},
	})
end

return function()
	test.suite("INV-10 Non-piégeage", function()
		test.case("respecté : joueur dans une salle renvoyable", function()
			local m = ab(WALK, WALK, false, false)
			local ctx =
				{ phase = "RUNTIME", playerRooms = { P1 = "B" }, playerOrder = { "P1" } } :: any
			check.equal(#INV10.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : joueur enfermé (aucun retour) -> refus", function()
			local m = ab(WALK, 0, false, false)
			local ctx =
				{ phase = "RUNTIME", playerRooms = { P1 = "B" }, playerOrder = { "P1" } } :: any
			local v = INV10.check(m, factsFor(m), ctx)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-PLAYER-TRAPPED")
		end)
	end)

	test.suite("INV-11 Aucun joueur supprimé", function()
		local m = MB.build({
			campRoomId = "A",
			rooms = { MB.room("A", "CAMP"), MB.room("B"), MB.room("ISO") },
			connections = { MB.conn("ab", "A", "B", WALK, WALK) },
		})
		test.case("respecté : joueur dans une salle atteignable", function()
			local ctx =
				{ phase = "RUNTIME", playerRooms = { P1 = "B" }, playerOrder = { "P1" } } :: any
			check.equal(#INV11.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : joueur dans une salle inaccessible", function()
			local ctx =
				{ phase = "RUNTIME", playerRooms = { P1 = "ISO" }, playerOrder = { "P1" } } :: any
			local v = INV11.check(m, factsFor(m), ctx)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-PLAYER-IN-DELETED-ROOM")
		end)
	end)

	test.suite("INV-12 Objectif préservé", function()
		local function withObjective(reachable: boolean, priority: string)
			local rooms = { MB.room("A", "CAMP") }
			local connections = {}
			if reachable then
				table.insert(rooms, MB.room("T"))
				table.insert(connections, MB.conn("at", "A", "T", WALK, WALK))
			else
				table.insert(rooms, MB.room("T")) -- présente mais non reliée
			end
			return MB.build({
				campRoomId = "A",
				rooms = rooms,
				connections = connections,
				objectives = {
					{ id = "o1", kind = "REACH_ROOM", priority = priority, targetRoomId = "T" },
				},
			})
		end
		test.case("respecté : objectif actif toujours atteignable", function()
			local m = withObjective(true, "MANDATORY")
			local ctx = { phase = "RUNTIME", activeObjectives = { "o1" } } :: any
			check.equal(#INV12.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : objectif MANDATORY devenu irréalisable", function()
			local m = withObjective(false, "MANDATORY")
			local ctx = { phase = "RUNTIME", activeObjectives = { "o1" } } :: any
			check.greater(#INV12.check(m, factsFor(m), ctx), 0)
		end)
		test.case("COLLAPSE : objectif OPTIONAL irréalisable est ignoré (VC-42)", function()
			local m = withObjective(false, "OPTIONAL")
			local ctx = { phase = "COLLAPSE", activeObjectives = { "o1" } } :: any
			check.equal(#INV12.check(m, factsFor(m), ctx), 0)
		end)
	end)

	test.suite("INV-13 Élément d'énigme préservé", function()
		local function withMech(room: string)
			return MB.build({
				campRoomId = "A",
				rooms = { MB.room("A", "CAMP"), MB.room("ISO") },
				connections = {},
				mechanisms = {
					{
						id = "M",
						roomId = room,
						scope = "GLOBAL",
						values = { "OFF", "ON" },
						initial = "OFF",
						transitions = {},
					},
				},
				initialState = { M = "OFF" },
			})
		end
		test.case("respecté : mécanisme dans une salle atteignable", function()
			check.equal(
				#INV13.check(withMech("A"), factsFor(withMech("A")), { phase = "RUNTIME" } :: any),
				0
			)
		end)
		test.case("violé : mécanisme devenu inaccessible", function()
			local m = withMech("ISO")
			local v = INV13.check(m, factsFor(m), { phase = "RUNTIME" } :: any)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-MECHANISM-UNREACHABLE")
		end)
	end)

	test.suite("INV-14 Lourd non découvert (§52)", function()
		test.case("respecté : route porteur future encore disponible (puits)", function()
			local m = ab(CLIMB, CLIMB, true, true) -- échelle + puits
			check.equal(#INV14.check(m, factsFor(m), { phase = "RUNTIME" } :: any), 0)
		end)
		test.case("violé : dernière route porteur future supprimée -> refus", function()
			local m = ab(CLIMB, CLIMB, true, false) -- échelle seule, aucun puits
			local v = INV14.check(m, factsFor(m), { phase = "RUNTIME" } :: any)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-HEAVY-ROUTE-DESTROYED")
		end)
	end)

	test.suite("INV-15 Lourd découvert non déplacé", function()
		test.case("respecté : route restaurable (puits)", function()
			local m = ab(CLIMB, CLIMB, true, true)
			local ctx = { phase = "RUNTIME", discoveredHeavyLoot = { "statue" } } :: any
			check.equal(#INV15.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : plus aucune route porteur pour un lourd découvert", function()
			local m = ab(CLIMB, CLIMB, true, false)
			local ctx = { phase = "RUNTIME", discoveredHeavyLoot = { "statue" } } :: any
			check.greater(#INV15.check(m, factsFor(m), ctx), 0)
		end)
	end)

	test.suite("INV-16 Lourd en transport (§52)", function()
		test.case("respecté : soupape (puits) accessible depuis le porteur", function()
			local m = ab(CLIMB, CLIMB, true, true)
			local ctx = {
				phase = "RUNTIME",
				playerRooms = { P1 = "B" },
				playerOrder = { "P1" },
				carriedHeavyLoot = { { lootId = "statue", carrierId = "P1" } },
			} :: any
			check.equal(#INV16.check(m, factsFor(m), ctx), 0)
		end)
		test.case("violé : route porteur détruite sans soupape -> refus", function()
			local m = ab(CLIMB, CLIMB, true, false)
			local ctx = {
				phase = "RUNTIME",
				playerRooms = { P1 = "B" },
				playerOrder = { "P1" },
				carriedHeavyLoot = { { lootId = "statue", carrierId = "P1" } },
			} :: any
			local v = INV16.check(m, factsFor(m), ctx)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-CARRIER-STRANDED")
		end)
	end)

	test.suite("INV-17 Sanctuaire du camp (§52)", function()
		test.case("respecté : au moins une arête entrante vers le camp", function()
			local m = ab(WALK, WALK, false, false)
			check.equal(#INV17.check(m, factsFor(m), { phase = "RUNTIME" } :: any), 0)
		end)
		test.case("violé : dernière arête entrante du camp coupée -> refus", function()
			local m = ab(WALK, 0, false, false) -- on peut sortir vers B, jamais revenir au camp
			local v = INV17.check(m, factsFor(m), { phase = "RUNTIME" } :: any)
			check.greater(#v, 0)
			check.equal(v[1].reasonCode, "RC-CAMP-ISOLATED")
		end)
	end)
end
