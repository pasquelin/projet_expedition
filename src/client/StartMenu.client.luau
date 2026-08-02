--!strict
-- PROJET EXPEDITION — Menu de départ + Réglages (demande propriétaire). Client, std roblox.
-- Réglages : « Inverser l'axe Y » (accessibilité) + sensibilité. Le menu est un overlay dismissable ;
-- le système de manche viendra avec MVP-1. À tester/tuner en Studio.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Settings = require(script.Parent.Settings)
local CameraController = require(script.Parent.CameraController)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Contrôles Roblox du personnage (clavier + manette) : désactivés pendant le menu (soit menu, soit jeu).
local playerScripts = player:WaitForChild("PlayerScripts")
local controls = require(playerScripts:WaitForChild("PlayerModule")):GetControls()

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

local gui = new("ScreenGui", {
	Name = "MainMenu",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})

-- Overlay principal.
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

-- Colonne de boutons (menu principal).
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

local playBtn = button("Jouer", 1)
playBtn.Parent = mainCol
local settingsBtn = button("Réglages", 2)
settingsBtn.Parent = mainCol

-- Panneau de réglages (caché par défaut).
local settingsPanel = new("Frame", {
	Name = "Settings",
	Visible = false,
	Size = UDim2.fromOffset(360, 240),
	Position = UDim2.fromScale(0.5, 0.55),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(30, 33, 40),
}, {
	new("UICorner", { CornerRadius = UDim.new(0, 10) }),
	new("UIListLayout", {
		Padding = UDim.new(0, 12),
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
}) :: Frame
settingsPanel.Parent = root

local invertBtn = button("Inverser l'axe Y : NON", 1)
invertBtn.Parent = settingsPanel
local sensLabel = new("TextLabel", {
	Text = "Sensibilité : 0.40",
	Size = UDim2.fromOffset(280, 28),
	BackgroundTransparency = 1,
	TextColor3 = TXT,
	TextSize = 18,
	Font = Enum.Font.Gotham,
	LayoutOrder = 2,
})
sensLabel.Parent = settingsPanel
local sensMinus = button("Sensibilité −", 3)
sensMinus.Parent = settingsPanel
local sensPlus = button("Sensibilité +", 4)
sensPlus.Parent = settingsPanel
local backBtn = button("Retour", 5)
backBtn.Parent = settingsPanel

-- Comportement.
local function refreshSettingsUi()
	invertBtn.Text = "Inverser l'axe Y : " .. (if Settings.get("invertY") then "OUI" else "NON")
	sensLabel.Text = string.format("Sensibilité : %.2f", Settings.get("sensitivity"))
end

-- Menu <-> jeu : soit menu (contrôles OFF, souris/manette pour l'UI), soit jeu (contrôles ON,
-- caméra custom active). Jamais les deux.
local function closeMenu()
	settingsPanel.Visible = false
	mainCol.Visible = true
	title.Visible = true
	root.Visible = false
	GuiService.SelectedObject = nil -- rend la manette au jeu
	controls:Enable() -- le personnage bouge (clavier + manette)
	CameraController.enable() -- souris + stick droit pour la caméra
end

local function openMenu()
	CameraController.disable()
	controls:Disable() -- fige le personnage pendant le menu
	root.Visible = true
	mainCol.Visible = true
	title.Visible = true
	settingsPanel.Visible = false
	GuiService.SelectedObject = playBtn -- navigation manette dans le menu
end

playBtn.Activated:Connect(closeMenu)

settingsBtn.Activated:Connect(function()
	mainCol.Visible = false
	title.Visible = false
	settingsPanel.Visible = true
	GuiService.SelectedObject = invertBtn
end)

backBtn.Activated:Connect(function()
	settingsPanel.Visible = false
	mainCol.Visible = true
	title.Visible = true
	GuiService.SelectedObject = playBtn
end)

invertBtn.Activated:Connect(function()
	Settings.set("invertY", not Settings.get("invertY")) -- lu en direct par la caméra
	refreshSettingsUi()
end)

sensMinus.Activated:Connect(function()
	Settings.set("sensitivity", math.max(0.1, Settings.get("sensitivity") - 0.05))
	refreshSettingsUi()
end)

sensPlus.Activated:Connect(function()
	Settings.set("sensitivity", math.min(1.5, Settings.get("sensitivity") + 0.05))
	refreshSettingsUi()
end)

-- Touche M : rouvrir le menu/réglages en jeu (libère la souris) ou reprendre.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		if root.Visible then
			closeMenu()
		else
			openMenu()
		end
	end
end)

gui.Parent = playerGui
refreshSettingsUi()
openMenu() -- état initial : menu ouvert, personnage figé, sélection manette active
