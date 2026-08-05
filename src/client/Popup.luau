--!strict
-- PROJET EXPEDITION — Popup : COMPOSANT modal RÉUTILISABLE (source UNIQUE, ⛔ zéro dup). Bâti EXCLUSIVEMENT
-- sur le KIT acheté (Theme.dialog = panneau ItemShop ; Theme.button) : titre (style du kit), description et
-- 1-2 boutons d'action SUR LA MÊME LIGNE, groupés au CENTRE (pas de grands vides). Un SEUL ScreenGui + un
-- SEUL dialogue construits une fois puis RÉUTILISÉS : show() reconfigure, hide() masque.
--   • Compact/responsive : panneau borné (UISizeConstraint) ; le kit force un ratio ~carré.
--   • Manette (module Keys) : le bouton PRIMAIRE reçoit le focus -> CROIX (A) le valide NATIVEMENT ; ROND
--     (Keys.BACK) déclenche la sortie sûre (onEscape) ; le X du kit ferme aussi via onEscape.
--   • Le bouton d'ANNULATION (secondaire) est ROUGE (Config.Ui.DANGER_BG).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)
local Keys = require(script.Parent.Keys)

local Popup = {}

local c3 = UiTemplate.color3
local UI = Config.Ui

export type Action = { text: string, fn: (() -> ())? }
export type Options = {
	title: string,
	message: string,
	confirm: Action, -- bouton PRIMAIRE (bleu) : focus manette, validé par CROIX (A)
	cancel: Action?, -- bouton SECONDAIRE (rouge) : à droite du primaire ; nil = un seul bouton
	onEscape: (() -> ())?, -- ROND / X : sortie sûre (défaut : simple fermeture)
}

local gui: ScreenGui
local msgLabel: TextLabel
local confirmBtn: TextButton
local cancelBtn: TextButton
local curConfirm: (() -> ())? = nil
local curCancel: (() -> ())? = nil
local curEscape: (() -> ())? = nil
local titleLabel: TextLabel?
local started = false

local function hide()
	if not started then
		return
	end
	gui.Enabled = false
	curConfirm, curCancel, curEscape = nil, nil, nil
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
		GuiService.SelectedObject = nil
	end
end
Popup.hide = hide

function Popup.isOpen(): boolean
	return started and gui.Enabled
end

-- Ferme la popup PUIS exécute l'action (ordre important : l'action peut ré-ouvrir une popup).
local function runAndHide(fn: (() -> ())?)
	hide()
	if fn then
		fn()
	end
end

