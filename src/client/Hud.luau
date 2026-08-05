--!strict
-- PROJET EXPEDITION — Hud : HUD de jeu construit ENTIÈREMENT EN CODE (responsive : tout en Scale, zone sûre,
-- panneau qui contient toujours son contenu). Lecture seule (le client ne fait jamais autorité) : le serveur
-- diffuse, on affiche. Panneau haut-gauche : 3 barres (Endurance/Vie/Vitesse) + Danger/Kits/Sécurisé. Toast
-- pour les notices/états. Écran de fin (SCORING) construit ici. Masqué hors EXPEDITION/SCORING. Couleurs =
-- Config.Ui. Require instance.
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

local screenGui: ScreenGui? = nil
local fills: { [string]: Frame } = {} -- barre -> Fill
local lines: { [string]: TextLabel } = {} -- ligne d'info -> TextLabel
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

-- Une barre étiquetée (label à gauche, jauge à droite) dans le panneau. Renvoie le Fill (piloté par remote).
local function buildBar(
	parent: Instance,
	name: string,
	labelText: string,
	colorRGB: { number },
	order: number
)
	local row = Instance.new("Frame")
	row.Name = name .. "Row"
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 0.14)
	row.Parent = parent

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.4, 1)
	label.Text = labelText
	label.TextColor3 = c3(UI.TEXT)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextScaled = true
	label.Font = Enum.Font.GothamMedium
	label.Parent = row
	local lMax = Instance.new("UITextSizeConstraint")
	lMax.MaxTextSize = 16
	lMax.Parent = label

	local barBg = Instance.new("Frame")
	barBg.AnchorPoint = Vector2.new(0, 0.5)
	barBg.Position = UDim2.fromScale(0.42, 0.5)
	barBg.Size = UDim2.fromScale(0.58, 0.5)
	barBg.BackgroundColor3 = c3(UI.BAR_BG)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true -- le remplissage arrondi est découpé proprement dans la barre (Goals Slider)
	barBg.Parent = row
	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(1, 0)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 0.5)
	fill.Position = UDim2.fromScale(0, 0.5)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = c3(colorRGB)
	fill.BorderSizePixel = 0
	fill.Parent = barBg
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(1, 0)
	fillCorner.Parent = fill
	-- Léger dégradé vertical (glossy) : haut plus clair, bas plus foncé (multiplie la couleur du fill).
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(1, Color3.new(0.78, 0.78, 0.78)),
	})
	gloss.Parent = fill

	fills[name] = fill
	return fill
end

-- Une ligne d'info (Danger/Kits/Sécurisé). Renvoie le TextLabel (piloté par remote).
local function buildLine(parent: Instance, name: string, initial: string, order: number)
	local lbl = Instance.new("TextLabel")
	lbl.Name = name
	lbl.LayoutOrder = order
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 0.1)
	lbl.Text = initial
	lbl.TextColor3 = c3(UI.TEXT)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Font = Enum.Font.GothamMedium
	lbl.Parent = parent
	local m = Instance.new("UITextSizeConstraint")
	m.MaxTextSize = 16
	m.Parent = lbl
	lines[name] = lbl
	return lbl
end

-- Remplit la barre en ANIMANT la largeur (comme Goals Slider) au lieu d'un saut instantané.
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

-- Écran de fin (SCORING) : construit ICI, responsive (Scale). Issue + butin en grand + morts + score.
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
		heightScale: number,
		maxSize: number,
		colorRGB: { number },
		order: number
	)
		local l = Instance.new("TextLabel")
		l.LayoutOrder = order
		l.Size = UDim2.fromScale(0.8, heightScale)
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
	gui.IgnoreGuiInset = false -- respecte la barre système (zone sûre)
	gui.DisplayOrder = 4
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	local safe = Instance.new("Frame")
	safe.BackgroundTransparency = 1
	safe.Size = UDim2.fromScale(1, 1)
	safe.Parent = gui
	local safePad = Instance.new("UIPadding")
	safePad.PaddingTop = UDim.new(0.02, 0)
	safePad.PaddingLeft = UDim.new(0.02, 0)
	safePad.PaddingRight = UDim.new(0.02, 0)
	safePad.PaddingBottom = UDim.new(0.02, 0)
	safePad.Parent = safe

	-- Panneau haut-gauche : taille en Scale, contient TOUJOURS son contenu (rangées = fractions du panneau).
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.fromScale(0, 0)
	panel.Size = UDim2.fromScale(0.24, 0.38)
	panel.BackgroundColor3 = c3(UI.PANEL_BG)
	panel.BackgroundTransparency = 0.3
	panel.BorderSizePixel = 0
	panel.Parent = safe
	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 10)
	pCorner.Parent = panel
	local pPad = Instance.new("UIPadding")
	pPad.PaddingTop = UDim.new(0.04, 0)
	pPad.PaddingBottom = UDim.new(0.04, 0)
	pPad.PaddingLeft = UDim.new(0.06, 0)
	pPad.PaddingRight = UDim.new(0.06, 0)
	pPad.Parent = panel
	local pList = Instance.new("UIListLayout")
	pList.FillDirection = Enum.FillDirection.Vertical
	pList.SortOrder = Enum.SortOrder.LayoutOrder
	pList.Padding = UDim.new(0.02, 0)
	pList.Parent = panel
	local pRatio = Instance.new("UISizeConstraint")
	pRatio.MinSize = Vector2.new(180, 150) -- plancher lisible sur petit écran
	pRatio.Parent = panel

	buildBar(panel, "BarEndurance", "Endurance", UI.BAR_ENDURANCE, 0)
	buildBar(panel, "BarVie", "Vie", UI.BAR_VIE, 1)
	buildBar(panel, "BarVitesse", "Vitesse", UI.BAR_VITESSE, 2)
	buildLine(panel, "DangerLine", "Danger : 0 / 5", 3)
	buildLine(panel, "KitsLine", "Kits : 0", 4)
	buildLine(panel, "SecuredLine", "Sécurisé : 0", 5)

	-- Toast (notices / états), bas-centre, responsive.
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
	toast.Parent = safe
	local tCorner = Instance.new("UICorner")
	tCorner.CornerRadius = UDim.new(0, 10)
	tCorner.Parent = toast
	local tMax = Instance.new("UITextSizeConstraint")
	tMax.MaxTextSize = 22
	tMax.Parent = toast

	-- Remotes (le serveur pilote tout ; le client filtre ce qui est à lui).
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
		lines.SecuredLine.Text = "Sécurisé : " .. p.total
	end)
	Net.event("Danger").OnClientEvent:Connect(function(p: { level: number })
		lines.DangerLine.Text = "Danger : " .. p.level .. " / 5"
	end)
	Net.event("Kits").OnClientEvent:Connect(function(p: { count: number })
		lines.KitsLine.Text = "Kits : " .. p.count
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
		-- HUD de jeu visible seulement en EXPEDITION (+ SCORING pour l'écran de fin) : rien au Hub / en prépa.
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
