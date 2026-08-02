--!strict
-- PROJET EXPEDITION — Portage HEAVY/DOWNED en DONNÉES (doc §57, R-GD-13/14/15/73/74). [À CALIBRER].
-- Offset en composantes brutes (Vector3/CFrame construits côté runtime : zone PURE = pas de types Roblox).
-- Zone PURE (data uniquement).
return {
	-- Statue tenue devant/au-dessus du porteur (offset local à HumanoidRootPart).
	gripOffset = { x = 0, y = 1.0, z = -3.0 },
	-- Objet léger tenu devant, calé sur sa taille : hauteur + marge devant le torse.
	lightGripOffset = { y = 0.2, margin = 1.5 },
	-- Malus de vitesse (multiplicatif) du portage HEAVY. Solo = lent ; assisté = le poids n'a PLUS
	-- d'effet sur la vitesse (R-GD-15, bonus jamais verrou). Assist = aura de proximité (assistRadius).
	soloWalkMul = 0.45,
	duoWalkMul = 1.0,
	-- Rayon (studs) autour d'un porteur HEAVY : un autre joueur dedans lève le malus de poids (R-GD-15).
	assistRadius = 12,
	assistTickSeconds = 0.2, -- cadence d'évaluation de l'aura (~5 Hz ; la proximité n'a pas besoin de 60 Hz)
	-- Portage d'un allié DOWNED (§4.3, S2-04).
	downedGripOffset = { x = 1.5, y = 0.5, z = 0 },
	downedWalkMul = 0.6,
	promptHoldSeconds = 0.35,
	promptDistance = 10,
}