function Popup.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	gui = Instance.new("ScreenGui")
	gui.Name = "Popup"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 50
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Active = true
	dim.Parent = gui

	local dialog = Theme.dialog("")
	local panel = dialog.panel
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.46) -- carte compacte (le ratio du kit est désactivé par Theme.dialog)
	panel.Parent = gui
	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(320, 230)
	sizeC.MaxSize = Vector2.new(480, 340)
	sizeC.Parent = panel
	titleLabel = panel:FindFirstChild("ShopLabel", true) :: TextLabel?

	-- Colonne de contenu CENTRÉE (description + rangée de boutons) : pas de grands vides.
	local column = Instance.new("Frame")
	column.Name = "Column"
	column.AnchorPoint = Vector2.new(0.5, 0.5)
	column.Position = UDim2.fromScale(0.5, 0.5)
	column.Size = UDim2.fromScale(0.92, 0.86)
	column.BackgroundTransparency = 1
	column.Parent = dialog.body
	local colList = Instance.new("UIListLayout")
	colList.FillDirection = Enum.FillDirection.Vertical
	colList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	colList.VerticalAlignment = Enum.VerticalAlignment.Center
	colList.Padding = UDim.new(0, 16)
	colList.SortOrder = Enum.SortOrder.LayoutOrder
	colList.Parent = column

	msgLabel = Instance.new("TextLabel")
	msgLabel.Name = "Message"
	msgLabel.Size = UDim2.new(1, 0, 0, 96)
	msgLabel.LayoutOrder = 1
	msgLabel.BackgroundTransparency = 1
	msgLabel.TextColor3 = c3(UI.TEXT)
	msgLabel.TextScaled = true
	msgLabel.TextWrapped = true
	msgLabel.Font = Enum.Font.FredokaOne -- police ronde/grasse (esprit du pack)
	msgLabel.Text = ""
	msgLabel.Parent = column
	local mMax = Instance.new("UITextSizeConstraint")
	mMax.MaxTextSize = 32 -- description GROSSE (cf. pack)
	mMax.Parent = msgLabel
	local mStroke = Instance.new("UIStroke") -- contour noir (comme les textes du pack)
	mStroke.Color = Color3.new(0, 0, 0)
	mStroke.Thickness = 2
	mStroke.Parent = msgLabel

	-- Rangée de boutons HORIZONTALE (primaire à gauche, annuler à droite) — hauteur STANDARD (composant).
	local buttonsRow = Instance.new("Frame")
	buttonsRow.Name = "Buttons"
	buttonsRow.Size = UDim2.new(1, 0, 0, Theme.BUTTON_HEIGHT)
	buttonsRow.LayoutOrder = 2
	buttonsRow.BackgroundTransparency = 1
	buttonsRow.Parent = column

	confirmBtn = Theme.button("", c3(UI.INVITE_BG))
	confirmBtn.AnchorPoint = Vector2.new(0, 0.5)
	confirmBtn.Position = UDim2.fromScale(0, 0.5)
	confirmBtn.Size = UDim2.fromScale(0.48, 1)
	confirmBtn.Selectable = true
	confirmBtn.Parent = buttonsRow

	cancelBtn = Theme.button("", c3(UI.DANGER_BG))
	cancelBtn.AnchorPoint = Vector2.new(1, 0.5)
	cancelBtn.Position = UDim2.fromScale(1, 0.5)
	cancelBtn.Size = UDim2.fromScale(0.48, 1)
	cancelBtn.Selectable = true
	cancelBtn.Parent = buttonsRow

	confirmBtn.NextSelectionRight = cancelBtn
	cancelBtn.NextSelectionLeft = confirmBtn

	confirmBtn.Activated:Connect(function()
		runAndHide(curConfirm)
	end)
	cancelBtn.Activated:Connect(function()
		runAndHide(curCancel)
	end)
	if dialog.close then
		dialog.close.Activated:Connect(function()
			runAndHide(curEscape)
		end)
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not gui.Enabled then
			return
		end
		if input.KeyCode == Keys.BACK then
			runAndHide(curEscape)
		end
	end)
end

function Popup.show(opts: Options)
	Popup.start()
	if titleLabel then
		titleLabel.Text = opts.title
	end
	msgLabel.Text = opts.message
	curConfirm = opts.confirm.fn
	Theme.setText(confirmBtn, opts.confirm.text)
	curEscape = opts.onEscape
	if opts.cancel then
		curCancel = opts.cancel.fn
		Theme.setText(cancelBtn, opts.cancel.text)
		cancelBtn.Visible = true
		confirmBtn.AnchorPoint = Vector2.new(0, 0.5)
		confirmBtn.Position = UDim2.fromScale(0, 0.5)
		confirmBtn.Size = UDim2.fromScale(0.48, 1) -- deux boutons côte à côte
	else
		curCancel = nil
		cancelBtn.Visible = false
		confirmBtn.AnchorPoint = Vector2.new(0.5, 0.5)
		confirmBtn.Position = UDim2.fromScale(0.5, 0.5)
		confirmBtn.Size = UDim2.fromScale(0.6, 1) -- un seul bouton, centré
	end
	gui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = confirmBtn -- focus primaire -> CROIX (A) valide
	end
end

return Popup
