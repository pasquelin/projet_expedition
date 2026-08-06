--!strict
-- PROJET EXPEDITION — SecuredStore : butin SÉCURISÉ d'équipe (autorité serveur, R-GD-07/08), PAR GAME.
-- Total cumulatif via DepositCore (pur), IRRÉVERSIBLE (R-GD-40). Le dépôt n'affecte JAMAIS le Danger
-- (R-GD-21). Survit à la défaite (R-GD-46). Diffuse le total aux MEMBRES. Runtime : instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DepositCore = require(ReplicatedStorage.Shared.Core.DepositCore)
local Games = require(script.Parent.Games)

local SecuredStore = {}

-- Ajoute une valeur au sécurisé de la game (butin apporté au coffre). Retourne le nouveau total.
function SecuredStore.add(g: Games.Game, value: number): number
	if value <= 0 then
		return g.secured
	end
	g.secured = DepositCore.deposit({ total = g.secured }, value).total
	Games.fireToGame(g, "Secured", { total = g.secured })
	return g.secured
end

function SecuredStore.get(g: Games.Game): number
	return g.secured
end

return SecuredStore
