--!strict
-- PROJET EXPEDITION — ExitCore : décision pure de la SORTIE (CORE §1.4 amendé). Dans une carte de match,
-- marcher dans le `Portal` (Destination = la carte Hub) fait QUITTER l'expédition : le joueur devient
-- spectateur de ceux qui restent, et le DERNIER sorti termine la partie. Ce n'est pas un abandon : c'est
-- le but du jeu — sortir avec ce qu'on a mis dans le coffre. SOURCE UNIQUE de la règle. Zéro API Roblox.
local ExitCore = {}

-- true ssi marcher sur ce portail doit faire sortir le joueur : il faut être DANS l'expédition (au Hub ou
-- en préparation, les portails gardent leur rôle de navigation) ET que le portail mène à la carte Hub.
function ExitCore.shouldExit(inExpedition: boolean, portalDest: string, hubName: string): boolean
	return inExpedition and portalDest == hubName
end

return ExitCore
