--!strict
-- Tests du cœur pur de la boussole (CORE §7). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local CompassCore = require("@Shared/Core/CompassCore")

local PI = math.pi
local function near(a: number, b: number): boolean
	return math.abs(a - b) < 1e-6
end

return function()
	test.suite("CompassCore (CORE §7)", function()
		test.case("droit devant -> centre, non clampé", function()
			local m = CompassCore.markerX(0, 0, PI)
			check.is_true(near(m.x, 0.5))
			check.is_false(m.clamped)
		end)

		test.case("à droite -> x > 0.5, à gauche -> x < 0.5 (symétrique)", function()
			local right = CompassCore.markerX(0, PI / 4, PI)
			local left = CompassCore.markerX(0, -PI / 4, PI)
			check.is_true(right.x > 0.5)
			check.is_true(left.x < 0.5)
			check.is_true(near(right.x + left.x, 1)) -- symétrie autour de 0.5
			check.is_false(right.clamped)
			check.is_false(left.clamped)
		end)

		test.case("bord du champ (±90° pour fov=180°) -> x≈0/1, non clampé", function()
			local edge = CompassCore.markerX(0, PI / 2, PI)
			check.is_true(near(edge.x, 1))
			check.is_false(edge.clamped) -- pile à la limite : encore visible
		end)

		test.case("pile derrière -> clampé et borné à un bord", function()
			local back = CompassCore.markerX(0, PI, PI)
			check.is_true(back.clamped)
			check.is_true(near(back.x, 0) or near(back.x, 1))
		end)

		test.case(
			"wrap : un cap hors [-π,π] donne le même résultat que son équivalent",
			function()
				local a = CompassCore.markerX(0, PI / 4, PI)
				local b = CompassCore.markerX(0, PI / 4 + 2 * PI, PI)
				check.is_true(near(a.x, b.x))
				-- wrap aussi sur cameraYaw
				local c = CompassCore.markerX(2 * PI, PI / 4, PI)
				check.is_true(near(a.x, c.x))
			end
		)
	end)
end
