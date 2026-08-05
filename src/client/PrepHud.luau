--!strict
-- PROJET EXPEDITION — PrepHud : UI de la SALLE DE PRÉPARATION (CORE §1.3/§2.3), construite EN CODE (autonome,
-- indépendante de l'asset UI). Trois zones : (1) bouton « Invite » à gauche (invitation NATIVE Roblox,
-- cross-platform) ; (2) 4 CARTES DE RÔLE au centre (clic -> ReqSelectRole ; hover/sélection qui soulève la
-- carte) ; (3) bandeau d'attente (comptes + chrono, via PrepState). CROSS-PLATFORM (mobile/PC/console/TV) :
-- tailles en Scale, zone sûre (GuiService inset), navigation manette/TV (Selectable + SelectedObject). TOUS
-- les réglages (couleurs, timings) viennent de Config (⛔ zéro littéral). Le client ne fait jamais autorité.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local SocialService = game:GetService("SocialService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Role = require(ReplicatedStorage.Shared.Declarations.Role)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)
local Keys = require(script.Parent.Keys)

local PrepHud = {}

local UI = Config.Ui
local c3 = UiTemplate.color3

-- Palette d'accent par rôle, dérivée de Config.Roles.RGB (source unique).
local ACCENT: { [string]: Color3 } = {}
for role, rgb in Config.Roles.RGB do
	ACCENT[role] = c3(rgb)
end

local CARD_RADIUS = UDim.new(0.09, 0) -- radius doux, PROPORTIONNEL (scale) -> cohérent carte + focus, toutes tailles

-- État courant (piloté par les remotes ; le serveur tranche).
local phase = GamePhase.LOBBY
local present = 0
local meReady = false
local myRole: string? = nil
local cards: { [string]: TextButton } = {}
local picking = true -- true = cartes affichées ; false = rôle choisi, menu replié
local gui: ScreenGui
local banner: TextLabel
local row: Frame
local invite: TextButton
local changeBtn: TextButton
local hint: TextLabel
local partyId = "" -- brique 3 : id de MON équipe (reçu du serveur) pour l'invitation party-aware
local wantInvitePrompt = false -- cliqué Invite en solo -> prompter dès qu'on a un partyId

-- Invitation native, PARTY-AWARE : LaunchData = partyId (l'invité rejoint MON équipe). Une seule invite
-- (celle-ci, accessible manette via Triangle) — ⛔ pas de bouton d'invite dupliqué ailleurs.
local function promptInvite()
	if RunService:IsStudio() then
		return -- en Studio l'invite NATIVE échoue ; l'invitation « en serveur » (PartyInviteOffer) prend le relais
	end
	local options = Instance.new("ExperienceInviteOptions")
	if partyId ~= "" then
		options.LaunchData = partyId
	end
	pcall(function()
		SocialService:PromptGameInvite(Players.LocalPlayer, options)
	end)
end

-- Affiche/replie les cartes : dès qu'un rôle est choisi, le menu disparaît et « Change role » apparaît
-- sous Invite ; en attente (meReady) tout est masqué.
local function refreshCards()
	local canPick = phase == GamePhase.PREPARATION and present > 0 and not meReady
	row.Visible = canPick and picking
	-- Boutons bas-centre : visibles UNIQUEMENT quand les cartes de rôle sont REPLIÉES (menu non affiché).
	local buttonsShown = canPick and not picking
	invite.Visible = buttonsShown
	changeBtn.Visible = buttonsShown and myRole ~= nil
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
		stroke.Color = if selected then ACCENT[role] else c3(UI.CARD_STROKE)
		stroke.Thickness = if selected then 3 else 1
		card.BackgroundColor3 = if selected
			then ACCENT[role]:Lerp(c3(UI.CARD_BG), 0.78)
			else c3(UI.CARD_BG)
	end
end

-- Construit une carte de rôle (bouton), cross-platform (Selectable manette/TV, hit-target large).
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
	header.BackgroundColor3 = ACCENT[role]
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
	title.Text = Config.Roles.LABEL[role]
	title.TextColor3 = c3(UI.TEXT)
	title.TextScaled = true
	title.Font = Enum.Font.GothamBold
	title.Parent = card

	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.Position = UDim2.fromScale(0.5, 0.82)
	tag.Size = UDim2.fromScale(0.92, 0.2)
	tag.Text = Config.Roles.TAGLINE[role]
	tag.TextColor3 = c3(UI.TEXT_DIM)
	tag.TextScaled = true
	tag.TextWrapped = true
	tag.Font = Enum.Font.Gotham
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
	if hint then
		hint.Visible = visible and UserInputService.GamepadEnabled
	end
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

	-- (1) Boutons « Invite » + « Change role » — thématisés (kit ItemShopUI) — EN BAS-CENTRE, sur la MÊME
	-- ligne (Invite à gauche du centre, Change role à droite), affichés UNIQUEMENT quand les cartes de rôle
	-- sont repliées (cf. refreshCards). Invitation NATIVE (cross-platform).
	invite = Theme.button("+ Invite", c3(UI.INVITE_BG))
	invite.Name = "Invite"
	invite.AnchorPoint = Vector2.new(1, 1) -- ancré à droite -> se cale juste à gauche du centre
	invite.Position = UDim2.fromScale(0.49, 0.9)
	invite.Size = UDim2.fromScale(0.2, 0.08)
	invite.Visible = false -- géré par refreshCards (menu de cartes replié)
	invite.Selectable = true
	invite.Parent = safe
	invite.Activated:Connect(function()
		wantInvitePrompt = true
		-- crée mon équipe si besoin ; en LIVE -> renvoie PartyState puis invite native ; en LOCAL -> propose
		-- l'équipe aux autres joueurs du serveur (invitation « en serveur », testable en Studio).
		Net.event("ReqInvitePrep"):FireServer({})
	end)

	-- (1bis) « Change role » — thématisé — à DROITE du centre, sur la même ligne qu'Invite ; ré-affiche les cartes.
	changeBtn = Theme.button("↻ Change role", c3(UI.CARD_BG))
	changeBtn.Name = "ChangeRole"
	changeBtn.AnchorPoint = Vector2.new(0, 1) -- ancré à gauche -> se cale juste à droite du centre
	changeBtn.Position = UDim2.fromScale(0.51, 0.9)
	changeBtn.Size = UDim2.fromScale(0.2, 0.08)
	changeBtn.Selectable = true
	changeBtn.Visible = false
	changeBtn.Parent = safe
	changeBtn.Activated:Connect(function()
		picking = true -- ré-ouvre le menu de cartes
		refreshCards()
	end)

	-- Navigation manette entre les deux boutons du bas (DPad gauche/droite).
	invite.NextSelectionRight = changeBtn
	changeBtn.NextSelectionLeft = invite

	-- Indice manette : comment accéder aux boutons du bas (affiché seulement à la manette, en prépa).
	hint = Instance.new("TextLabel")
	hint.Name = "GamepadHint"
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.fromScale(0, 0.98)
	hint.Size = UDim2.fromScale(0.28, 0.05)
	hint.BackgroundTransparency = 1
	hint.Text = "🎮 △ / Y : menu"
	hint.TextColor3 = c3(UI.TEXT_DIM)
	hint.TextScaled = true
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.Font = Enum.Font.GothamBold
	hint.Visible = false
	hint.Parent = safe
	local hintMax = Instance.new("UITextSizeConstraint")
	hintMax.MaxTextSize = 18
	hintMax.Parent = hint

	-- (2) Rangée de 4 cartes de rôle, centrée.
	row = Instance.new("Frame")
	row.Name = "Roles"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(0.5, 0.5)
	row.Position = UDim2.fromScale(0.5, 0.58) -- centré, plus bas (sous les boutons top-gauche)
	row.Size = UDim2.fromScale(0.68, 0.4)
	row.Parent = safe
	local total = #Role.ORDER
	for i, role in ipairs(Role.ORDER) do
		buildCard(row, role, i, total)
	end
	refreshSelection()

	-- (3) Bandeau d'attente (comptes + chrono).
	banner = Instance.new("TextLabel")
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 1)
	banner.Position = UDim2.fromScale(0.5, 1)
	banner.Size = UDim2.fromScale(0.6, 0.08)
	banner.BackgroundColor3 = c3(UI.PANEL_BG)
	banner.BackgroundTransparency = 0.25
	banner.TextColor3 = c3(UI.HIGHLIGHT)
	banner.TextScaled = true
	banner.Font = Enum.Font.GothamBold
	banner.Text = ""
	banner.Parent = safe
	local bCorner = Instance.new("UICorner")
	bCorner.CornerRadius = UDim.new(0, 12)
	bCorner.Parent = banner
	local bMax = Instance.new("UITextSizeConstraint")
	bMax.MaxTextSize = 26
	bMax.Parent = banner

	-- Remotes : le serveur pilote tout.
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		if p.phase == GamePhase.LOBBY then
			resetRole() -- retour Hub = nouvelle partie : on repart cartes ouvertes
		end
		refreshVisible()
	end)

	-- Brique 3 : id d'équipe (pour l'invitation party-aware). Si on attendait pour prompter, on prompte.
	Net.event("PartyState").OnClientEvent
		:Connect(function(p: { partyId: string, members: { number }, phase: string })
			partyId = p.partyId
			if wantInvitePrompt and partyId ~= "" then
				wantInvitePrompt = false
				promptInvite()
			end
		end)
	Net.event("PrepState").OnClientEvent
		:Connect(function(p: { present: number, ready: number, seconds: number, meReady: boolean })
			if p.present == 0 then
				resetRole() -- on a quitté la prépa (retour Hub) : ré-init pour la prochaine entrée
			end
			present = p.present
			meReady = p.meReady == true
			local verb = if meReady then "Waiting for the team" else "Pick your role"
			banner.Text = verb
				.. " — "
				.. p.ready
				.. "/"
				.. p.present
				.. " ready · "
				.. UiTemplate.mmss(p.seconds)
			refreshVisible()
		end)

	-- MANETTE — accès aux boutons du bas (bonne pratique Roblox : une touche bascule le focus UI ;
	-- hors focus, le stick déplace le perso). TRIANGLE (ButtonY) : entrer/sortir du menu. Une fois dans le
	-- menu, DPad navigue (Invite <-> Change role) et Croix (A) valide. NB : Select/Options sont réservés par
	-- Roblox (absorbés) -> on prend une touche de façade fiable.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not gui.Enabled or input.KeyCode ~= Keys.INTERACT then
			return
		end
		local cur = GuiService.SelectedObject
		if cur and cur:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil -- sortir -> déplacement
		elseif row.Visible then
			GuiService.SelectedObject = cards[Role.ORDER[1]]
		elseif invite.Visible then
			GuiService.SelectedObject = invite
		end
		-- (sinon : ni cartes ni boutons affichés -> rien à focus, on laisse tel quel)
	end)
end

return PrepHud
