--!strict
-- PROJET EXPEDITION — UiFocusLock : garde UNIQUE qui BLOQUE les contrôles du personnage (déplacement + saut)
-- tant qu'un élément d'UI a le FOCUS (GuiService.SelectedObject ≠ nil) — menu de rôles, barre de droite,
-- popups… Sinon, à la manette, CROIX (valider le bouton sélectionné) déclenche AUSSI le saut (ButtonA), et le
-- stick déplace le perso en arrière-plan. On désactive les Controls du PlayerModule (le perso ne bouge plus /
-- ne saute plus ; la caméra reste libre) et on les réactive dès que le focus est relâché. ⛔ un seul garde.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local UiFocusLock = {}

function UiFocusLock.init()
	local player = Players.LocalPlayer
	local playerScripts = player:WaitForChild("PlayerScripts")
	local PlayerModule = require(playerScripts:WaitForChild("PlayerModule")) :: any
	local controls = PlayerModule:GetControls()

	local locked = false
	local function apply()
		local shouldLock = GuiService.SelectedObject ~= nil
		if shouldLock == locked then
			return
		end
		locked = shouldLock
		if shouldLock then
			controls:Disable() -- focus UI : plus de déplacement ni de saut (Croix ne fait plus sauter)
		else
			controls:Enable()
		end
	end

	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(apply)
	apply()
end

return UiFocusLock
