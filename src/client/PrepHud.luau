--!strict
-- PROJET EXPEDITION — PrepHud : UI de la SALLE DE PRÉPARATION (CORE §1.3/§2.3), construite EN CODE (autonome,
-- indépendante de l'asset UI). Deux zones : (1) 4 CARTES DE RÔLE au centre (clic -> ReqSelectRole ;
-- hover/sélection qui soulève la carte) ; (2) bandeau d'attente (comptes + chrono, via PrepState). Les
-- boutons « Invite » et « Change role » vivent dans PartyHud (barre d'équipe, haut-droite) : PrepHud ne fait
-- qu'enregistrer l'ACTION « Change role » et piloter sa visibilité. CROSS-PLATFORM (mobile/PC/console/TV) :
-- tailles en Scale, zone sûre (GuiService inset), navigation manette/TV (Selectable + SelectedObject). TOUS
-- les réglages (couleurs, timings) viennent de Config (⛔ zéro littéral). Le client ne fait jamais autorité.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Role = require(ReplicatedStorage.Shared.Declarations.Role)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)
local Keys = require(script.Parent.Keys)
local PartyHud = require(script.Parent.PartyHud)
local Popup = require(script.Parent.Popup)
local Loc = require(script.Parent.Loc)

local PrepHud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3

-- Accent par rôle : UiTemplate.roleColor (source unique du mapping rôle -> Color3).
local accent = UiTemplate.roleColor

local CARD_RADIUS = UDim.new(0.09, 0) -- radius doux, PROPORTIONNEL (scale) -> cohérent carte + focus, toutes tailles

-- État courant (piloté par les remotes ; le serveur tranche).
local phase = GamePhase.LOBBY
local present = 0
local meReady = false
local myRole: string? = nil
local cards: { [string]: TextButton } = {}
local cardLabels: { [string]: { title: TextLabel, tag: TextLabel } } = {} -- refs pour re-localiser en direct
local picking = true -- true = cartes affichées ; false = rôle choisi, menu replié
local gui: ScreenGui
local chrono: TextLabel
local row: Frame

-- Affiche/replie les cartes : dès qu'un rôle est choisi, le menu se replie et « Changer de rôle » apparaît
-- (bas-centre) pour ré-ouvrir ; en attente (meReady) tout est masqué.
local function refreshCards()
	local canPick = phase == GamePhase.PREPARATION and present > 0 and not meReady
	row.Visible = canPick and picking
	-- Cartes ouvertes -> on MASQUE tout le menu de droite (pas de chevauchement, cartes centrées pleine taille).
	PartyHud.setMenuSuppressed(row.Visible)
	-- Bouton « Rôle » dans la BARRE DE DROITE (PartyHud) : visible dès que les cartes sont REPLIÉES en prépa
	-- (⛔ plus besoin d'avoir choisi un rôle) -> permet de RÉOUVRIR le choix, même après l'avoir fermé sans
	-- sélectionner. PrepHud lui délègue visibilité + action (ré-ouvrir les cartes). Plus de bouton bas-centre.
	PartyHud.setChangeRole(canPick and not picking, function()
		picking = true -- ré-ouvre le menu de cartes
		refreshCards()
	end)
	-- Manette/TV : poser le focus SEULEMENT si la sélection n'est pas déjà sur une carte (sinon on la
	-- ré-ancrerait sur Scout à CHAQUE PrepState -> impossible de naviguer).
	if not UserInputService.GamepadEnabled then
		return
	end
	local current = GuiService.SelectedObject
	if row.Visible then
		-- Cartes affichées : focus sur une carte (choix au stick), sauf si déjà sur une carte.
		if not (current and current:IsDescendantOf(row)) then
			GuiService.SelectedObject = cards[Role.ORDER[1]]
		end
	elseif current and current:IsDescendantOf(row) then
		-- Cartes repliées mais focus resté sur une carte cachée : LIBÉRER (le stick déplace le perso). On ne
		-- touche PAS un focus posé sur Invite/Change role (bascule manette) — sinon il sauterait à chaque tick.
		GuiService.SelectedObject = nil
	end
