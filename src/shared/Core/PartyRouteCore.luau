--!strict
-- PROJET EXPEDITION — PartyRouteCore : décision du flux « entrer dans un portail de monde » (brique 3,
-- design §6/§9). PUR, déterministe, sans API Roblox : à partir de (suis-je en équipe ?, état de la partie
-- en cours de l'équipe, map visée = même/autre), renvoie l'ACTION que le serveur HUB exécutera. Le transport
-- (réserver/téléporter) vit dans la coquille (HubGateway/Transport), jamais ici.
local PartyRouteCore = {}

export type GameState = "NONE" | "PREPARATION" | "EXPEDITION"
export type Action =
	"GO_SOLO" -- pas d'équipe -> sa propre salle réservée
	| "GO_REFERENT" -- équipe sans partie -> réserve + prépa (devient référent)
	| "JOIN_PREP" -- rejoint la préparation de l'équipe (même map)
	| "POPUP_JOIN_OR_LEAVE" -- prépa équipe sur autre map -> Rejoindre / Quitter
	| "POPUP_LEAVE_OR_CANCEL" -- équipe en EXPÉDITION (même OU autre map) -> Quitter / Annuler

-- `inParty` : le joueur est dans une équipe. `gameState` : état de LA partie en cours de l'équipe. `sameMap` :
-- la map visée est celle de la partie en cours (indifférent si gameState == NONE).
function PartyRouteCore.decide(inParty: boolean, gameState: GameState, sameMap: boolean): Action
	if not inParty then
		return "GO_SOLO"
	end
	if gameState == "NONE" then
		return "GO_REFERENT"
	elseif gameState == "PREPARATION" then
		return if sameMap then "JOIN_PREP" else "POPUP_JOIN_OR_LEAVE"
	else -- EXPEDITION : on ne rejoint jamais une expédition en cours -> toujours proposer Quitter / Annuler
		-- (même sur SA map : sinon « rien ne se passe » ; l'attente passive n'apportait rien vs annuler).
		return "POPUP_LEAVE_OR_CANCEL"
	end
end

return PartyRouteCore
