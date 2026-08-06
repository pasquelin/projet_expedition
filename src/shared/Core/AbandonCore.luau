--!strict
-- PROJET EXPEDITION — AbandonCore : décisions pures de l'ABANDON (quitter l'expédition en cours par un
-- portail vers le Hub, CORE §11 « quitter sans attendre l'équipe, sans pénalité »). L'abandon est
-- INDIVIDUEL et SANS MALUS : il n'invente aucune issue (MatchIssue reste fermé) — le partant est retiré des
-- comptes, MatchEndCore tranche ensuite normalement (les vivants qui sortent valident le score, §1.4).
-- SOURCE UNIQUE des deux règles (⛔ zéro littéral dispersé côté service). Zéro API Roblox.
local AbandonCore = {}

-- true ssi marcher sur ce portail doit renvoyer le joueur au Hub : il faut être DANS l'expédition (au Hub ou
-- en préparation, les portails gardent leur rôle de navigation) ET que le portail mène à la carte Hub.
function AbandonCore.shouldReturn(
	inExpedition: boolean,
	portalDest: string,
	hubName: string
): boolean
	return inExpedition and portalDest == hubName
end

-- true ssi la game n'a plus aucun participant connecté (vidée par les abandons/déconnexions) : à fermer.
function AbandonCore.shouldClose(remaining: number): boolean
	return remaining <= 0
end

return AbandonCore
