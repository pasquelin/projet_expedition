--!strict
-- PROJET EXPEDITION — Paliers de charge en DONNÉES (doc §4.2, R-GD-10/11). [À CALIBRER].
-- Zone PURE (data uniquement).
return {
	capacityBase = 100, -- R-GD-11
	-- Paliers par ratio (poids / capacité). walkMul = multiplicateur de vitesse.
	tiers = {
		{ maxRatio = 0.40, walkMul = 1.00, sprintAllowed = true, climbAllowed = true }, -- aucun effet
		{ maxRatio = 0.70, walkMul = 0.85, sprintAllowed = true, climbAllowed = true }, -- -15 %
		{ maxRatio = 1.00, walkMul = 0.65, sprintAllowed = false, climbAllowed = false }, -- -35 %
	},
	-- ratio > 1.00 : surcharge -> ramassage refusé.
}
