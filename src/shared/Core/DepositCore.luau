--!strict
-- PROJET EXPEDITION — Dépôt AU COFFRE (doc §5). TRANSPORTÉ -> SÉCURISÉ, irréversible (R-GD-40).
-- N'affecte JAMAIS le Danger (R-GD-21). Le sécurisé survit à la défaite (R-GD-46). Pur, zéro Roblox.
local Types = require("@Shared/Types/GameTypes")

type SecuredLoot = Types.SecuredLoot

local DepositCore = {}

-- Verse la valeur portée au butin sécurisé. Retourne un NOUVEau total (immuable).
function DepositCore.deposit(secured: SecuredLoot, carriedValue: number): SecuredLoot
	return { total = secured.total + carriedValue }
end

return DepositCore
