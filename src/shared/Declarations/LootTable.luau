--!strict
-- PROJET EXPEDITION — Table de butin en DONNÉES (doc §12, R-GD-07/14). Types d'objets présents sur
-- la carte : poids (charge R-GD-10/11) + valeur (score R-GD-07) + classe. HEAVY (statue) n'entre jamais
-- dans le sac (R-GD-14) ; RELIC pousse le Danger (R-GD-22). [À CALIBRER]. Zone PURE (data uniquement).
return {
	-- id -> { class, weight, value }. class : LIGHT | MEDIUM | HEAVY | RELIC.
	coin = { class = "LIGHT", weight = 8, value = 100 },
	gem = { class = "LIGHT", weight = 12, value = 300 },
	vase = { class = "MEDIUM", weight = 30, value = 700 },
	statue = { class = "HEAVY", weight = 120, value = 5000 }, -- mécanique signature (§57)
	-- Coffres taille Large (HEAVY) — 3 tiers, valeurs distinctes (VIP > Group > Daily) [À CALIBRER].
	chest_daily = { class = "HEAVY", weight = 100, value = 4000 },
	chest_group = { class = "HEAVY", weight = 100, value = 7000 },
	chest_vip = { class = "HEAVY", weight = 100, value = 12000 },
	relic = { class = "RELIC", weight = 20, value = 3000 },
}
