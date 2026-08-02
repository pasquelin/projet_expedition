--!strict
-- PROJET EXPEDITION — Menu de départ (module client). Caméra Roblox PAR DÉFAUT (feeling natif : épaule,
-- transparence 1ère personne, occlusion). Le menu est un overlay : soit menu (contrôles OFF, HUD masqué),
-- soit jeu (contrôles ON, HUD visible). Le VISUEL vient de l'asset éditable
-- ReplicatedStorage.Assets.UI.Launcher (R-RBX-15) ; ce module le clone et le PILOTE par nom (Root,
-- TrainButton, PlayButton). `StartMenu.init(callbacks)` : onPlay/onMenu pilotent la visibilité du HUD.
-- Invert-Y/sensibilité = réglages Roblox natifs (Échap). Runtime : require par instance.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local UiTemplate = require(script.Parent.UiTemplate)

local player = Players.LocalPlayer

type Callbacks = { onPlay: () -> (), onMenu: () -> () }

local StartMenu = {}

-- Couleurs du focus manette (le cadre natif ne s'affiche pas toujours) ; IDLE = couleur au repos du bouton.
local DARK = Color3.fromRGB(20, 22, 28)
local ACCENT = Color3.fromRGB(210, 180, 90)
local TXT = Color3.fromRGB(235, 235, 240)
local IDLE = Color3.fromRGB(45, 48, 58)

function StartMenu.init(callbacks: Callbacks)
	-- Contrôles Roblox (clavier + manette) : figés pendant le menu (soit menu, soit jeu).
	local playerScripts = player:WaitForChild("PlayerScripts")
	local controls = require(playerScripts:WaitForChild("PlayerModule")):GetControls()

	local gui = UiTemplate.clone("Launcher")
	local root = assert(gui:FindFirstChild("Root", true), "Root") :: Frame
	local trainBtn = assert(gui:FindFirstChild("TrainButton", true), "TrainButton") :: TextButton
	local playBtn = assert(gui:FindFirstChild("PlayButton", true), "PlayButton") :: TextButton
	-- Propriétés de COMPORTEMENT (le visuel/disabled vient de l'asset) : « Jouer » inactif, Entraînement
	-- navigable à la manette.
	playBtn.Active = false
	playBtn.AutoButtonColor = false
	trainBtn.Selectable = true

	local CONFIRM_ACTION = "MenuConfirm"

	-- Focus VISIBLE + DIAGNOSTIC : le bouton devient doré au focus manette. S'il ne dore JAMAIS, l'input
	-- manette n'atteint pas le jeu.
	trainBtn.SelectionGained:Connect(function()
		trainBtn.BackgroundColor3 = ACCENT
		trainBtn.TextColor3 = DARK
	end)
	trainBtn.SelectionLost:Connect(function()
		trainBtn.BackgroundColor3 = IDLE
		trainBtn.TextColor3 = TXT
	end)

	-- Roblox EFFAÇAIT la sélection -> aucun bouton focalisé, A n'avait rien à valider. On coupe
	-- l'auto-sélection et on RÉ-ACCROCHE trainBtn dès qu'il perd le focus tant que le menu est ouvert.
	GuiService.AutoSelectGuiEnabled = false
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if root.Visible and GuiService.SelectedObject == nil then
			GuiService.SelectedObject = trainBtn
		end
	end)

	local function closeMenu()
		ContextActionService:UnbindAction(CONFIRM_ACTION)
		root.Visible = false
		GuiService.SelectedObject = nil
		pcall(function()
			controls:Enable()
		end)
		callbacks.onPlay() -- révèle le HUD (entre dans l'entraînement)
	end

	local function openMenu()
		root.Visible = true
		-- CAS EN PREMIER : la validation marche même si un appel suivant échoue. Manette (A) + clavier
		-- (Entrée / Espace), en Sink pour capter avant tout le reste.
		ContextActionService:BindAction(CONFIRM_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				closeMenu()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.ButtonA, Enum.KeyCode.Return, Enum.KeyCode.Space)
		GuiService.SelectedObject = trainBtn
		pcall(function()
			controls:Disable()
		end)
		callbacks.onMenu() -- masque le HUD
	end

	trainBtn.Activated:Connect(closeMenu)

	UserInputService.InputBegan:Connect(function(input, processed)
		local kc = input.KeyCode
		-- Bascule du menu : clavier M (si non consommé) / manette Vue (ButtonSelect).
		if (kc == Enum.KeyCode.M and not processed) or kc == Enum.KeyCode.ButtonSelect then
			if root.Visible then
				closeMenu()
			else
				openMenu()
			end
		end
	end)

	openMenu() -- état initial : menu ouvert, personnage figé, HUD masqué
end

return StartMenu
