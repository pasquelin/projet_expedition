--!strict
-- PROJET EXPEDITION — Cœur PUR des dégâts (§4.4, R-GD-57). Source V1 = la chute : en dessous du seuil
-- sûr, aucun dégât (marches/sauts) ; au-delà, dégâts proportionnels à la hauteur, bornés à la Vie max.
-- Déterministe, sans API Roblox : le glue (runtime) mesure la chute et applique le résultat. Testé.
local Types = require("@Shared/Types/GameTypes")

type HealthConfig = Types.HealthConfig

local DamageCore = {}

-- Dégâts d'une chute de `fallStuds` studs. 0 sous le seuil sûr ; sinon (studs − seuil) × taux, borné.
function DamageCore.fallDamage(fallStuds: number, config: HealthConfig): number
	if fallStuds <= config.safeFallStuds then
		return 0
	end
	local dmg = (fallStuds - config.safeFallStuds) * config.damagePerStud
	return math.min(dmg, config.maxHealth)
end

return DamageCore
