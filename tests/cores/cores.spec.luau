--!strict
-- Tests des cœurs purs (Spec 2 §7). frktest sous Lune.
local frktest = require("@frktest/frktest")
local test = frktest.test
local check = frktest.assert.check

local ChargeCore = require("@Shared/Core/ChargeCore")
local PlayerStateCore = require("@Shared/Core/PlayerStateCore")
local ReviveCore = require("@Shared/Core/ReviveCore")
local DepositCore = require("@Shared/Core/DepositCore")
local DangerCore = require("@Shared/Core/DangerCore")
local ScoreCore = require("@Shared/Core/ScoreCore")

return function()
	test.suite("ChargeCore (§4.2)", function()
		test.case("paliers et modificateurs aux frontières 40/70/100 %", function()
			check.equal(ChargeCore.tierOf(30, 100).walkMul, 1.00)
			check.equal(ChargeCore.tierOf(50, 100).walkMul, 0.85)
			local heavy = ChargeCore.tierOf(85, 100)
			check.equal(heavy.walkMul, 0.65)
			check.is_false(heavy.sprintAllowed)
			check.is_false(heavy.climbAllowed)
		end)
		test.case("surcharge > 100 % : ramassage refusé", function()
			check.is_false(ChargeCore.tierOf(120, 100).pickupAllowed)
			check.is_true(ChargeCore.tierOf(90, 100).pickupAllowed)
		end)
	end)

	test.suite("PlayerStateCore (§4.4)", function()
		test.case("ALIVE -> DOWNED à HP 0, avec timer", function()
			local r = PlayerStateCore.transition({ status = "ALIVE" }, "HP_ZERO", 0)
			check.equal(r.status, "DOWNED")
			check.equal(r.downedUntil, PlayerStateCore.DOWNED_SECONDS)
		end)
		test.case("DOWNED -> DEAD au timeout ; DOWNED -> ALIVE si relevé", function()
			check.equal(
				PlayerStateCore.transition({ status = "DOWNED" }, "DOWNED_TIMEOUT", 0).status,
				"DEAD"
			)
			check.equal(
				PlayerStateCore.transition({ status = "DOWNED" }, "REVIVED", 0).status,
				"ALIVE"
			)
		end)
		test.case("aucun respawn : DEAD reste DEAD (R-GD-16)", function()
			check.equal(
				PlayerStateCore.transition({ status = "DEAD" }, "HP_ZERO", 0).status,
				"DEAD"
			)
		end)
		test.case("extraction volontaire -> EXTRACTED", function()
			check.equal(
				PlayerStateCore.transition({ status = "ALIVE" }, "EXTRACT", 0).status,
				"EXTRACTED"
			)
		end)
	end)

	test.suite("ReviveCore (§4.5)", function()
		test.case("2 kits -> 1 -> 0, refus à 0", function()
			check.equal(ReviveCore.consumeKit(2), 1)
			check.equal(ReviveCore.consumeKit(0), 0)
			local ok = ReviveCore.beginRevive(0, "ALLY")
			check.is_false(ok)
		end)
		test.case("auto-relève plus longue que sur un équipier (R-GD-48)", function()
			local _, self_ = ReviveCore.beginRevive(2, "SELF")
			local _, ally = ReviveCore.beginRevive(2, "ALLY")
			check.is_true(self_ > ally)
		end)
	end)

	test.suite("DepositCore (§5)", function()
		test.case("dépôt cumulatif et immuable", function()
			local src = { total = 100 }
			local out = DepositCore.deposit(src, 50)
			check.equal(out.total, 150)
			check.equal(src.total, 100) -- source intacte
		end)
	end)

	test.suite("DangerCore (§6)", function()
		test.case("monotone : le niveau ne décroît jamais", function()
			local s = DangerCore.advance(
				{ level = 3, elapsed = 0 },
				1,
				{ timeToMax = 600, relicImpulse = 2 }
			)
			check.equal(s.level, 3) -- temps écoulé faible, mais niveau conservé
		end)
		test.case("le temps fait monter le palier ; impulsion aussi", function()
			local s = DangerCore.advance(
				{ level = 0, elapsed = 0 },
				600,
				{ timeToMax = 600, relicImpulse = 2 }
			)
			check.equal(s.level, 5)
			check.equal(DangerCore.impulse({ level = 1, elapsed = 0 }, 2).level, 3)
		end)
	end)

	test.suite("ScoreCore (§3.4)", function()
		test.case("score = sécurisé + relique − morts×malus", function()
			local b = ScoreCore.compute({
				securedValue = 10000,
				relicBonus = 2000,
				deaths = 1,
				result = "NORMAL",
			})
			check.equal(b.total, 9000) -- 12000 − 3000
		end)
		test.case("victoire parfaite ×1,25 ; défaite conserve le sécurisé (R-GD-46)", function()
			local perfect = ScoreCore.compute({
				securedValue = 12000,
				relicBonus = 0,
				deaths = 0,
				result = "PERFECT",
			})
			check.equal(perfect.total, 15000) -- 12000 + 3000
			local defeat = ScoreCore.compute({
				securedValue = 5000,
				relicBonus = 0,
				deaths = 0,
				result = "DEFEAT",
			})
			check.equal(defeat.total, 5000) -- le déposé compte
		end)
	end)
end
