--!strict
-- PROJET EXPEDITION — Barres de ressources (amendement A6). Vitesse (sprint) + Endurance (portage),
-- 0..100. [À CALIBRER]. Zone PURE (data uniquement).
return {
	maxSpeed = 100,
	maxEndurance = 100,
	-- Vitesse : remonte avec le temps, se vide au sprint. Sprint impossible à 0.
	speedRegenPerSec = 12,
	sprintDrainPerSec = 28,
	-- Endurance : remonte au repos, se vide en portant (× poids de l'objet / poids de référence).
	enduranceRegenPerSec = 10,
	carryDrainPerSec = 9,
	carryRefWeight = 30, -- objet "moyen" : facteur 1 ; la statue (120) draine ~4× plus vite
	-- Items ramassés au contact (A7).
	speedItemAmount = 40,
	enduranceItemAmount = 40,
	orbRespawnSeconds = 6,
	broadcastSeconds = 0.12, -- cadence de diffusion des barres (~8 Hz)
}
