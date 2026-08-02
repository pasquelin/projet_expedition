--!strict
-- PROJET EXPEDITION — Danger scripté P0 (doc §6, R-GD-22/24). Timeline temporelle + impulsions.
-- Le dépôt au camp n'ajoute JAMAIS de Danger (R-GD-21). [À CALIBRER]. Zone PURE (data).
return {
	timeToMax = 600, -- 10 min pour atteindre le palier 5 par le temps seul
	relicImpulse = 2, -- montée instantanée de 2 paliers à la prise d'une relique
	collapseSeconds = 75, -- durée du COLLAPSE (palier 5) avant fin de partie (§3.2, 60-90 s)
	-- 6 paliers : 0..5 ; le palier = floor(level), plafonné à 5.
}
