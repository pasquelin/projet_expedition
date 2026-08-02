--!strict
-- PROJET EXPEDITION — Menu de départ + Réglages (module client). Caméra Roblox PAR DÉFAUT (feeling
-- natif : épaule, transparence 1ère personne, occlusion). Le menu est un overlay : soit menu (contrôles
-- OFF, HUD masqué), soit jeu (contrôles ON, HUD visible). Invert-Y/sensibilité : réglages Roblox natifs
-- (Échap) — pas de caméra custom. `StartMenu.init(callbacks)` : onPlay/onMenu pilotent la visibilité HUD.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer

type Callbacks = { onPlay: () -> (), onMenu: () -> () }

local StartMenu = {}

local function new(class: string, props: { [string]: any }, children: { Instance }?): Instance
	local inst = Instance.new(class)
	for key, value in props do
		(inst :: any)[key] = value
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	return inst
end

local DARK = Color3.fromRGB(20, 22, 28)
local ACCENT = Color3.fromRGB(210, 180, 90)
local TXT = Color3.fromRGB(235, 235, 240)

local function button(text: string, order: number): TextButton
	return new("TextButton", {
		Text = text,
		Size = UDim2.fromOffset(280, 48),
		BackgroundColor3 = Color3.fromRGB(45, 48, 58),
		TextColor3 = TXT,
		TextSize = 20,
		Font = Enum.Font.GothamMedium,
		AutoButtonColor = true,
		LayoutOrder = order,
	}, { new("UICorner", { CornerRadius = UDim.new(0, 8) }) }) :: TextButton
end

function StartMenu.init(callbacks: Callbacks)
	local playerGui = player:WaitForChild("PlayerGui")
	-- Contrôles Roblox (clavier + manette) : figés pendant le menu (soit menu, soit jeu).
	local playerScripts = player:WaitForChild("PlayerScripts")
	local controls = require(playerScripts:WaitForChild("PlayerModule")):GetControls()

	local gui = new("ScreenGui", {
		Name = "MainMenu",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})

	local root = new("Frame", {
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.15,
	}) :: Frame
	root.Parent = gui

	local title = new("TextLabel", {
		Text = "PROJET EXPEDITION",
		Size = UDim2.fromOffset(600, 60),
		Position = UDim2.fromScale(0.5, 0.28),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		TextColor3 = ACCENT,
		TextSize = 44,
		Font = Enum.Font.GothamBold,
	})
	title.Parent = root

	local mainCol = new("Frame", {
		Name = "MainCol",
		Size = UDim2.fromOffset(280, 130),
		Position = UDim2.fromScale(0.5, 0.55),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
	}, {
		new("UIListLayout", {
			Padding = UDim.new(0, 14),
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}) :: Frame
	mainCol.Parent = root

	-- « Entraînement » = bac à sable (la seule carte pour l'instant). « Jouer » (jeu réel :
	-- PREPARATION -> EXPEDITION) viendra plus tard. Caméra/sensibilité/axe Y = réglages Roblox natifs (Échap).
	local trainBtn = button("Entraînement", 1)
	trainBtn.Selectable = true -- navigable à la manette (sélection GUI)
	trainBtn.Parent = mainCol
	local playBtn = button("Jouer (bientôt)", 2)
	playBtn.Active = false
	playBtn.AutoButtonColor = false
	playBtn.BackgroundColor3 = Color3.fromRGB(35, 37, 44)
	playBtn.TextColor3 = Color3.fromRGB(120, 120, 130)
	playBtn.Parent = mainCol

	local CONFIRM_ACTION = "MenuConfirm"

	local function closeMenu()
		ContextActionService:UnbindAction(CONFIRM_ACTION)
		root.Visible = false
		GuiService.SelectedObject = nil
		controls:Enable()
		callbacks.onPlay() -- révèle le HUD (entre dans l'entraînement)
	end

	local function openMenu()
		controls:Disable()
		root.Visible = true
		mainCol.Visible = true
		title.Visible = true
		GuiService.SelectedObject = trainBtn
		-- Manette (A) + clavier (Entrée) : voie FIABLE via ContextActionService (Sink) — l'InputBegan seul
		-- ne captait pas ButtonA (absorbé par la sélection GUI), laissant le joueur bloqué au menu.
		ContextActionService:BindAction(CONFIRM_ACTION, function(_, state)
			if state == Enum.UserInputState.Begin then
				closeMenu()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.KeyCode.ButtonA, Enum.KeyCode.Return)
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

	gui.Parent = playerGui
	openMenu() -- état initial : menu ouvert, personnage figé, HUD masqué
end

return StartMenu
