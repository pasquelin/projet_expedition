--!strict
-- Tests Traversal (doc cœur §52 « Capacités & direction »). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check
local Traversal = require("@Shared/Validator/Traversal")
local TraversalTable = require("@Shared/Declarations/TraversalTable")

local CAP = Traversal.CAP

-- Constructeur de connexion minimal pour les tests.
local function conn(mechanismId, forwardBase, backwardBase, stateOverrides)
	return {
		id = "c",
		fromRoomId = "A",
		toRoomId = "B",
		baseProfile = "DOOR_M",
		mechanismId = mechanismId,
		properties = {
			forwardBase = forwardBase,
			backwardBase = backwardBase,
			stateOverrides = stateOverrides,
		},
	}
end

return function()
	test.suite("Traversal (§44)", function()
		test.case(
			"masque symétrique : escalier intact franchissable dans les deux sens",
			function()
				local c = conn(nil, CAP.WALK + CAP.HEAVY, CAP.WALK + CAP.HEAVY, nil)
				check.equal(
					Traversal.canTraverseWithHeavy(Traversal.resolveCapabilities(c, {}, "FORWARD")),
					true
				)
				check.equal(
					Traversal.canTraverseWithHeavy(Traversal.resolveCapabilities(c, {}, "BACKWARD")),
					true
				)
			end
		)

		test.case("puits : objet en FORWARD, joueur jamais, rien en BACKWARD", function()
			local shaft = conn(nil, CAP.DROP_ONLY, 0, nil)
			local fwd = Traversal.resolveCapabilities(shaft, {}, "FORWARD")
			check.equal(Traversal.canMoveHeavyObject(fwd), true)
			check.equal(Traversal.canTraverseNormally(fwd), false)
			check.equal(Traversal.canTraverseWithHeavy(fwd), false)
			local bwd = Traversal.resolveCapabilities(shaft, {}, "BACKWARD")
			check.equal(Traversal.canMoveHeavyObject(bwd), false)
		end)

		test.case("raccourci unidirectionnel fermé : backward seul", function()
			local sc = conn("SC", 0, 0, TraversalTable.ONE_WAY_SHORTCUT)
			local f = Traversal.resolveCapabilities(sc, { SC = "CLOSED" }, "FORWARD")
			local b = Traversal.resolveCapabilities(sc, { SC = "CLOSED" }, "BACKWARD")
			check.equal(Traversal.canTraverseNormally(f), false)
			check.equal(Traversal.canTraverseNormally(b), true)
		end)

		test.case("tunnel inondé : nage oui, portage lourd non ; à sec : lourd oui", function()
			local t = conn("WATER", 0, 0, TraversalTable.TUNNEL_WATER)
			local high = Traversal.resolveCapabilities(t, { WATER = "WATER_HIGH" }, "FORWARD")
			check.equal(Traversal.canTraverseNormally(high), true) -- SWIM
			check.equal(Traversal.canTraverseWithHeavy(high), false)
			local low = Traversal.resolveCapabilities(t, { WATER = "WATER_LOW" }, "FORWARD")
			check.equal(Traversal.canTraverseWithHeavy(low), true)
		end)

		test.case("ascenseur : FIXED franchissable (lourd), BROKEN infranchissable", function()
			local el = conn("ELEV", 0, 0, TraversalTable.ELEVATOR)
			check.equal(
				Traversal.canTraverseWithHeavy(
					Traversal.resolveCapabilities(el, { ELEV = "FIXED" }, "FORWARD")
				),
				true
			)
			check.equal(
				Traversal.canTraverseNormally(
					Traversal.resolveCapabilities(el, { ELEV = "BROKEN" }, "FORWARD")
				),
				false
			)
		end)
	end)
end
