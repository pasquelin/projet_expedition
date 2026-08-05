--!strict
-- PROJET EXPEDITION — UiTemplate : clone un ScreenGui depuis l'asset ÉDITABLE
-- ReplicatedStorage.Assets.UI (R-RBX-15) dans le PlayerGui du joueur local. Le visuel vit dans l'asset
-- (retouchable à la souris dans Studio) ; les modules HUD/menu le pilotent PAR NOM. Une seule source pour
-- le clonage (zéro duplication). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

-- Formate des secondes en « m:ss » (chrono de prépa / d'expédition). SOURCE UNIQUE du format temps.
function UiTemplate.mmss(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

return UiTemplate
