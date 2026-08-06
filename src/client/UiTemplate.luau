--!strict
-- PROJET EXPEDITION — UiTemplate : clone un ScreenGui depuis l'asset ÉDITABLE
-- ReplicatedStorage.Assets.UI (R-RBX-15) dans le PlayerGui du joueur local. Le visuel vit dans l'asset
-- (retouchable à la souris dans Studio) ; les modules HUD/menu le pilotent PAR NOM. Une seule source pour
-- le clonage (zéro duplication). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local UiTemplate = {}

-- Clone l'écran `name` de assets/ui/ dans le PlayerGui et le renvoie.
function UiTemplate.clone(name: string): ScreenGui
	local root = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("UI")
	local template = root:WaitForChild(name)
	local gui = template:Clone() :: ScreenGui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

-- Cherche un descendant nommé (récursif) et échoue FORT s'il manque : sur une UI pilotée par nom, un
-- élément renommé/supprimé à la souris doit lever une erreur nommée tôt, jamais un nil silencieux.
function UiTemplate.find(container: Instance, name: string): Instance
	return assert(
		container:FindFirstChild(name, true),
		"UiTemplate : élément UI introuvable — " .. name
	)
end

-- Convertit un TRIPLET RGB de Config (nombres purs, zone pure) en Color3. SOURCE UNIQUE de cette conversion
-- (⛔ zéro duplication de `Color3.fromRGB(rgb[1], rgb[2], rgb[3])` dans chaque écran).
function UiTemplate.color3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

-- Couleur d'accent d'un RÔLE (Config.Roles.RGB) avec repli neutre (Config.Ui.TEXT_NEUTRAL) pour un rôle
-- vide/inconnu. SOURCE UNIQUE du mapping rôle -> Color3 (⛔ zéro duplication : HUD tête, boussole, prépa).
function UiTemplate.roleColor(role: string): Color3
	local rgb = Config.Roles.RGB[role]
	return UiTemplate.color3(if rgb then rgb else Config.Ui.TEXT_NEUTRAL)
end

-- Formate des secondes en « m:ss » (chrono de prépa / d'expédition). SOURCE UNIQUE du format temps.
function UiTemplate.mmss(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Pastille ronde avec l'icône (blanche) teintée à `color`. Si `iconId` est vide -> pastille de couleur seule
-- (repli). SOURCE UNIQUE de la pastille d'icône (HUD + boussole) — ⛔ zéro duplication.
local BADGE_STROKE = Color3.fromRGB(15, 16, 22)
local WHITE = Color3.fromRGB(255, 255, 255)

-- Barre-jauge « pilule » stylée du jeu : fond arrondi sombre + remplissage coloré arrondi + REFLET (gloss).
-- ⛔ SOURCE UNIQUE du style de barre (zéro duplication : HUD Endurance/Vie/Vitesse ET mini-barre de vie au
-- dessus des joueurs). L'appelant place `barBg` (Anchor/Position/Size) et anime `fill.Size` (Scale X 0..1).
function UiTemplate.bar(parent: Instance, fillColor: Color3): (Frame, Frame)
	local barBg = Instance.new("Frame")
	barBg.Name = "BarBg"
	barBg.BackgroundColor3 = UiTemplate.color3(Config.Ui.BAR_BG)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = barBg
	barBg.Parent = parent

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.fromScale(0, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.new(0.78, 0.78, 0.78)),
	})
	gloss.Parent = fill
	fill.Parent = barBg
	return barBg, fill
end

function UiTemplate.badge(
	parent: Instance,
	iconId: string,
	color: Color3,
	iconScale: number?
): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.BackgroundColor3 = color
	badge.BorderSizePixel = 0
	badge.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = BADGE_STROKE
	stroke.Thickness = 2
	stroke.Parent = badge
	if iconId ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		local fill = iconScale or 0.78 -- remplissage de l'icône (défaut 0.78) ; l'appelant peut le réduire
		img.Size = UDim2.fromScale(fill, fill)
		img.Image = iconId
		img.ImageColor3 = WHITE
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 4
		img.Parent = badge
	end
	badge.Parent = parent
	return badge
end

return UiTemplate
