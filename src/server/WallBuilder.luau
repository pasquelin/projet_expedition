--!strict
-- PROJET EXPEDITION — WallBuilder : pose des MURS UNIFORMES (même style) autour de CHAQUE carte de
-- Workspace.Maps, au chargement. LIT la boîte englobante RÉELLE du contenu de chaque carte (hors murs) —
-- donc suit les déplacements/édits du propriétaire — puis retire les anciens murs (unifie) et construit 4
-- murs de périmètre identiques. NE TOUCHE PAS aux fichiers .rbxmx (généré au runtime). Autorité serveur.
-- Runtime : require par instance.
local Workspace = game:GetService("Workspace")

local WallBuilder = {}

-- Style UNIFORME des murs (identique sur toutes les cartes) [À CALIBRER].
local HEIGHT = 25
local THICK = 2
local MARGIN = 2 -- petit dégagement entre le contenu et le mur
local COLOR = Color3.fromRGB(70, 74, 86)

local function isWall(inst: Instance): boolean
	local n = string.lower(inst.Name)
	return string.find(n, "wall") ~= nil or string.find(n, "mur") ~= nil
end

-- Boîte englobante (AABB) du contenu de la carte, EN IGNORANT les murs (sinon elle grossit sans fin).
local function contentBounds(map: Instance): (Vector3?, Vector3?)
	local lo: Vector3? = nil
	local hi: Vector3? = nil
	for _, part in ipairs(map:GetDescendants()) do
		if part:IsA("BasePart") and not isWall(part) then
			local pMin = part.Position - part.Size / 2
			local pMax = part.Position + part.Size / 2
			if not lo then
				lo, hi = pMin, pMax
			else
				lo = Vector3.new(
					math.min(lo.X, pMin.X),
					math.min(lo.Y, pMin.Y),
					math.min(lo.Z, pMin.Z)
				)
				hi = Vector3.new(
					math.max(hi.X, pMax.X),
					math.max(hi.Y, pMax.Y),
					math.max(hi.Z, pMax.Z)
				)
			end
		end
	end
	return lo, hi
end

local function makeWall(parent: Instance, name: string, cframe: CFrame, size: Vector3)
	local w = Instance.new("Part")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cframe
	w.Color = COLOR
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Parent = parent
end

local function buildForMap(map: Instance)
	if not map:IsA("Model") then
		return
	end
	-- Retirer TOUS les murs existants (les miens comme ceux du propriétaire) pour unifier.
	for _, part in ipairs(map:GetDescendants()) do
		if part:IsA("BasePart") and isWall(part) then
			part:Destroy()
		end
	end
	local lo, hi = contentBounds(map)
	if not (lo and hi) then
		return
	end
	lo = lo - Vector3.new(MARGIN, 0, MARGIN)
	hi = hi + Vector3.new(MARGIN, 0, MARGIN)
	local cx = (lo.X + hi.X) / 2
	local cz = (lo.Z + hi.Z) / 2
	local wy = lo.Y + HEIGHT / 2 -- base des murs au niveau du point le plus bas du contenu
	local lenX = (hi.X - lo.X) + THICK * 2
	local lenZ = (hi.Z - lo.Z)
	makeWall(map, "Mur_Nord", CFrame.new(cx, wy, hi.Z), Vector3.new(lenX, HEIGHT, THICK))
	makeWall(map, "Mur_Sud", CFrame.new(cx, wy, lo.Z), Vector3.new(lenX, HEIGHT, THICK))
	makeWall(map, "Mur_Est", CFrame.new(hi.X, wy, cz), Vector3.new(THICK, HEIGHT, lenZ))
	makeWall(map, "Mur_Ouest", CFrame.new(lo.X, wy, cz), Vector3.new(THICK, HEIGHT, lenZ))
end

-- Construit les murs uniformes sur toutes les cartes présentes.
function WallBuilder.buildAll()
	local maps = Workspace:FindFirstChild("Maps")
	if not maps then
		return
	end
	for _, map in ipairs(maps:GetChildren()) do
		buildForMap(map)
	end
end

return WallBuilder
