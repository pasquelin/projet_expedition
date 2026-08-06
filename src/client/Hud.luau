--!strict
-- PROJET EXPEDITION — Hud : HUD de jeu façon jeu vidéo, EN CODE, responsive (tout en Scale). Style « top
-- centre » : 3 barres en ligne (Endurance/Vie/Vitesse) avec une PASTILLE D'ICÔNE teintée à la couleur de la
-- barre ; CHRONO juste dessous ; puces Danger/Kits/Sécurisé avec icône. Les icônes viennent de Config.Icons
-- (rbxassetid, teintées) — repli pastille de couleur si vide. Lecture seule. Masqué hors EXPEDITION/SCORING.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local MatchIssue = require(ReplicatedStorage.Shared.Declarations.MatchIssue)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)

local Hud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3
local player = Players.LocalPlayer

local screenGui: ScreenGui? = nil
local fills: { [string]: Frame } = {} -- barre -> Fill
local values: { [string]: TextLabel } = {} -- puce -> valeur
local chronoLabel: TextLabel
local toast: TextLabel

-- Titres d'écran de fin -> CLÉ de texte (Strings), indexés par l'issue (source unique de l'enum : MatchIssue).
local ISSUE_TITLE_KEY: { [string]: string } = {
	[MatchIssue.EXTRACTION] = "end_extraction",
	[MatchIssue.WIPE] = "end_wipe",
	[MatchIssue.TIMEOUT] = "end_timeout",
}

function Hud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

-- Une barre (Endurance/Vie/Vitesse) : pastille d'icône à gauche + jauge animée à droite (même couleur).
local function buildStatBar(
	parent: Instance,
	statKey: string,
	iconId: string,
	colorRGB: { number },
	order: number
)
	local col = c3(colorRGB)
	local unit = Instance.new("Frame")
	unit.Name = statKey
	unit.LayoutOrder = order
	unit.BackgroundTransparency = 1
	unit.Size = UDim2.fromScale(0.31, 1)
	unit.Parent = parent

	local barBg = Instance.new("Frame")
	barBg.AnchorPoint = Vector2.new(1, 0.5)
	barBg.Position = UDim2.fromScale(1, 0.5)
	barBg.Size = UDim2.fromScale(0.72, 0.44)
	barBg.BackgroundColor3 = c3(UI.BAR_BG)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	barBg.Parent = unit
	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.fromScale(0, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = col
	fill.BorderSizePixel = 0
	fill.Parent = barBg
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
	fills[statKey] = fill

	-- Pastille (à gauche, chevauche l'extrémité de la barre). Carrée via aspect (diamètre = hauteur).
	local badge = UiTemplate.badge(unit, iconId, col)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.fromScale(0, 0.5)
	badge.Size = UDim2.fromScale(1, 1)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = badge
end

-- Une puce (Danger/Kits/Sécurisé) : pastille d'icône + valeur, sur un fond arrondi sombre.
local function buildChip(
	parent: Instance,
	statKey: string,
	iconId: string,
	badgeColor: Color3,
	order: number
)
	local chip = Instance.new("Frame")
	chip.Name = statKey
	chip.LayoutOrder = order
	chip.BackgroundColor3 = c3(UI.PANEL_BG)
	chip.BackgroundTransparency = 0.3
	chip.BorderSizePixel = 0
	chip.Size = UDim2.fromScale(0.31, 1)
	chip.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = chip

	local badge = UiTemplate.badge(chip, iconId, badgeColor)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.fromScale(0.04, 0.5)
	badge.Size = UDim2.fromScale(0.8, 0.8)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = badge

	local val = Instance.new("TextLabel")
	val.Name = "Value"
	val.BackgroundTransparency = 1
	val.AnchorPoint = Vector2.new(1, 0.5)
	val.Position = UDim2.fromScale(0.94, 0.5)
	val.Size = UDim2.fromScale(0.6, 0.6)
	val.Text = "0"
	val.TextColor3 = c3(UI.TEXT)
	val.TextXAlignment = Enum.TextXAlignment.Right
	val.TextScaled = true
	val.Font = Theme.FONT_BODY
	val.Parent = chip
	local m = Instance.new("UITextSizeConstraint")
	m.MaxTextSize = 18
	m.Parent = val
	values[statKey] = val
end

local function setBar(name: string, ratio: number)
	local fill = fills[name]
	if fill then
		TweenService:Create(
			fill,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1) }
		):Play()
	end
end

local toastToken = 0
local function showToast(text: string)
	toast.Text = text
	toast.Visible = true
	toastToken += 1
	local myToken = toastToken
	task.delay(3, function()
		if toastToken == myToken then
			toast.Visible = false
		end
	end)
end

local function showEndScreen(
	gui: ScreenGui,
	p: {
		issue: string?,
		securedValue: number,
		deathPenalty: number,
		total: number,
	}
)
	local existing = gui:FindFirstChild("EndScreen")
	if existing then
		existing:Destroy()
	end
	-- Overlay plein écran (voile sombre, même convention que Popup/PartyHud) + DIALOGUE du kit (Theme.dialog)
	-- centré : le TITRE = l'issue (header FredokaOne du kit), le CORPS = le score. ⛔ plus de panneau bricolé.
	-- Voile plein écran = handle unique de l'écran de fin (⛔ un seul Frame : destroy = tout retiré).
	local screen = Theme.dimOverlay(gui)
	screen.Name = "EndScreen"

	local dialog = Theme.dialog(Loc.get(ISSUE_TITLE_KEY[p.issue or ""] or "end_over"))
	local panel = dialog.panel
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.5, 0.56)
	panel.Parent = screen
	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(320, 320)
	sizeC.MaxSize = Vector2.new(480, 420)
	sizeC.Parent = panel
	if dialog.close then
		dialog.close.Visible = false -- pas de fermeture manuelle : l'écran disparaît au changement de phase
	end

	-- Corps : liste verticale centrée (libellé « Sécurisé » + GROS total + morts + score final).
	local col = Instance.new("UIListLayout")
	col.HorizontalAlignment = Enum.HorizontalAlignment.Center
	col.VerticalAlignment = Enum.VerticalAlignment.Center
	col.SortOrder = Enum.SortOrder.LayoutOrder
	col.Padding = UDim.new(0.02, 0)
	col.Parent = dialog.body

	local function bigLine(
		text: string,
		h: number,
		maxSize: number,
		colorRGB: { number },
		font: Enum.Font,
		order: number
	)
		local l = Instance.new("TextLabel")
		l.LayoutOrder = order
		l.Size = UDim2.fromScale(0.9, h)
		l.BackgroundTransparency = 1
		l.TextColor3 = c3(colorRGB)
		l.TextScaled = true
		l.Font = font
		l.Text = text
		l.Parent = dialog.body
		local m = Instance.new("UITextSizeConstraint")
		m.MaxTextSize = maxSize
		m.Parent = l
	end

	bigLine(Loc.get("end_secured"), 0.12, 24, UI.TEXT_DIM, Theme.FONT_BODY, 0)
	bigLine(tostring(p.securedValue), 0.3, 96, UI.HIGHLIGHT, Theme.FONT_TITLE, 1)
	bigLine(
		Loc.get("end_deaths", { count = p.deathPenalty }),
		0.1,
		22,
		UI.TEXT_DIM,
		Theme.FONT_BODY,
		2
	)
	bigLine(Loc.get("end_score", { score = p.total }), 0.16, 44, UI.TEXT, Theme.FONT_TITLE, 3)
