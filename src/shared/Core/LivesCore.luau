--!strict
-- PROJET EXPEDITION — Budget de vies (pur, CORE §2.2). Une MORT RÉELLE consomme une vie : s'il en reste,
-- réapparition au camp ; à 0, la mort suivante fait passer SPECTATEUR. SOURCE UNIQUE de cette règle
-- (le serveur applique le respawn/spectateur ; ici on ne décide QUE respawn vs spectateur). Zone PURE.
local LivesCore = {}

-- Résout une mort réelle selon les vies RESTANTES avant la mort.
--   respawn=true  -> réapparition au camp, `livesLeft` vies restantes (décrémentées).
--   respawn=false -> vies épuisées : le joueur passe SPECTATEUR.
function LivesCore.onDeath(lives: number): { respawn: boolean, livesLeft: number }
	if lives > 0 then
		return { respawn = true, livesLeft = lives - 1 }
	end
	return { respawn = false, livesLeft = 0 }
end

return LivesCore