end

-- Applique l'aspect « soulevé » (hover PC / sélection manette) ou repos à une carte.
local function setLifted(card: TextButton, lifted: boolean)
	local base = card:GetAttribute("BaseY") :: number
	local goalY = if lifted then UDim.new(base, UI.CARD_LIFT) else UDim.new(base, 0)
	TweenService:Create(card, TweenInfo.new(UI.CARD_TWEEN, Enum.EasingStyle.Quad), {
		Position = UDim2.new(card.Position.X, goalY),
	}):Play()
end

-- Reflète le rôle sélectionné : liseré accentué + fond teinté sur MA carte choisie.
local function refreshSelection()
	for role, card in cards do
		local stroke = card:FindFirstChildOfClass("UIStroke") :: UIStroke
		local selected = role == myRole
		stroke.Color = if selected then accent(role) else c3(UI.CARD_STROKE)
		stroke.Thickness = if selected then 3 else 1
		card.BackgroundColor3 = if selected
			then accent(role):Lerp(c3(UI.CARD_BG), 0.78)
			else c3(UI.CARD_BG)
	end
end

-- Construit une carte de rôle (bouton), cross-platform (Selectable manette/TV, hit-target large).
-- ⚠️ EXCEPTION ASSUMÉE au « kit only » (comme LoadingScreen) : Theme.card est PASSIF (Active=false, non
-- cliquable) — inadapté à une carte INTERACTIVE (clic + focus manette + survol). Ce composant reste donc en
-- code ; les polices passent par Theme.FONT_* (source unique) et les strokes/coins sont factorisés au besoin.
local function buildCard(container: Frame, role: string, index: number, total: number)
	-- Carte propre : fond sombre + bandeau d'accent (couleur du rôle) + titre + tagline. Épuré (pas de texture).
	local card = Instance.new("TextButton")
	card.Name = "Card_" .. role
	card.AutoButtonColor = false
	card.BackgroundColor3 = c3(UI.CARD_BG)
	card.BorderSizePixel = 0
	card.Text = ""
	card.Selectable = true -- navigation manette / TV
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.ClipsDescendants = true
	local baseY = 0.5
	card:SetAttribute("BaseY", baseY)
	card.Position = UDim2.fromScale((index - 0.5) / total, baseY)
	card.Size = UDim2.fromScale(0.94 / total, 0.86)
	card.Parent = container

	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.72 -- cartes verticales, cohérentes de la montre au 4K
	ratio.Parent = card
	local corner = Instance.new("UICorner")
	corner.CornerRadius = CARD_RADIUS
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = c3(UI.CARD_STROKE)
	stroke.Thickness = 1
	stroke.Parent = card

	-- Curseur de sélection manette SUR MESURE (même radius que la carte) : remplace le halo par défaut de
	-- Roblox dont le radius ne colle pas. Un cadre arrondi lumineux, positionné par Roblox quand la carte a le focus.
	local selFrame = Instance.new("Frame")
	selFrame.Name = "Focus"
	selFrame.BackgroundTransparency = 1
	selFrame.Size = UDim2.fromScale(1, 1)
	local selCorner = Instance.new("UICorner")
	selCorner.CornerRadius = CARD_RADIUS
	selCorner.Parent = selFrame
	local selStroke = Instance.new("UIStroke")
	selStroke.Color = Color3.fromRGB(255, 255, 255)
	selStroke.Thickness = 3
	selStroke.Parent = selFrame
	card.SelectionImageObject = selFrame

	-- Bandeau d'accent en haut (identité du rôle), avec la pastille dessus.
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = accent(role)
	header.BorderSizePixel = 0
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.Position = UDim2.fromScale(0.5, 0)
	header.Size = UDim2.fromScale(1, 0.42)
	header.Parent = card
	-- Coins arrondis du header : le ClipsDescendants de la carte clippe en RECTANGLE (il ne suit PAS le
	-- UICorner), donc sans ça le bandeau coloré déborde en coins carrés au-dessus du radius de la carte. Les
	-- coins bas du header tombent sur le corps sombre de la carte -> invisibles.
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = CARD_RADIUS
	headerCorner.Parent = header

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	dot.BackgroundTransparency = 0.15
	dot.BorderSizePixel = 0
	local dotRatio = Instance.new("UIAspectRatioConstraint")
	dotRatio.AspectRatio = 1
	dotRatio.Parent = dot
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot
	dot.Parent = header

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.6)
	title.Size = UDim2.fromScale(0.92, 0.16)
	title.Text = Loc.get(Config.Roles.LABEL[role])
	title.TextColor3 = c3(UI.TEXT)
	title.TextScaled = true
	title.Font = Theme.FONT_TITLE
	title.Parent = card

	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.82)
	tag.Size = UDim2.fromScale(0.92, 0.2)
	tag.Text = Loc.get(Config.Roles.TAGLINE[role])
	tag.TextColor3 = c3(UI.TEXT_DIM)
	tag.TextScaled = true
	tag.TextWrapped = true
	tag.Font = Theme.FONT_BODY
	tag.Parent = card
	local tagSize = Instance.new("UITextSizeConstraint")
	tagSize.MaxTextSize = 16
	tagSize.Parent = tag

	-- Choix du rôle : clic (tactile/souris) ET validation manette (Activated couvre les deux).
	card.Activated:Connect(function()
		if meReady then
			return -- déjà prêt (spectateur) : rôle figé
		end
		Net.event("ReqSelectRole"):FireServer({ role = role })
		myRole = role
		refreshSelection()
		picking = false -- rôle choisi -> replier le menu, montrer « Change role »
		refreshCards()
	end)
	-- « Soulever » au survol (PC) et à la sélection (manette/TV) — même feel sur tous les supports.
	card.MouseEnter:Connect(function()
		setLifted(card, true)
	end)
	card.MouseLeave:Connect(function()
		setLifted(card, false)
	end)
	card.SelectionGained:Connect(function()
		setLifted(card, true)
	end)
	card.SelectionLost:Connect(function()
		setLifted(card, false)
	end)

	cards[role] = card
	cardLabels[role] = { title = title, tag = tag } -- pour re-localiser au changement de langue
