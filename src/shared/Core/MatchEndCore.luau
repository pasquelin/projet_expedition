--!strict
-- PROJET EXPEDITION — Fin de partie (pur). Deux volets :
--  · isResolved/allResolved (hérité) : « joueur sorti » = ni ALIVE ni DOWNED (spectateur minimal, §3.2).
--  · resolve(counts) : les 3 ISSUES du CORE §1.4 — extraction d'équipe / anéantissement / chrono.
-- Zéro API Roblox. Déterministe : ipairs sur liste ordonnée.
local MatchIssue = require("@Shared/Declarations/MatchIssue")

local MatchEndCore = {}

-- Comptes de l'instant (fournis par le serveur ; ce cœur ne fait que trancher). `aliveAtExit` = joueurs
-- ALIVE présents dans la zone du PORTAIL DE SORTIE.
export type EndCounts = {
	players: number,
	alive: number,
	downed: number,
	aliveAtExit: number,
	chronoLeft: number,
}

-- L'issue de fin (CORE §1.4), ou nil si la partie continue. Priorités :
--  1. EXTRACTION — au moins un vivant, AUCUN blessé (on n'abandonne pas un DOWNED), tous les vivants au
--     portail. Prime sur le chrono : atteindre la sortie « à temps » compte même à t=0.
--  2. WIPE — plus aucun joueur actif (ni ALIVE ni DOWNED) : anéantissement.
--  3. TIMEOUT — chrono écoulé.
function MatchEndCore.resolve(c: EndCounts): string?
	if c.players <= 0 then
		return nil -- aucune partie
	end
	if c.alive > 0 and c.downed == 0 and c.aliveAtExit >= c.alive then
		return MatchIssue.EXTRACTION
	end
	if c.alive == 0 and c.downed == 0 then
		return MatchIssue.WIPE
	end
	if c.chronoLeft <= 0 then
		return MatchIssue.TIMEOUT
	end
	return nil
end

-- true si le statut signifie que le joueur est « résolu » / sorti (ni ALIVE ni DOWNED) : donc
-- EXTRACTED/DEAD/SPECTATING. SOURCE UNIQUE de cette partition (⛔ zéro duplication) : lue par la fin de
-- partie (allResolved) ET par la bascule spectateur côté client (SpectatorController). §3.2, R-GD-45/16.
function MatchEndCore.isResolved(status: string): boolean
	return status ~= "ALIVE" and status ~= "DOWNED"
end

-- true ssi `statuses` est NON VIDE et ne contient plus aucun joueur actif (ALIVE/DOWNED).
function MatchEndCore.allResolved(statuses: { string }): boolean
	if #statuses == 0 then
		return false
	end
	for _, status in ipairs(statuses) do
		if not MatchEndCore.isResolved(status) then
			return false
		end
	end
	return true
end

return MatchEndCore
