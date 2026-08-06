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
	image: string?, -- OPTIONNEL : image à GAUCHE (façon pack), ex. avatar `rbxthumb://...`. nil = pas d'image
	confirm: Action, -- bouton PRIMAIRE (bleu) : focus manette, validé par CROIX (A)
	cancel: Action?, -- bouton SECONDAIRE (rouge) : à droite du primaire ; nil = un seul bouton
	onEscape: (() -> ())?, -- ROND / X : sortie sûre (défaut : simple fermeture)
}

local gui: ScreenGui
local msgLabel: TextLabel
local avatar: ImageLabel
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

	Theme.dimOverlay(gui)

	local dialog = Theme.dialog("")
	local panel = dialog.panel
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.46) -- carte compacte (le ratio du kit est désactivé par Theme.dialog)
	panel.Parent = gui
	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(320, 300) -- header assez haut pour le titre à taille fixe (cohérent avec le roster)
	sizeC.MaxSize = Vector2.new(480, 360)
	sizeC.Parent = panel
	titleLabel = panel:FindFirstChild("ShopLabel", true) :: TextLabel?

	-- Contenu qui REMPLIT le corps (⛔ plus de colonne centrée qui laissait un grand vide au-dessus) :
	-- description en HAUT (juste sous le header), rangée de boutons ANCRÉE EN BAS.
	msgLabel = Instance.new("TextLabel")
	msgLabel.Name = "Message"
	msgLabel.AnchorPoint = Vector2.new(0.5, 0)
	msgLabel.Position = UDim2.fromScale(0.5, 0.04)
	msgLabel.Size = UDim2.fromScale(0.96, 0.55)
	msgLabel.BackgroundTransparency = 1
	msgLabel.TextColor3 = c3(UI.TEXT)
	msgLabel.TextScaled = true
	msgLabel.TextWrapped = true
	msgLabel.Font = Theme.FONT_TITLE -- accroche : police de marque (source unique Theme)
	msgLabel.Text = ""
	msgLabel.Parent = dialog.body
	local mMax = Instance.new("UITextSizeConstraint")
	mMax.MaxTextSize = 32 -- description GROSSE (cf. pack)
	mMax.Parent = msgLabel
	Theme.outline(msgLabel, 2) -- contour noir (comme les textes du pack)

	-- Avatar OPTIONNEL à GAUCHE (façon pack : image encadrée sombre + texte à droite). Masqué par défaut ;
	-- activé par opts.image (Popup.show gère aussi le décalage du message). Carré (UIAspectRatioConstraint).
	avatar = Instance.new("ImageLabel")
	avatar.Name = "Avatar"
	avatar.AnchorPoint = Vector2.new(0, 0.5)
	avatar.Position = UDim2.fromScale(0.05, 0.3)
	avatar.Size = UDim2.fromScale(0.34, 0.5)
	avatar.BackgroundColor3 = c3(UI.CARD_BG)
	avatar.ScaleType = Enum.ScaleType.Fit
	avatar.Visible = false
	avatar.Parent = dialog.body
	local aAspect = Instance.new("UIAspectRatioConstraint")
	aAspect.AspectRatio = 1
	aAspect.DominantAxis = Enum.DominantAxis.Height
	aAspect.Parent = avatar
	local aCorner = Instance.new("UICorner")
	aCorner.CornerRadius = UDim.new(0, 12)
	aCorner.Parent = avatar
	local aStroke = Instance.new("UIStroke")
	aStroke.Color = c3(UI.CARD_STROKE)
	aStroke.Thickness = 2
	aStroke.Parent = avatar

	-- Rangée de boutons HORIZONTALE (primaire à gauche, annuler à droite), ANCRÉE EN BAS du corps.
	local buttonsRow = Instance.new("Frame")
	buttonsRow.Name = "Buttons"
	buttonsRow.AnchorPoint = Vector2.new(0.5, 1)
	buttonsRow.Position = UDim2.fromScale(0.5, 1)
	buttonsRow.Size = UDim2.new(0.96, 0, 0, Theme.BUTTON_HEIGHT)
	buttonsRow.BackgroundTransparency = 1
	buttonsRow.Parent = dialog.body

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
	if opts.image then
		avatar.Image = opts.image
		avatar.Visible = true
		msgLabel.AnchorPoint = Vector2.new(1, 0) -- message décalé à DROITE de l'avatar
		msgLabel.Position = UDim2.fromScale(0.98, 0.06)
		msgLabel.Size = UDim2.fromScale(0.56, 0.5)
	else
		avatar.Visible = false
		msgLabel.AnchorPoint = Vector2.new(0.5, 0) -- message pleine largeur (défaut)
		msgLabel.Position = UDim2.fromScale(0.5, 0.04)
		msgLabel.Size = UDim2.fromScale(0.96, 0.55)
	end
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
