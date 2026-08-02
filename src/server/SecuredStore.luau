--!strict
-- PROJET EXPEDITION — SecuredStore : source UNIQUE du butin SÉCURISÉ de l'équipe (autorité serveur,
-- R-GD-07/08). Total cumulatif, IRRÉVERSIBLE (R-GD-40), via DepositCore (pur). Le dépôt n'affecte
-- JAMAIS le Danger (R-GD-21). Survit à la défaite (R-GD-46). Diffuse le total au HUD. Runtime : instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DepositCore = require(ReplicatedStorage.Shared.P0Core.DepositCore)
local Types = require(ReplicatedStorage.Shared.Types.P0Types)

local SecuredStore = {}

local secured: Types.SecuredLoot = { total = 0 }

-- Ajoute une valeur au sécurisé (dépôt/extraction). Retourne le nouveau total.
function SecuredStore.add(value: number): number
	if value <= 0 then
		return secured.total
	end
	secured = DepositCore.deposit(secured, value)
	Net.event("Secured"):FireAllClients({ total = secured.total })
	return secured.total
end

function SecuredStore.get(): number
	return secured.total
end

return SecuredStore
