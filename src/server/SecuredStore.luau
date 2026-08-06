--!strict
-- PROJET EXPEDITION — SecuredStore : butin SÉCURISÉ d'équipe (autorité serveur, R-GD-07/08), PAR GAME.
-- Total cumulatif via DepositCore (pur), + l'ARDOISE PAR JOUEUR (qui a déposé quoi) : un partant reprend sa
-- mise (`forfeit`, abandon CORE §11 — amendement de R-GD-40, cf. DepositCore). Le dépôt n'affecte JAMAIS le
-- Danger (R-GD-21). Survit à la défaite (R-GD-46). Diffuse le total aux MEMBRES. Runtime : instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DepositCore = require(ReplicatedStorage.Shared.Core.DepositCore)
local Games = require(script.Parent.Games)

local SecuredStore = {}

-- Ajoute une valeur au sécurisé de la game (dépôt/extraction), au crédit de `player`. Nouveau total.
function SecuredStore.add(g: Games.Game, player: Player, value: number): number
	if value <= 0 then
		return g.secured
	end
	g.secured = DepositCore.deposit({ total = g.secured }, value).total
	g.securedBy[player] = (g.securedBy[player] or 0) + value
	Games.fireToGame(g, "Secured", { total = g.secured })
	return g.secured
end

-- ABANDON : retire du total ce que `player` avait déposé et solde son ardoise. Retourne la part reprise
-- (0 s'il n'avait rien déposé). Diffuse le nouveau total à ceux qui restent.
function SecuredStore.forfeit(g: Games.Game, player: Player): number
	local part = g.securedBy[player] or 0
	if part <= 0 then
		return 0
	end
	g.secured = DepositCore.forfeit({ total = g.secured }, part).total
	g.securedBy[player] = nil
	Games.fireToGame(g, "Secured", { total = g.secured })
	return part
end

function SecuredStore.get(g: Games.Game): number
	return g.secured
end

return SecuredStore
