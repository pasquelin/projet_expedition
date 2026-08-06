--!strict
-- PROJET EXPEDITION — Fin de partie (pur). Deux volets :
--  · isResolved/allResolved (hérité) : « joueur sorti » = ni ALIVE ni DOWNED (spectateur minimal, §3.2).
--  · resolve(counts) : les 3 ISSUES (§1.4 amendé) — la sortie est INDIVIDUELLE (chacun s'en va par le
--    portail quand il veut, et devient spectateur) ; la partie s'arrête quand la carte est vide.
-- Zéro API Roblox. Déterministe : ipairs sur liste ordonnée.
local MatchIssue = require("@Shared/Declarations/MatchIssue")

local MatchEndCore = {}

-- Comptes de l'instant (fournis par le serveur ; ce cœur ne fait que trancher).
--  · `inMap`       = encore DANS la carte : ALIVE ou DOWNED, et pas sorti par le portail.
--  · `exitedAlive` = sortis VIVANTS par le portail (spectateurs des restants).
export type EndCounts = {
	players: number,
	inMap: number,
	exitedAlive: number,
	chronoLeft: number,
}

-- L'issue de fin, ou nil si la partie continue. Priorités :
--  1. TIMEOUT — chrono à zéro alors que quelqu'un est ENCORE dans la carte : échec, 0 point (§1.4).
--  2. plus personne dans la carte : la partie s'arrête. EXTRACTION si au moins un joueur est SORTI vivant
--     (le dernier sorti termine la partie, le butin du coffre compte) ; WIPE si tout le monde y est resté.
--  3. sinon la partie continue.
function MatchEndCore.resolve(c: EndCounts): string?
	if c.players <= 0 then
		return nil -- aucune partie
	end
	if c.chronoLeft <= 0 and c.inMap > 0 then
		return MatchIssue.TIMEOUT
	end
	if c.inMap == 0 then
		return if c.exitedAlive > 0 then MatchIssue.EXTRACTION else MatchIssue.WIPE
	end
	return nil
end

-- true si le statut signifie que le joueur est « résolu » / sorti (ni ALIVE ni DOWNED) : donc
-- DEAD/SPECTATING. SOURCE UNIQUE de cette partition (⛔ zéro duplication) : lue par la fin de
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
