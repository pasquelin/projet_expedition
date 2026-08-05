--!strict
-- PROJET EXPEDITION — Préparation (pur, CORE §1.3 / §6). Décision de LANCEMENT de l'expédition, isolée de
-- toute API Roblox pour être prouvable sous Lune. Le serveur (PrepFlow) tient les comptes (présents/ready,
-- chrono) ; ce cœur ne décide QUE « part-on ? ». SOURCE UNIQUE de la règle de départ (⛔ zéro duplication).
-- Zone PURE. Déterministe.
local PrepCore = {}

-- Faut-il lancer l'expédition maintenant ?
--   `present`     : nombre de joueurs dans la salle de préparation (l'équipe).
--   `ready`       : nombre d'entre eux entrés dans le portail vers la game (prêts).
--   `secondsLeft` : secondes restantes au chrono de préparation (secours).
-- Règle (CORE §1.3, décisions du 2026-08-05) : on part dès que TOUS les présents sont prêts, OU quand le
-- chrono tombe à zéro. Jamais avec zéro joueur (rien à lancer).
function PrepCore.shouldLaunch(present: number, ready: number, secondsLeft: number): boolean
	if present <= 0 then
		return false
	end
	return ready >= present or secondsLeft <= 0
end

return PrepCore
