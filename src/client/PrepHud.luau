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

local PrepHud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3

-- Accent par rôle : UiTemplate.roleColor (source unique du mapping rôle -> Color3).
local accent = UiTemplate.roleColor

local CARD_RADIUS = UDim.new(0, 16) -- radius en PIXELS : IDENTIQUE sur carte + bandeau + focus (⛔ un scale donne
-- des rayons différents selon la hauteur de chaque élément -> coins qui ne correspondent pas)

-- État courant (piloté par les remotes ; le serveur tranche).
local phase = GamePhase.LOBBY
local present = 0
local meReady = false
local myRole: string? = nil
local cards: { [string]: TextButton } = {}
local cardContent: { [string]: Frame } = {} -- visuel (fond/bandeau/textes) qui se soulève, par rôle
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

-- Soulève (hover PC / sélection manette) ou repose le WRAPPER d'une carte : le bouton extérieur reste calé par
-- le UIListLayout ; le wrapper (visuel + liseré) se décale vers le haut (offset px) -> tout bouge ENSEMBLE.
local function setLifted(lift: Frame, lifted: boolean)
	local goalY = if lifted then UI.CARD_LIFT else 0
	TweenService:Create(lift, TweenInfo.new(UI.CARD_TWEEN, Enum.EasingStyle.Quad), {
		Position = UDim2.fromOffset(0, goalY),
	}):Play()
end

-- Reflète le rôle sélectionné : liseré accentué + fond teinté sur MA carte choisie.
local function refreshSelection()
	for role, content in cardContent do
		local stroke = content:FindFirstChildOfClass("UIStroke") :: UIStroke
		local selected = role == myRole
		stroke.Color = if selected then accent(role) else c3(UI.CARD_STROKE)
		stroke.Thickness = if selected then 3 else 1
		content.BackgroundColor3 = if selected
			then accent(role):Lerp(c3(UI.CARD_BG), 0.78)
			else c3(UI.CARD_BG)
	end
end