end

-- Ré-applique les libellés localisés des cartes (rôle + tagline). Appelé au changement de langue EN DIRECT.
local function refreshCardLabels()
	for role, l in cardLabels do
		l.title.Text = Loc.get(Config.Roles.LABEL[role])
		l.tag.Text = Loc.get(Config.Roles.TAGLINE[role])
	end
end

-- Ré-initialise le choix de rôle (retour Hub / sortie de prépa) : on repart cartes ouvertes, aucun rôle.
local function resetRole()
	myRole = nil
	picking = true
	refreshSelection()
end

local function refreshVisible()
	local visible = phase == GamePhase.PREPARATION and present > 0
	gui.Enabled = visible
	if
		not visible
		and GuiService.SelectedObject
		and GuiService.SelectedObject:IsDescendantOf(gui)
	then
		GuiService.SelectedObject = nil
	end
	refreshCards() -- visibilité cartes / « Change role » + focus manette (source unique du focus)
end

function PrepHud.init()
	local player = Players.LocalPlayer
	gui = Instance.new("ScreenGui")
	gui.Name = "PrepHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- respecte la barre système -> zone sûre (encoches, top bar)
	gui.DisplayOrder = 6
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Marge de sécurité supplémentaire (overscan TV, coins arrondis mobiles) sur tout le contenu.
	local safe = Instance.new("Frame")
	safe.Name = "Safe"
	safe.BackgroundTransparency = 1
	safe.Size = UDim2.fromScale(1, 1)
	safe.Parent = gui
	local safePad = Instance.new("UIPadding")
	safePad.PaddingTop = UDim.new(0.04, 0)
	safePad.PaddingBottom = UDim.new(0.04, 0)
	safePad.PaddingLeft = UDim.new(0.04, 0)
	safePad.PaddingRight = UDim.new(0.04, 0)
	safePad.Parent = safe

	-- (2) Rangée de 4 cartes de rôle, CENTER-CENTER (le menu de droite est masqué pendant le choix -> pas de
	-- chevauchement). ⛔ plus d'indice manette (retiré).
	row = Instance.new("Frame")
	row.Name = "Roles"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.5)
	row.Size = UDim2.fromScale(0.68, 0.4)
	row.Parent = safe
	local total = #Role.ORDER
	for i, role in ipairs(Role.ORDER) do
		buildCard(row, role, i, total)
	end
	refreshSelection()
	Loc.changed:Connect(refreshCardLabels) -- changement de langue EN DIRECT -> re-localise rôles + taglines

	-- (3) CHRONO en HAUT-CENTRE, GROS, typo du jeu (FredokaOne + contour noir). ⛔ juste le temps, aucun texte
	-- en plus (fini le bandeau « Pick your role — 0/1 ready »).
	chrono = Instance.new("TextLabel")
	chrono.Name = "Chrono"
	chrono.AnchorPoint = Vector2.new(0.5, 0)
	chrono.Position = UDim2.fromScale(0.5, 0.02)
	chrono.Size = UDim2.fromScale(0.3, 0.14)
	chrono.BackgroundTransparency = 1
	chrono.TextColor3 = c3(UI.HIGHLIGHT)
	chrono.TextScaled = true
	chrono.Font = Theme.FONT_TITLE
	chrono.Text = ""
	chrono.Parent = safe
	Theme.outline(chrono, 3)
	local cMax = Instance.new("UITextSizeConstraint")
	cMax.MaxTextSize = 64
	cMax.Parent = chrono

	-- Remotes : le serveur pilote tout.
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		if p.phase == GamePhase.LOBBY then
			resetRole() -- retour Hub = nouvelle partie : on repart cartes ouvertes
		end
		refreshVisible()
	end)

	Net.event("PrepState").OnClientEvent
		:Connect(function(p: { present: number, ready: number, seconds: number, meReady: boolean })
			if p.present == 0 then
				resetRole() -- on a quitté la prépa (retour Hub) : ré-init pour la prochaine entrée
			end
			present = p.present
			meReady = p.meReady == true
			chrono.Text = UiTemplate.mmss(p.seconds) -- juste le temps
			refreshVisible()
		end)

	-- MANETTE — convention RÉSERVÉE du projet, PARTOUT (Hub ET Préparation) : TRIANGLE (Keys.INTERACT) = ENTRER
	-- dans le menu affiché (⛔ n'en sort JAMAIS) ; ROND (Keys.BACK) = QUITTER (retour déplacement). Cartes et
	-- menu de droite ne sont jamais affichés ensemble (l'un masque l'autre). CROIX (A) valide (natif). Popup
	-- ouverte = priorité (elle gère Croix/Rond). NB : le ROND du menu de droite est géré par PartyHud.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or Popup.isOpen() then
			return
		end
		if input.KeyCode == Keys.BACK then
			-- ROND = QUITTER : si les cartes sont ouvertes, on FERME le choix de rôle SANS en sélectionner un
			-- (réouvrable via le bouton « Rôle » à droite). (Le menu de droite est quitté par PartyHud.)
			if row.Visible then
				picking = false
				refreshCards()
			end
			return
		end
		if input.KeyCode ~= Keys.INTERACT then
			return
		end
		-- TRIANGLE : ENTRER dans le menu affiché. Cartes visibles -> focus une carte ; sinon -> menu de droite.
		if row.Visible then
			if
				not (GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui))
			then
				GuiService.SelectedObject = cards[Role.ORDER[1]]
			end
		elseif not PartyHud.hasFocus() and PartyHud.menuVisible() then
			PartyHud.focusFirst()
		end
	end)
end

return PrepHud