end

function Hud.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	-- Conteneur TOP-CENTRE (zone sûre : un peu sous la barre système).
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.fromScale(0.5, 0.03)
	top.Size = UDim2.fromScale(0.5, 0.2)
	top.BackgroundTransparency = 1
	top.Parent = gui
	local topList = Instance.new("UIListLayout")
	topList.FillDirection = Enum.FillDirection.Vertical
	topList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	topList.SortOrder = Enum.SortOrder.LayoutOrder
	topList.Padding = UDim.new(0.06, 0)
	topList.Parent = top
	local topMin = Instance.new("UISizeConstraint")
	topMin.MinSize = Vector2.new(320, 90)
	topMin.Parent = top

	-- (1) Les 3 barres, en ligne.
	local barsRow = Instance.new("Frame")
	barsRow.Name = "Bars"
	barsRow.LayoutOrder = 0
	barsRow.BackgroundTransparency = 1
	barsRow.Size = UDim2.fromScale(1, 0.34)
	barsRow.Parent = top
	local barsList = Instance.new("UIListLayout")
	barsList.FillDirection = Enum.FillDirection.Horizontal
	barsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barsList.VerticalAlignment = Enum.VerticalAlignment.Center
	barsList.SortOrder = Enum.SortOrder.LayoutOrder
	barsList.Padding = UDim.new(0.02, 0)
	barsList.Parent = barsRow
	buildStatBar(barsRow, "BarEndurance", Config.Icons.ENDURANCE, UI.BAR_ENDURANCE, 0)
	buildStatBar(barsRow, "BarVie", Config.Icons.VIE, UI.BAR_VIE, 1)
	buildStatBar(barsRow, "BarVitesse", Config.Icons.VITESSE, UI.BAR_VITESSE, 2)

	-- (2) Chrono, juste sous les barres.
	local chronoPill = Instance.new("Frame")
	chronoPill.Name = "Chrono"
	chronoPill.LayoutOrder = 1
	chronoPill.BackgroundColor3 = c3(UI.PANEL_BG)
	chronoPill.BackgroundTransparency = 0.25
	chronoPill.BorderSizePixel = 0
	chronoPill.Size = UDim2.fromScale(0.34, 0.24)
	chronoPill.Parent = top
	local chCorner = Instance.new("UICorner")
	chCorner.CornerRadius = UDim.new(1, 0)
	chCorner.Parent = chronoPill
	local chBadge = UiTemplate.badge(chronoPill, Config.Icons.CHRONO, c3(UI.HIGHLIGHT))
	chBadge.AnchorPoint = Vector2.new(0, 0.5)
	chBadge.Position = UDim2.fromScale(0.03, 0.5)
	chBadge.Size = UDim2.fromScale(0.82, 0.82)
	local chAspect = Instance.new("UIAspectRatioConstraint")
	chAspect.AspectRatio = 1
	chAspect.DominantAxis = Enum.DominantAxis.Height
	chAspect.Parent = chBadge
	chronoLabel = Instance.new("TextLabel")
	chronoLabel.AnchorPoint = Vector2.new(1, 0.5)
	chronoLabel.Position = UDim2.fromScale(0.94, 0.5)
	chronoLabel.Size = UDim2.fromScale(0.66, 0.66)
	chronoLabel.BackgroundTransparency = 1
	chronoLabel.Text = "--:--"
	chronoLabel.TextColor3 = c3(UI.HIGHLIGHT)
	chronoLabel.TextXAlignment = Enum.TextXAlignment.Right
	chronoLabel.TextScaled = true
	chronoLabel.Font = Theme.FONT_TITLE
	chronoLabel.Parent = chronoPill
	local chMax = Instance.new("UITextSizeConstraint")
	chMax.MaxTextSize = 26
	chMax.Parent = chronoLabel

	-- (3) Puces Danger / Kits / Sécurisé.
	local chipsRow = Instance.new("Frame")
	chipsRow.Name = "Chips"
	chipsRow.LayoutOrder = 2
	chipsRow.BackgroundTransparency = 1
	chipsRow.Size = UDim2.fromScale(1, 0.24)
	chipsRow.Parent = top
	local chipsList = Instance.new("UIListLayout")
	chipsList.FillDirection = Enum.FillDirection.Horizontal
	chipsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipsList.VerticalAlignment = Enum.VerticalAlignment.Center
	chipsList.SortOrder = Enum.SortOrder.LayoutOrder
	chipsList.Padding = UDim.new(0.02, 0)
	chipsList.Parent = chipsRow
	buildChip(chipsRow, "Danger", Config.Icons.DANGER, c3(UI.DANGER_ACCENT), 0)
	buildChip(chipsRow, "Kits", Config.Icons.KITS, c3(UI.BAR_ENDURANCE), 1)
	buildChip(chipsRow, "Secured", Config.Icons.SECURED, c3(UI.HIGHLIGHT), 2)

	-- Toast (notices / états), bas-centre.
	toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 1)
	toast.Position = UDim2.fromScale(0.5, 0.86)
	toast.Size = UDim2.fromScale(0.5, 0.06)
	toast.BackgroundColor3 = c3(UI.PANEL_BG)
	toast.BackgroundTransparency = 0.25
	toast.TextColor3 = c3(UI.TEXT)
	toast.TextScaled = true
	toast.Font = Theme.FONT_BODY
	toast.Text = ""
	toast.Visible = false
	toast.Parent = gui
	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 10)
	tCorner.Parent = toast
	local tMax = Instance.new("UITextSizeConstraint")
	tMax.MaxTextSize = 22
	tMax.Parent = toast

	-- Remotes.
	Net.event("Health").OnClientEvent:Connect(function(p: { userId: number, hp: number })
		if p.userId == player.UserId then
			setBar("BarVie", p.hp / Config.Health.maxHealth)
		end
	end)
	Net.event("Stats").OnClientEvent:Connect(function(p: { speed: number, endurance: number })
		setBar("BarVitesse", p.speed / Config.Stats.maxSpeed)
		setBar("BarEndurance", p.endurance / Config.Stats.maxEndurance)
	end)
	Net.event("Secured").OnClientEvent:Connect(function(p: { total: number })
		values.Secured.Text = tostring(p.total)
	end)
	Net.event("Danger").OnClientEvent:Connect(function(p: { level: number })
		values.Danger.Text = p.level .. "/" .. DangerCore.MAX_LEVEL
	end)
	Net.event("Kits").OnClientEvent:Connect(function(p: { count: number })
		values.Kits.Text = tostring(p.count)
	end)
	Net.event("Chrono").OnClientEvent:Connect(function(p: { seconds: number })
		chronoLabel.Text = UiTemplate.mmss(p.seconds)
	end)
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		if p.userId ~= player.UserId then
			return
		end
		if p.status == "DOWNED" then
			showToast(Loc.get("state_downed"))
		elseif p.status == "SPECTATING" then
			showToast(Loc.get("state_spectating"))
		end
	end)
	Net.event("Notice").OnClientEvent:Connect(function(p: { key: string, args: { [string]: any }? })
		showToast(Loc.get(p.key, p.args))
	end)
	-- Visible seulement si JE suis participant (attribut serveur InExpedition) ET phase EXPEDITION/SCORING —
	-- pas la phase globale partagée (sinon un joueur du Hub verrait le HUD du match d'un autre en LOCAL).
	local currentPhase = ""
	local function refreshHudVisible()
		local inExp = player:GetAttribute(Config.Expedition.IN_EXPEDITION_ATTR) == true
		Hud.setVisible(inExp and (currentPhase == "EXPEDITION" or currentPhase == "SCORING"))
	end
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		currentPhase = p.phase
		refreshHudVisible()
		if p.phase ~= "SCORING" then
			local old = gui:FindFirstChild("EndScreen")
			if old then
				old:Destroy()
			end
		end
	end)
	player
		:GetAttributeChangedSignal(Config.Expedition.IN_EXPEDITION_ATTR)
		:Connect(refreshHudVisible)
	refreshHudVisible()
	Net.event("Score").OnClientEvent:Connect(function(p: {
		issue: string?,
		securedValue: number,
		resultBonus: number,
		deathPenalty: number,
		total: number,
	})
		showEndScreen(gui, p)
	end)
end

return Hud