-- Construit une carte de rôle (bouton), cross-platform (Selectable manette/TV, hit-target large).
-- ⚠️ EXCEPTION ASSUMÉE au « kit only » (comme LoadingScreen) : Theme.card est PASSIF (Active=false, non
-- cliquable) — inadapté à une carte INTERACTIVE (clic + focus manette + survol). Ce composant reste donc en
-- code ; les polices passent par Theme.FONT_* (source unique) et les strokes/coins sont factorisés au besoin.
local function buildCard(container: Frame, role: string, index: number)
	-- Carte = BOUTON TRANSPARENT : élément du UIListLayout (espacement fixe) + cible clic/focus manette. On ne
	-- fixe QUE la taille (hauteur en scale -> responsive ; largeur dérivée de l'aspect). Position gérée par le layout.
	local card = Instance.new("TextButton")
	card.Name = "Card_" .. role
	card.AutoButtonColor = false
	card.BackgroundTransparency = 1
	card.Text = ""
	card.Selectable = true -- navigation manette / TV
	card.LayoutOrder = index
	card.Size = UDim2.fromScale(0.2, 0.86) -- la largeur RÉELLE vient de l'aspect (DominantAxis = Height)
	card.Parent = container
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.72 -- cartes verticales, cohérentes de la montre au 4K
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = card

	-- ⛔ Supprime le halo de sélection PAR DÉFAUT de Roblox (carré bleu) : on dessine le nôtre (liseré blanc).
	local emptySel = Instance.new("Frame")
	emptySel.BackgroundTransparency = 1
	card.SelectionImageObject = emptySel

	-- Wrapper qui SE SOULÈVE (visuel + liseré ENSEMBLE) au survol/sélection ; le bouton reste calé par le layout.
	local lift = Instance.new("Frame")
	lift.Name = "Lift"
	lift.BackgroundTransparency = 1
	lift.Size = UDim2.fromScale(1, 1)
	lift.Parent = card

	-- VISUEL de la carte (fond sombre arrondi + bandeau + textes). ClipsDescendants pour les coins.
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundColor3 = c3(UI.CARD_BG)
	content.BorderSizePixel = 0
	content.Size = UDim2.fromScale(1, 1)
	content.ClipsDescendants = true
	content.Parent = lift
	local corner = Instance.new("UICorner")
	corner.CornerRadius = CARD_RADIUS
	corner.Parent = content
	local stroke = Instance.new("UIStroke")
	stroke.Color = c3(UI.CARD_STROKE)
	stroke.Thickness = 1
	stroke.Parent = content

	-- Bandeau d'accent en haut (identité du rôle) : coins HAUT arrondis (même rayon px que la carte), coins BAS
	-- CARRÉS via `headerFoot` (un rectangle d'accent qui recouvre les coins bas arrondis) -> transition nette
	-- avec le corps sombre, plus de « notch ».
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundColor3 = accent(role)
	header.BorderSizePixel = 0
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.Position = UDim2.fromScale(0.5, 0)
	header.Size = UDim2.fromScale(1, 0.42)
	header.Parent = content
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = CARD_RADIUS
	headerCorner.Parent = header
	local headerFoot = Instance.new("Frame")
	headerFoot.Name = "Foot"
	headerFoot.BackgroundColor3 = accent(role)
	headerFoot.BorderSizePixel = 0
	headerFoot.AnchorPoint = Vector2.new(0.5, 1)
	headerFoot.Position = UDim2.fromScale(0.5, 1)
	headerFoot.Size = UDim2.fromScale(1, 0.5) -- recouvre la moitié basse -> carre les coins bas du bandeau
	headerFoot.Parent = header

	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.Size = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	dot.BackgroundTransparency = 0.15
	dot.BorderSizePixel = 0
	dot.ZIndex = 2 -- au-dessus du headerFoot
	local dotRatio = Instance.new("UIAspectRatioConstraint")
	dotRatio.AspectRatio = 1
	dotRatio.Parent = dot
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot
	dot.Parent = header

	local title = Theme.label({ key = Config.Roles.LABEL[role], font = Theme.FONT_TITLE })
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.6)
	title.Size = UDim2.fromScale(0.92, 0.16)
	title.Parent = content

	local tag = Theme.label({
		key = Config.Roles.TAGLINE[role],
		color = c3(UI.TEXT_DIM),
		wrapped = true,
		maxSize = 16,
	})
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.82)
	tag.Size = UDim2.fromScale(0.92, 0.2)
	tag.Parent = content

	-- Liseré de FOCUS/HOVER (blanc), au-dessus, NON clippé (dans `lift`, pas dans `content`) -> il se soulève avec
	-- le visuel et son contour n'est pas rogné. Masqué au repos.
	local focus = Instance.new("Frame")
	focus.Name = "Focus"
	focus.BackgroundTransparency = 1
	focus.Size = UDim2.fromScale(1, 1)
	focus.Visible = false
	focus.ZIndex = 10
	local focusCorner = Instance.new("UICorner")
	focusCorner.CornerRadius = CARD_RADIUS
	focusCorner.Parent = focus
	local focusStroke = Instance.new("UIStroke")
	focusStroke.Color = Color3.fromRGB(255, 255, 255)
	focusStroke.Thickness = 3
	focusStroke.Parent = focus
	focus.Parent = lift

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
	-- Soulever + liseré au survol (PC) ET à la sélection (manette/TV) — même feel sur tous les supports.
	local function highlight(on: boolean)
		setLifted(lift, on)
		focus.Visible = on
	end
	card.MouseEnter:Connect(function()
		highlight(true)
	end)
	card.MouseLeave:Connect(function()
		highlight(false)
	end)
	card.SelectionGained:Connect(function()
		highlight(true)
	end)
	card.SelectionLost:Connect(function()
		highlight(false)
	end)

	cards[role] = card
	cardContent[role] = content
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
	row.Size = UDim2.fromScale(0.9, 0.4)
	row.Parent = safe
	-- ⛔ Espacement FIXE entre cartes (px) quelle que soit la largeur d'écran : le UIListLayout centre le groupe,
	-- seule la TAILLE des cartes est responsive (hauteur en scale + aspect). Fini les « trous » sur écran large.
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Padding = UDim.new(0, 18) -- écart FIXE entre cartes
	rowLayout.Parent = row
	for i, role in ipairs(Role.ORDER) do
		buildCard(row, role, i)
	end
	refreshSelection()

	-- (3) CHRONO en HAUT-CENTRE, GROS, typo du jeu (FredokaOne + contour noir). ⛔ juste le temps, aucun texte
	-- en plus (fini le bandeau « Pick your role — 0/1 ready »).
	chrono = Theme.chrono() -- ⛔ MÊME composant que le HUD in-game -> chrono identique partout
	chrono.AnchorPoint = Vector2.new(0.5, 0)
	chrono.Position = UDim2.fromScale(0.5, 0.02)
	chrono.Size = UDim2.fromScale(0.3, 0.14)
	chrono.Parent = safe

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
