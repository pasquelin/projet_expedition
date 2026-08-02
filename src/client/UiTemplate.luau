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

return UiTemplate
