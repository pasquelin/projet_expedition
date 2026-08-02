--!strict
-- PROJET EXPEDITION — Fin de partie (pur, §3.2). La partie se termine quand TOUS les joueurs sont
-- « résolus » : plus aucun joueur ALIVE ni DOWNED (donc EXTRACTED/DEAD/SPECTATING). Combine extraction
-- volontaire (R-GD-45) et non-respawn (R-GD-16). Zéro API Roblox. Déterministe : ipairs sur liste ordonnée.
local MatchEndCore = {}

-- true ssi `statuses` est NON VIDE et ne contient plus aucun joueur actif (ALIVE/DOWNED).
function MatchEndCore.allResolved(statuses: { string }): boolean
	if #statuses == 0 then
		return false
	end
	for _, status in ipairs(statuses) do
		if status == "ALIVE" or status == "DOWNED" then
			return false
		end
	end
	return true
end

return MatchEndCore
