--!strict
-- PROJET EXPEDITION — Fin de partie (pur, §3.2). La partie se termine quand TOUS les joueurs sont
-- « résolus » : plus aucun joueur ALIVE ni DOWNED (donc EXTRACTED/DEAD/SPECTATING). Combine extraction
-- volontaire (R-GD-45) et non-respawn (R-GD-16). Zéro API Roblox. Déterministe : ipairs sur liste ordonnée.
local MatchEndCore = {}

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
