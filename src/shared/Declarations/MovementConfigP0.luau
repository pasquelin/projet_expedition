--!strict
-- PROJET EXPEDITION — Base de mouvement P0 en DONNÉES (R-GD-32). La vitesse effective = base × walkMul
-- (charge) × malus (portage). [À CALIBRER]. Zone PURE (data uniquement).
return {
	baseWalkSpeed = 16, -- vitesse de marche de référence (Roblox défaut)
	sprintMul = 1.5, -- bonus de vitesse en sprint (Maj / L3), gouverné par la charge (R-GD, ligne 262-263)
	baseJumpPower = 50,
	baseJumpHeight = 7.2,
}
