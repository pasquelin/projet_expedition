--!strict
-- PROJET EXPEDITION — Hud : HUD de jeu façon jeu vidéo, EN CODE, responsive (tout en Scale). Style « top
-- centre » : 3 barres en ligne (Endurance/Vie/Vitesse) avec une PASTILLE D'ICÔNE teintée à la couleur de la
-- barre ; CHRONO juste dessous ; puces Danger/Kits/Sécurisé avec icône. Les icônes viennent de Config.Icons
-- (rbxassetid, teintées) — repli pastille de couleur si vide. Lecture seule. Masqué hors EXPEDITION/SCORING.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local MatchIssue = require(ReplicatedStorage.Shared.Declarations.MatchIssue)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)
local ExpeditionIntro = require(script.Parent.ExpeditionIntro)
local Keys = require(script.Parent.Keys)

local Hud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3
local player = Players.LocalPlayer

local screenGui: ScreenGui? = nil
local endGui: ScreenGui? = nil -- ⛔ écran de fin SÉPARÉ du HUD : le retour au Hub désactive le HUD, et le
-- récap doit justement survivre à ce retour (c'est au Hub qu'on le lit).
local hudRoot: CanvasGroup? = nil -- conteneur du HUD haut (barres/chrono/puces) -> fondu d'apparition (GroupTransparency)
local fadeConn: RBXScriptConnection? = nil -- pilotage manuel du fondu d'apparition (frame par frame)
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
	if not screenGui then
		return
	end
	if not visible then
		if fadeConn then
			fadeConn:Disconnect()
			fadeConn = nil
		end
		screenGui.Enabled = false
		return
	end
	local root = hudRoot
	if root then
		-- État invisible AVANT d'afficher (aucun flash à pleine opacité).
		root.GroupTransparency = 1
		root.Position = UDim2.fromOffset(0, 14)
	end
	screenGui.Enabled = true
	-- Apparition DOUCE : fondu d'opacité + léger glissé, pilotés À LA MAIN frame par frame (⛔ TweenService
	-- n'anime pas fiablement GroupTransparency d'un CanvasGroup -> on écrit la propriété nous-mêmes chaque frame).
	if root then
		if fadeConn then
			fadeConn:Disconnect()
		end
		local dur = 0.6
		local t = 0
		fadeConn = RunService.RenderStepped:Connect(function(dt: number)
			t = math.min(t + dt, dur)
			local e =
				TweenService:GetValue(t / dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			root.GroupTransparency = 1 - e
			root.Position = UDim2.fromOffset(0, 14 * (1 - e))
			if t >= dur then
				if fadeConn then
					fadeConn:Disconnect()
					fadeConn = nil
				end
			end
		end)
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

	local barBg, fill = UiTemplate.bar(unit, col) -- pilule + reflet stylés (source unique UiTemplate.bar)
	barBg.AnchorPoint = Vector2.new(1, 0.5)
	barBg.Position = UDim2.fromScale(1, 0.5)
	barBg.Size = UDim2.fromScale(0.86, 0.3) -- barre FINE, ÉTIRÉE à gauche -> son bout arrondi passe SOUS le rond
	-- Contour sombre IDENTIQUE au rond (même couleur/épaisseur) : le rond + la barre se lisent comme UN élément.
	local barStroke = Instance.new("UIStroke")
	barStroke.Color = Color3.fromRGB(15, 16, 22)
	barStroke.Thickness = 2
	barStroke.Parent = barBg
	fills[statKey] = fill

	-- Pastille (à gauche, chevauche l'extrémité de la barre). Carrée via aspect (diamètre = hauteur). Plus petite
	-- que la barre (rond discret, l'icône le remplit bien -> ne « flotte » pas).
	local badge = UiTemplate.badge(unit, iconId, col)
	badge.AnchorPoint = Vector2.new(0, 0.5)
	badge.Position = UDim2.fromScale(0, 0.5)
	badge.Size = UDim2.fromScale(0.72, 0.72) -- un peu plus gros : le rond COIFFE le début de la barre (pas de trou)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = badge
end

-- Une puce (Danger/Kits/Sécurisé) EN HAUT À DROITE : icône + valeur COLLÉES (petit écart), SANS fond, typo du
-- jeu (FredokaOne + léger contour pour la lisibilité sur le décor). L'appelant l'empile dans un UIListLayout.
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
	chip.BackgroundTransparency = 1
	chip.Size = UDim2.fromScale(0.28, 1) -- puce étroite (proche du contenu) -> puces resserrées mais pas collées
	chip.Parent = parent
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center -- icône + valeur GROUPÉES (collées) au centre
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 7) -- petit écart icône <-> valeur (pas collé)
	rowLayout.Parent = chip

	local badge = UiTemplate.badge(chip, iconId, badgeColor, 0.62) -- icône plus petite dans le rond (droite)
	badge.LayoutOrder = 0
	badge.Size = UDim2.fromScale(0.5, 0.5) -- ronds des puces un peu plus petits que ceux des barres
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.DominantAxis = Enum.DominantAxis.Height
	aspect.Parent = badge

	local val = Theme.label({
		text = "0",
		font = Theme.FONT_TITLE,
		maxSize = 40, -- texte agrandi (remplit la hauteur -> ~ même taille que l'icône)
		align = Enum.TextXAlignment.Left,
	})
	val.Name = "Value"
	val.LayoutOrder = 1
	val.Size = UDim2.fromScale(0.6, 0.95)
	val.Parent = chip
	Theme.outline(val, 2) -- lisibilité sur le décor (pas de fond noir)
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

local function closeEndScreen()
	if endGui then
		endGui:Destroy()
		endGui = nil
	end
end

local function showEndScreen(p: {
	issue: string?,
	securedValue: number,
	deathPenalty: number,
	total: number,
})
	closeEndScreen()
	-- Écran DÉDIÉ (au-dessus du HUD) : il doit rester affiché quand le HUD s'éteint au retour au Hub.
	local gui = Instance.new("ScreenGui")
	gui.Name = "EndScreen"
	gui.ResetOnSpawn = false -- le retour au Hub fait un LoadCharacter : sans ça, l'écran disparaîtrait
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	endGui = gui

	-- Overlay plein écran (voile sombre, même convention que Popup/PartyHud) + DIALOGUE du kit (Theme.dialog)
	-- centré : le TITRE = l'issue (header FredokaOne du kit), le CORPS = le score. ⛔ plus de panneau bricolé.
	local screen = Theme.dimOverlay(gui)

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
	-- Le récap SUIT le joueur jusqu'au Hub (il n'est plus balayé par le retour) : c'est LUI qui le ferme,
	-- à la croix du kit ou au ROND manette (Keys.BACK — convention projet : Rond = fermer une popup).
	if dialog.close then
		dialog.close.Visible = true
		dialog.close.Activated:Connect(closeEndScreen)
	end
	local backConn: RBXScriptConnection? = nil
	backConn = UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Keys.BACK then
			closeEndScreen()
		end
	end)
	gui.Destroying:Connect(function()
		if backConn then
			backConn:Disconnect() -- ⛔ jamais d'écouteur d'input orphelin après fermeture
		end
	end)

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
		local l = Theme.label({ text = text, font = font, color = c3(colorRGB), maxSize = maxSize })
		l.LayoutOrder = order
		l.Size = UDim2.fromScale(0.9, h)
		l.Parent = dialog.body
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

	-- Groupe du HUD haut (barres/chrono/puces) : un CanvasGroup pour pouvoir le faire APPARAÎTRE EN FONDU
	-- (GroupTransparency) au GO. Le toast et l'écran de fin restent hors du groupe (parentés à `gui`).
	local root = Instance.new("CanvasGroup")
	root.Name = "HudRoot"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	hudRoot = root

	-- HUD haut, tout ALIGNÉ sur la même bande (même Y, même hauteur de ligne -> les 6 ronds sont alignés) :
	-- barres CENTRÉES, chrono CENTRÉ juste dessous, puces à DROITE sur la ligne des barres.
	local BAND_Y = 0.035
	local ROW_H = 0.06 -- hauteur commune barres/puces : garantit des ronds de MÊME taille des deux côtés

	-- (1) Les 3 barres, CENTRÉES.
	local barsRow = Instance.new("Frame")
	barsRow.Name = "Bars"
	barsRow.AnchorPoint = Vector2.new(0.5, 0)
	barsRow.Position = UDim2.fromScale(0.5, BAND_Y)
	barsRow.Size = UDim2.fromScale(0.42, ROW_H)
	barsRow.BackgroundTransparency = 1
	barsRow.Parent = root
	local barsList = Instance.new("UIListLayout")
	barsList.FillDirection = Enum.FillDirection.Horizontal
	barsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	barsList.VerticalAlignment = Enum.VerticalAlignment.Center
	barsList.SortOrder = Enum.SortOrder.LayoutOrder
	barsList.Padding = UDim.new(0, 10)
	barsList.Parent = barsRow
	-- Ordre demandé : Vie, Énergie (Vitesse), Endurance.
	buildStatBar(barsRow, "BarVie", Config.Icons.VIE, UI.BAR_VIE, 0)
	buildStatBar(barsRow, "BarVitesse", Config.Icons.VITESSE, UI.BAR_VITESSE, 1)
	buildStatBar(barsRow, "BarEndurance", Config.Icons.ENDURANCE, UI.BAR_ENDURANCE, 2)

	-- (2) CHRONO CENTRÉ, juste SOUS les barres. GROS, IDENTIQUE à la préparation (composant partagé Theme.chrono).
	chronoLabel = Theme.chrono()
	chronoLabel.AnchorPoint = Vector2.new(0.5, 0)
	chronoLabel.Position = UDim2.fromScale(0.5, BAND_Y + ROW_H - 0.008)
	chronoLabel.Size = UDim2.fromScale(0.26, 0.12) -- boîte plus grande -> chrono ~2x plus gros (bien visible)
	chronoLabel.Text = "--:--"
	chronoLabel.Parent = root

	-- (3) Puces Danger / Kits / Sécurisé, à DROITE, sur la MÊME ligne que les barres (même Y + même ROW_H ->
	-- ronds alignés ET de même taille). Icône + valeur collées, sans fond, typo du jeu.
	local chips = Instance.new("Frame")
	chips.Name = "Chips"
	chips.AnchorPoint = Vector2.new(1, 0)
	chips.Position = UDim2.fromScale(0.98, BAND_Y)
	chips.Size = UDim2.fromScale(0.24, ROW_H)
	chips.BackgroundTransparency = 1
	chips.Parent = root
	local chipsList = Instance.new("UIListLayout")
	chipsList.FillDirection = Enum.FillDirection.Horizontal
	chipsList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	chipsList.VerticalAlignment = Enum.VerticalAlignment.Center
	chipsList.SortOrder = Enum.SortOrder.LayoutOrder
	chipsList.Padding = UDim.new(0, 10)
	chipsList.Parent = chips
	buildChip(chips, "Danger", Config.Icons.DANGER, c3(UI.DANGER_ACCENT), 0)
	buildChip(chips, "Kits", Config.Icons.KITS, c3(UI.BAR_ENDURANCE), 1)
	buildChip(chips, "Secured", Config.Icons.SECURED, c3(UI.HIGHLIGHT), 2)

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
		values.Danger.Text = tostring(p.level) -- juste la valeur (même format que Kits/Sécurisé)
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
	local introActive = false
	local function refreshHudVisible()
		local inExp = player:GetAttribute(Config.Expedition.IN_EXPEDITION_ATTR) == true
		local playing = currentPhase == "EXPEDITION" or currentPhase == "SCORING"
		-- Masqué PENDANT l'intro (cinématique + décompte) : le HUD (dont le chrono) n'apparaît qu'APRÈS le « GO ».
		Hud.setVisible(inExp and playing and not introActive)
	end
	ExpeditionIntro.runningChanged:Connect(function(running: boolean)
		introActive = running
		refreshHudVisible()
	end)
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		currentPhase = p.phase
		refreshHudVisible()
		-- ⛔ ne balaie le récap QUE si une NOUVELLE partie démarre : au retour au Hub (LOBBY) il reste
		-- affiché, c'est là que le joueur le lit (§1.4 amendé : tout le monde rentre avec le récap).
		if p.phase == GamePhase.PREPARATION or p.phase == GamePhase.EXPEDITION then
			closeEndScreen()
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
		showEndScreen(p)
	end)
end

return Hud
