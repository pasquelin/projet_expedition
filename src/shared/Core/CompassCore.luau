--!strict
-- PROJET EXPEDITION — CompassCore : projection d'un relèvement sur le ruban de la boussole (CORE §7). PUR,
-- déterministe, sans API Roblox : ne reçoit que des nombres (radians). La conversion « position monde ->
-- caps » vit dans la coquille client (Compass.luau). Repère : 0 = bord gauche, 0.5 = droit devant, 1 = bord
-- droit ; une cible hors du champ visible est clampée au bord (le camp reste toujours trouvable).
local CompassCore = {}

export type Marker = { x: number, clamped: boolean }

-- Ramène un angle (radians) dans (-π, π]. Le % de Lua prend le signe du diviseur (positif) : sûr pour les
-- entrées négatives ou > 2π.
local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Position du marqueur pour une cible de cap absolu `targetBearing`, vue depuis un regard de cap `cameraYaw`,
-- avec un champ total `fovRad`. Seul l'ÉCART des deux caps compte (repère absolu indifférent).
function CompassCore.markerX(cameraYaw: number, targetBearing: number, fovRad: number): Marker
	local rel = wrap(targetBearing - cameraYaw)
	local half = fovRad / 2
	local x = math.clamp(0.5 + rel / fovRad, 0, 1)
	return { x = x, clamped = math.abs(rel) > half }
end

return CompassCore
