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
local UiTemplate = require(script.Parent.UiTemplate)

local Hud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3
local player = Players.LocalPlayer
local WHITE = Color3.fromRGB(255, 255, 255)

local screenGui: ScreenGui? = nil
local fills: { [string]: Frame } = {} -- barre -> Fill
local values: { [string]: TextLabel } = {} -- puce -> valeur
local chronoLabel: TextLabel
local toast: TextLabel

local ISSUE_TITLE: { [string]: string } = {
	EXTRACTION = "EXTRACTED — LOOT SECURED",
	WIPE = "TEAM WIPED — 0",
	TIMEOUT = "OUT OF TIME — 0",
}

function Hud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

-- Pastille ronde avec l'icône (blanche) teintée. Si `iconId` est vide -> pastille de couleur seule (repli).
local function buildBadge(parent: Instance, iconId: string, badgeColor: Color3): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.BackgroundColor3 = badgeColor
	badge.BorderSizePixel = 0
	badge.ZIndex = 3
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(15, 16, 22)
	stroke.Thickness = 2
	stroke.Parent = badge
	if iconId ~= "" then
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.fromScale(0.5, 0.5)
		img.Size = UDim2.fromScale(0.62, 0.62)
		img.Image = iconId
		img.ImageColor3 = WHITE
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 4
		img.Parent = badge
	end
	badge.Parent = parent
	return badge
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
	local badge = buildBadge(unit, iconId, col)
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

	local badge = buildBadge(chip, iconId, badgeColor)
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
	val.Font = Enum.Font.GothamBold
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
	local screen = Instance.new("Frame")
	screen.Name = "EndScreen"
	screen.Size = UDim2.fromScale(1, 1)
	screen.BackgroundColor3 = c3(UI.PANEL_BG)
	screen.BackgroundTransparency = 0.1
	screen.ZIndex = 10
	screen.Parent = gui
	local col = Instance.new("UIListLayout")
	col.HorizontalAlignment = Enum.HorizontalAlignment.Center
	col.VerticalAlignment = Enum.VerticalAlignment.Center
	col.Padding = UDim.new(0.01, 0)
	col.Parent = screen

	local function bigLine(
		text: string,
		h: number,
		maxSize: number,
		colorRGB: { number },
		order: number
	)
		local l = Instance.new("TextLabel")
		l.LayoutOrder = order
		l.Size = UDim2.fromScale(0.8, h)
		l.BackgroundTransparency = 1
		l.TextColor3 = c3(colorRGB)
		l.TextScaled = true
		l.Font = Enum.Font.GothamBold
		l.Text = text
		l.ZIndex = 11
		l.Parent = screen
		local m = Instance.new("UITextSizeConstraint")
		m.MaxTextSize = maxSize
		m.Parent = l
	end

	bigLine(ISSUE_TITLE[p.issue or ""] or "MATCH OVER", 0.06, 34, UI.HIGHLIGHT, 0)
	bigLine("BUTIN SÉCURISÉ", 0.05, 24, UI.TEXT_DIM, 1)
	bigLine(tostring(p.securedValue), 0.16, 96, UI.HIGHLIGHT, 2)
	bigLine("Morts : " .. p.deathPenalty, 0.04, 22, UI.TEXT_DIM, 3)
	bigLine("SCORE : " .. p.total, 0.07, 44, UI.TEXT, 4)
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
	local chBadge = buildBadge(chronoPill, Config.Icons.CHRONO, c3(UI.HIGHLIGHT))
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
	chronoLabel.Font = Enum.Font.GothamBold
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
	buildChip(chipsRow, "Danger", Config.Icons.DANGER, Color3.fromRGB(235, 110, 60), 0)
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
	toast.Font = Enum.Font.GothamBold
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
		values.Danger.Text = p.level .. "/5"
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
			showToast("🩸 BLESSÉ — relève-toi avant l'hémorragie")
		elseif p.status == "SPECTATING" then
			showToast("☠ Vies épuisées — spectateur")
		end
	end)
	Net.event("Notice").OnClientEvent:Connect(function(p: { text: string })
		showToast(p.text)
	end)
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		Hud.setVisible(p.phase == "EXPEDITION" or p.phase == "SCORING")
		if p.phase ~= "SCORING" then
			local old = gui:FindFirstChild("EndScreen")
			if old then
				old:Destroy()
			end
		end
	end)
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
