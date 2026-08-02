--!strict
-- PROJET EXPEDITION — Helpers de construction greybox (runtime Roblox). Tout Anchored (R-RBX-09).
-- Code RUNTIME (std roblox) : require par instance, pas d'alias @Shared. Couture Model->MeshPart :
-- remplacer une Part par un MeshPart ici ne touche aucune logique de jeu (Spec 0 §6).
local Build = {}

function Build.part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in props do
		(p :: any)[key] = value
	end
	return p
end

return Build
