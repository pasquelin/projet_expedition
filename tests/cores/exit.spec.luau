--!strict
-- Tests de la SORTIE par le portail (§1.4 amendé). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local ExitCore = require("@Shared/Core/ExitCore")
local GamePhase = require("@Shared/Declarations/GamePhase")

local function check_(o): any
	return {
		active = if o.active == nil then true else o.active,
		phase = o.phase or GamePhase.EXPEDITION,
		gameDest = o.gameDest or "Map08",
		mapName = o.mapName or "Map08",
	}
end

return function()
	test.suite("ExitCore.shouldExit", function()
		test.case("en expédition, sur la carte de sa game -> on sort", function()
			check.is_true(ExitCore.shouldExit(check_({})))
		end)
		test.case("game non armée -> pas une sortie", function()
			check.is_false(ExitCore.shouldExit(check_({ active = false })))
		end)
		test.case("hors EXPÉDITION (prépa / score) -> pas une sortie", function()
			check.is_false(ExitCore.shouldExit(check_({ phase = GamePhase.PREPARATION })))
			check.is_false(ExitCore.shouldExit(check_({ phase = GamePhase.SCORING })))
		end)
		test.case("portail d'une AUTRE carte que celle de sa game -> pas une sortie", function()
			check.is_false(ExitCore.shouldExit(check_({ gameDest = "Map08", mapName = "Map03" })))
		end)
	end)
end
