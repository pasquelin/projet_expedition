--!strict
-- PROJET EXPEDITION — Dépôt au camp (doc §5). TRANSPORTÉ -> SÉCURISÉ. N'affecte JAMAIS le Danger
-- (R-GD-21). Le sécurisé survit à la défaite (R-GD-46). Pur, zéro Roblox.
-- ⚠️ AMENDEMENT (décision propriétaire) : le dépôt n'est plus totalement irréversible (R-GD-40). Un joueur
-- qui ABANDONNE en cours d'expédition (portail vers le Hub, CORE §11) emporte sa mise : `forfeit` retire du
-- total d'équipe ce QU'IL avait déposé. Personne d'autre ne peut retirer quoi que ce soit.
local Types = require("@Shared/Types/GameTypes")

type SecuredLoot = Types.SecuredLoot

local DepositCore = {}

-- Verse la valeur portée au butin sécurisé. Retourne un NOUVEau total (immuable).
function DepositCore.deposit(secured: SecuredLoot, carriedValue: number): SecuredLoot
	return { total = secured.total + carriedValue }
end

-- Retire du total la part d'un partant (abandon). Jamais négatif : un total ne peut pas descendre sous 0,
-- même si la comptabilité par joueur dérivait. Immuable.
function DepositCore.forfeit(secured: SecuredLoot, playerValue: number): SecuredLoot
	return { total = math.max(0, secured.total - playerValue) }
end

return DepositCore
