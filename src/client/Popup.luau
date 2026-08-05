--!strict
-- PROJET EXPEDITION — Popup : COMPOSANT modal RÉUTILISABLE (source UNIQUE, ⛔ zéro dup — on va s'en servir
-- partout). Bâti EXCLUSIVEMENT sur le KIT acheté (Theme.dialog = panneau ItemShop ; Theme.button) : titre
-- (style TITRE du kit), description (style lisible), 1-2 boutons d'action, voile assombrissant. Un SEUL
-- ScreenGui + un SEUL dialogue construits une fois puis RÉUTILISÉS : show() reconfigure, hide() masque.
--   • RESPONSIVE (mobile) : le panneau prend une large part de l'écran (scale) borné par UISizeConstraint
--     (min/max px) — grand sur téléphone, plafonné sur desktop/4K. (Le kit force un ratio ~carré.)
--   • Convention MANETTE (module Keys, ⛔ zéro KeyCode en dur) : le bouton PRIMAIRE reçoit le focus ->
--     CROIX (A) le valide NATIVEMENT ; ROND (Keys.BACK) déclenche la SORTIE sûre (onEscape) ; le X du kit
--     ferme aussi via onEscape. Le bouton d'ANNULATION (secondaire) est ROUGE (Config.Ui.DANGER_BG).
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
	cancel: Action?, -- bouton SECONDAIRE (rouge) : clic uniquement ; nil = un seul bouton
	onEscape: (() -> ())?, -- ROND / X : sortie sûre (défaut : simple fermeture, aucun effet)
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

-- Une popup est-elle affichée ? (utile aux autres UI pour laisser la priorité manette à la popup).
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

-- Construit la popup une seule fois (voile + dialogue du kit + 2 boutons). Idempotent.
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
	gui.DisplayOrder = 50 -- au-dessus de tout le HUD/menus
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Voile assombrissant : focalise + capte les clics hors dialogue.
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
	panel.Size = UDim2.fromScale(0.92, 0.86) -- grand (mobile) ; le kit force un ratio ~carré, borné ci-dessous
	panel.Parent = gui
	-- RESPONSIVE : plancher (petit écran) + plafond (desktop/4K) en pixels.
	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(280, 280)
	sizeC.MaxSize = Vector2.new(560, 560)
	sizeC.Parent = panel
	titleLabel = panel:FindFirstChild("ShopLabel", true) :: TextLabel?

	-- Description (style lisible : gros, centré, replié).
	msgLabel = Instance.new("TextLabel")
	msgLabel.Name = "Message"
	msgLabel.AnchorPoint = Vector2.new(0.5, 0)
	msgLabel.Position = UDim2.fromScale(0.5, 0.0)
	msgLabel.Size = UDim2.fromScale(0.96, 0.5)
	msgLabel.BackgroundTransparency = 1
	msgLabel.TextColor3 = c3(UI.TEXT)
	msgLabel.TextScaled = true
	msgLabel.TextWrapped = true
	msgLabel.Font = Enum.Font.GothamBold
	msgLabel.Text = ""
	msgLabel.Parent = dialog.body
	local mMax = Instance.new("UITextSizeConstraint")
	mMax.MaxTextSize = 24
	mMax.Parent = msgLabel

	confirmBtn = Theme.button("", c3(UI.INVITE_BG))
	confirmBtn.AnchorPoint = Vector2.new(0.5, 1)
	confirmBtn.Size = UDim2.fromScale(0.9, 0.2)
	confirmBtn.Selectable = true
	confirmBtn.Parent = dialog.body

	cancelBtn = Theme.button("", c3(UI.DANGER_BG))
	cancelBtn.AnchorPoint = Vector2.new(0.5, 1)
	cancelBtn.Position = UDim2.fromScale(0.5, 0.96)
	cancelBtn.Size = UDim2.fromScale(0.9, 0.2)
	cancelBtn.Selectable = true
	cancelBtn.Parent = dialog.body

	confirmBtn.NextSelectionDown = cancelBtn
	cancelBtn.NextSelectionUp = confirmBtn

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

	-- ROND (Keys.BACK) = sortie sûre. CROIX (A) est gérée NATIVEMENT par Roblox sur le bouton focalisé.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not gui.Enabled then
			return
		end
		if input.KeyCode == Keys.BACK then
			runAndHide(curEscape)
		end
	end)
end

-- Affiche la popup avec ses actions. Le bouton primaire prend le focus manette (validé par CROIX/A).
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
		confirmBtn.Position = UDim2.fromScale(0.5, 0.72) -- deux boutons empilés
	else
		curCancel = nil
		cancelBtn.Visible = false
		confirmBtn.Position = UDim2.fromScale(0.5, 0.9) -- un seul bouton, plus bas
	end
	gui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = confirmBtn -- focus primaire -> CROIX (A) valide
	end
end

return Popup
