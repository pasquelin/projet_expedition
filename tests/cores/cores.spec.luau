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
local StatsCore = require("@Shared/Core/StatsCore")
local DamageCore = require("@Shared/Core/DamageCore")

-- Config déterministe pour DamageCore.
local HEALTH_CFG = {
	maxHealth = 100,
	safeFallStuds = 10,
	damagePerStud = 5,
	downedCrawlMul = 0.35,
}

-- Config déterministe pour StatsCore (indépendante de [À CALIBRER]).
local STATS_CFG = {
	maxSpeed = 100,
	maxEndurance = 100,
	speedRegenPerSec = 10,
	sprintDrainPerSec = 30,
	enduranceRegenPerSec = 10,
	carryDrainPerSec = 10,
	carryRefWeight = 30,
	speedItemAmount = 40,
	enduranceItemAmount = 40,
	orbRespawnSeconds = 6,
}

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
		test.case("abandon : le partant reprend SA mise (amendement R-GD-40)", function()
			local src = { total = 150 }
			local out = DepositCore.forfeit(src, 50)
			check.equal(out.total, 100)
			check.equal(src.total, 150) -- source intacte
		end)
		test.case("le total ne descend jamais sous zéro", function()
			check.equal(DepositCore.forfeit({ total = 20 }, 50).total, 0)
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

	test.suite("StatsCore (§4.2bis, R-GD-83)", function()
		test.case("barres pleines au départ + régen plafonnée au max", function()
			check.equal(StatsCore.default(STATS_CFG).speed, 100)
			local r = StatsCore.step(
				{ speed = 100, endurance = 100 },
				{ dt = 1, sprinting = false, carryKind = nil, carryWeight = 0 },
				STATS_CFG
			)
			check.equal(r.stats.speed, 100) -- plafonné, jamais > max
			check.is_true(r.canSprint)
			check.is_true(r.canCarry)
		end)
		test.case("sprint draine la Vitesse (régen puis drain)", function()
			local r = StatsCore.step(
				{ speed = 50, endurance = 100 },
				{ dt = 1, sprinting = true, carryKind = nil, carryWeight = 0 },
				STATS_CFG
			)
			check.equal(r.stats.speed, 30) -- 50 +10 régen −30 sprint
		end)
		test.case("en portage HEAVY le sprint ne draine pas ; l'Endurance oui", function()
			local r = StatsCore.step(
				{ speed = 50, endurance = 100 },
				{ dt = 1, sprinting = true, carryKind = "HEAVY", carryWeight = 30 },
				STATS_CFG
			)
			check.equal(r.stats.speed, 60) -- +10 régen, pas de drain sprint
			check.equal(r.stats.endurance, 90) -- +10 régen −10 portage (facteur 1)
		end)
		test.case("le drain d'Endurance croît avec le poids porté", function()
			local r = StatsCore.step(
				{ speed = 100, endurance = 100 },
				{ dt = 1, sprinting = false, carryKind = "LIGHT", carryWeight = 60 },
				STATS_CFG
			)
			check.equal(r.stats.endurance, 80) -- +10 régen −20 (facteur 2)
		end)
		test.case("épuisé en portant -> forceDrop et canCarry faux", function()
			local r = StatsCore.step(
				{ speed = 100, endurance = 5 },
				{ dt = 1, sprinting = false, carryKind = "LIGHT", carryWeight = 60 },
				STATS_CFG
			)
			check.equal(r.stats.endurance, 0) -- 5 +10 −20, borné à 0
			check.is_true(r.forceDrop)
			check.is_false(r.canCarry)
		end)
		test.case("addResource recharge et plafonne, sans muter la source", function()
			local src = { speed = 80, endurance = 50 }
			local out = StatsCore.addResource(src, "SPEED", 40, STATS_CFG)
			check.equal(out.speed, 100) -- 80 +40 plafonné
			check.equal(out.endurance, 50)
			check.equal(src.speed, 80) -- source intacte (immutable)
		end)
	end)

	test.suite("DamageCore (§4.4, R-GD-57)", function()
		test.case("chute sous le seuil sûr : aucun dégât", function()
			check.equal(DamageCore.fallDamage(10, HEALTH_CFG), 0) -- pile au seuil
			check.equal(DamageCore.fallDamage(4, HEALTH_CFG), 0)
		end)
		test.case("chute au-delà du seuil : dégâts proportionnels", function()
			check.equal(DamageCore.fallDamage(16, HEALTH_CFG), 30) -- (16−10)×5
		end)
		test.case("dégâts bornés à la Vie max (chute mortelle)", function()
			check.equal(DamageCore.fallDamage(1000, HEALTH_CFG), 100)
		end)
		test.case("applyDamage : Vie bornée à 0 et flag BLESSÉ à 0", function()
			local hp1, downed1 = DamageCore.applyDamage(100, 30)
			check.equal(hp1, 70)
			check.is_false(downed1)
			local hp2, downed2 = DamageCore.applyDamage(20, 30)
			check.equal(hp2, 0) -- borné à 0
			check.is_true(downed2)
		end)
	end)
end
