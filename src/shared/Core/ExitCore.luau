--!strict
-- PROJET EXPEDITION — ExitCore : décision pure de la SORTIE (§1.4 amendé). Dans une carte de match, marcher
-- dans le `Portal` qui mène au Hub fait QUITTER l'expédition : le joueur devient spectateur de ceux qui
-- restent, et le DERNIER sorti termine la partie. Ce n'est pas un abandon : c'est le but du jeu — sortir
-- avec ce qu'on a mis dans le coffre. SOURCE UNIQUE de la règle « ce contact fait-il sortir ? ». Zéro Roblox.
local GamePhase = require("@Shared/Declarations/GamePhase")

local ExitCore = {}

-- Ce que le serveur sait au moment du contact. `gameDest` = la carte de la game du joueur ; `mapName` = la
-- carte où le portail est posé. Les deux diffèrent quand plusieurs games tournent dans le même serveur.
export type ExitCheck = {
	active: boolean,
	phase: string,
	gameDest: string,
	mapName: string,
}

-- true ssi ce contact doit faire sortir le joueur : sa game doit TOURNER, être en EXPÉDITION, et être celle
-- de CETTE carte (sinon on traverse le portail d'une autre partie). La destination du portail, elle, est
-- filtrée une fois pour toutes au câblage (⛔ on ne câble que les portails qui mènent au Hub).
function ExitCore.shouldExit(c: ExitCheck): boolean
	return c.active and c.phase == GamePhase.EXPEDITION and c.gameDest == c.mapName
end

return ExitCore
