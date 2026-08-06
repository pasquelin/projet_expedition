--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : UI d'équipe côté client, modèle BOUTON -> POPUP (comme le pack).
-- Un bouton « Équipe » en HAUT-DROITE (visible au Hub et en PRÉPARATION, CACHÉ en EXPÉDITION) ouvre une
-- POPUP roster (kit, Theme.dialog) : liste des équipiers + leur LIEU, et les actions UNIQUES : + Invite
-- (caché à 4/4), Quitter / Rejoindre (équipe ≥ 2), Exclure (si je suis le chef = créateur). ⛔ UN SEUL bouton
-- Invite (dans la popup). Les popups de portail + offres d'invitation passent par le composant Popup.
-- Manette : TRIANGLE focalise le bouton Équipe ; dans la popup, CROIX valide / ROND ferme. Le serveur tranche.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)
local Keys = require(script.Parent.Keys)
local PartyClient = require(script.Parent.PartyClient)
local Popup = require(script.Parent.Popup)
local Loc = require(script.Parent.Loc)

type Member = { userId: number, name: string, location: { key: string, map: string? } }

local PartyHud = {}

local player = Players.LocalPlayer
local myUserId = player.UserId
local c3 = UiTemplate.color3
local UI = Config.Ui

local leaderId = 0
local members: { Member } = {}
local teamPhase = "" -- phase de la partie en cours de l'équipe (gate « Rejoindre »)
local phase = GamePhase.LOBBY -- MA phase (cache le bouton Équipe en expédition)
local changeRoleWanted = false -- « Changer de rôle » demandé par PrepHud (rôle choisi en préparation)
local changeRoleActivate: (() -> ())? = nil -- action fournie par PrepHud (ré-ouvre les cartes)
local menuSuppressed = false -- PrepHud masque TOUT le menu de droite pendant le choix de rôle (cartes ouvertes)

local gui: ScreenGui
local teamBtn: TextButton
local rosterGui: ScreenGui
local rosterPanel: GuiObject
local rosterTitle: TextLabel?
local rosterList: Frame
local inviteBtn: TextButton
local changeRoleBtn: TextButton
local leaveBtn: TextButton
local rejoinBtn: TextButton
local leaveRow: Frame

local function memberCount(): number
	return #members
end

local function iAmLeader(): boolean
	return leaderId == myUserId and memberCount() >= 2
end

local function rosterOpen(): boolean
	return rosterGui.Enabled
end

-- (Re)construit la liste des équipiers dans la popup (nom + lieu + Exclure si je suis chef).
local function rebuildRoster()
	for _, child in ipairs(rosterList:GetChildren()) do
		-- ⛔ les lignes sont des Theme.card (TextButton), PAS des Frame : détruire TOUT GuiObject (le
		-- UIListLayout n'en est pas un) — sinon les anciennes lignes s'empilent (doublons illisibles).
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for i, m in ipairs(members) do
		-- Ligne = CARTE du kit en ton SOMBRE (comme les panneaux de contenu du pack) : la brique bleue vive
		-- rendait le texte illisible. ⛔ toujours un Theme.card (kit, studs), pas un Frame bricolé. Contenu
		-- par-dessus (ZIndex 2 > studs à 1) : nom + lieu (gauche) et Exclure (droite, chef seulement).
		local row = Theme.card(c3(UI.CARD_BG))
		row.Name = "Row_" .. m.userId
		row.AnchorPoint = Vector2.new(0, 0)
		row.Size = UDim2.new(1, 0, 0, 52)
		row.LayoutOrder = i

		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.ZIndex = 2
		name.AnchorPoint = Vector2.new(0, 0)
		name.Position = UDim2.fromScale(0.05, 0.1)
		name.Size = UDim2.fromScale(0.62, 0.5)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Font = Theme.FONT_TITLE
		name.TextScaled = true
		name.TextColor3 = c3(UI.TEXT)
		name.Text = (if m.userId == leaderId then "👑 " else "") .. m.name
		name.Parent = row
		local nMax = Instance.new("UITextSizeConstraint")
		nMax.MaxTextSize = 18
		nMax.Parent = name
		Theme.outline(name, 2) -- lisibilité sur la brique (esprit contour du kit)

		local loc = Instance.new("TextLabel")
		loc.BackgroundTransparency = 1
		loc.ZIndex = 2
		loc.AnchorPoint = Vector2.new(0, 1)
		loc.Position = UDim2.fromScale(0.05, 0.92)
		loc.Size = UDim2.fromScale(0.62, 0.38)
		loc.TextXAlignment = Enum.TextXAlignment.Left
		loc.Font = Theme.FONT_BODY
		loc.TextScaled = true
		loc.TextColor3 = c3(UI.TEXT)
		loc.Text = Loc.get(m.location.key, { map = m.location.map })
		loc.Parent = row
		local lMax = Instance.new("UITextSizeConstraint")
		lMax.MaxTextSize = 14
		lMax.Parent = loc
		Theme.outline(loc, 2) -- contour noir : lisible sur la brique bleue

		if iAmLeader() and m.userId ~= myUserId then
			local kick = Theme.button(Loc.get("party_kick"), c3(UI.DANGER_BG))
			kick.ZIndex = 2
			kick.AnchorPoint = Vector2.new(1, 0.5)
			kick.Position = UDim2.fromScale(0.97, 0.5)
			kick.Size = UDim2.fromScale(0.28, 0.64)
			kick.Selectable = true
			kick.Parent = row
			local targetId = m.userId
			kick.Activated:Connect(function()
				Net.event("ReqKick"):FireServer({ userId = targetId })
			end)
		end
		row.Parent = rosterList
	end
end

local function openRoster()
	rebuildRoster()
	rosterGui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = if leaveBtn.Visible then leaveBtn else teamBtn
	end
end

local function closeRoster()
	rosterGui.Enabled = false
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(rosterGui) then
		GuiService.SelectedObject = nil
	end
end

-- Boutons du haut-droite : « + Invite » (autonome, tant que <4) et « Équipe » (roster, SEULEMENT si équipe
-- ≥ 2). Les deux cachés en EXPÉDITION (place à l'HUD). Empilés : Invite au-dessus, Équipe dessous.
local function refreshButtons()
	local n = memberCount()
	-- Menu caché en EXPÉDITION (place à l'HUD) OU pendant le choix de rôle (PrepHud, cartes ouvertes) : ainsi
	-- les cartes centrées pleine taille ne chevauchent jamais la barre de droite.
	local hidden = phase == GamePhase.EXPEDITION or menuSuppressed
	inviteBtn.Visible = (n < 4) and not hidden
	teamBtn.Visible = (n >= 2) and not hidden -- ⛔ pas de bouton Équipe en solo
	changeRoleBtn.Visible = changeRoleWanted and not hidden -- « Changer de rôle » : dans la barre de droite
	-- Menu de droite : empile VERTICALEMENT les boutons visibles (bord droit, ancre Y = 0.5) dans l'ordre
	-- Invite -> Équipe -> Changer de rôle, espace net (hauteur + 16), et chaîne la nav manette (haut/bas).
	-- On ne (ré)assigne QUE les liens de la chaîne visible ; un lien périmé pointant vers un bouton caché est
	-- ignoré par Roblox (navigation manette), donc pas besoin de les effacer (et éviter `= nil` non typé).
	local prev: TextButton? = nil
	local slot = 0
	for _, btn in ipairs({ inviteBtn, teamBtn, changeRoleBtn }) do
		if btn.Visible then
			btn.Position = UDim2.new(0.99, 0, 0.5, slot * (Theme.BUTTON_HEIGHT + 16))
			slot += 1
			if prev then
				prev.NextSelectionDown = btn
				btn.NextSelectionUp = prev
			end
			prev = btn
		end
	end
	-- Ferme la popup roster si le bouton Équipe disparaît : expédition OU je ne suis plus en équipe ≥ 2
	-- (ex. après « Quitter » -> 0/4). Sinon la popup resterait ouverte, vide.
	if rosterOpen() and not teamBtn.Visible then
		closeRoster()
	end
end

-- Met à jour le contenu de la popup + le libellé du bouton Équipe + la visibilité des boutons.
local function applyState()
	local n = memberCount()
	local inTeam = n >= 2
	if rosterTitle then
		rosterTitle.Text = Loc.get("party_title", { count = n })
	end
	Theme.setText(teamBtn, Loc.get("party_team", { count = n }))
	local showRejoin = inTeam
		and (teamPhase == GamePhase.PREPARATION or teamPhase == GamePhase.EXPEDITION)
	leaveBtn.Visible = inTeam
	rejoinBtn.Visible = showRejoin
	leaveRow.Visible = inTeam
	if showRejoin then
		leaveBtn.Size = UDim2.fromScale(0.48, 1)
		rejoinBtn.Size = UDim2.fromScale(0.48, 1)
	else
		leaveBtn.Size = UDim2.fromScale(1, 1)
	end
	refreshButtons()
	if rosterOpen() then
		rebuildRoster()
	end
end

-- ===== Focus manette du bouton Équipe (PrepHud délègue ici) =====
function PartyHud.hasFocus(): boolean
	local cur = GuiService.SelectedObject
	return cur ~= nil
		and (cur:IsDescendantOf(gui) or (rosterGui ~= nil and cur:IsDescendantOf(rosterGui)))
end

-- Le « menu de droite » (Invite/Équipe) est-il présent ? (caché en expédition). Sert au handler Triangle
-- global (PrepHud) pour savoir s'il y a quelque chose à focaliser au Hub.
function PartyHud.menuVisible(): boolean
	return inviteBtn.Visible or teamBtn.Visible or changeRoleBtn.Visible
end

function PartyHud.focusFirst()
	-- Entre sur le PREMIER bouton visible de la pile (Invite -> Équipe -> Changer de rôle) ; le stick
	-- descend ensuite vers les suivants.
	if inviteBtn.Visible then
		GuiService.SelectedObject = inviteBtn
	elseif teamBtn.Visible then
		GuiService.SelectedObject = teamBtn
	elseif changeRoleBtn.Visible then
		GuiService.SelectedObject = changeRoleBtn
	end
end

-- Piloté par PrepHud : affiche/masque « Changer de rôle » DANS la barre de droite (empilé avec Invite/
-- Équipe) et branche son action (ré-ouvrir les cartes). ⛔ SOURCE UNIQUE de la position/nav de ce bouton.
function PartyHud.setChangeRole(visible: boolean, onActivate: (() -> ())?)
	changeRoleWanted = visible
	changeRoleActivate = onActivate
	refreshButtons()
end

-- Piloté par PrepHud : masque TOUT le menu de droite pendant le choix de rôle (cartes ouvertes) -> pas de
-- chevauchement ni de conflit de focus. Rétabli dès que les cartes se replient.
function PartyHud.setMenuSuppressed(suppressed: boolean)
	menuSuppressed = suppressed
	refreshButtons()
end

function PartyHud.releaseFocus()
	if PartyHud.hasFocus() then
		GuiService.SelectedObject = nil
	end
end

function PartyHud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PartyHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Bouton « Équipe » (haut-droite, aligné avec les boutons système). Ouvre la popup roster.
	teamBtn = Theme.button(Loc.get("party_team", { count = 0 }), c3(UI.MENU_TEAM))
	teamBtn.AnchorPoint = Vector2.new(1, 0.5)
	teamBtn.Position = UDim2.new(0.99, 0, 0.5, Theme.BUTTON_HEIGHT + 16)
	teamBtn.Size = UDim2.new(0.2, 0, 0, Theme.BUTTON_HEIGHT)
	teamBtn.Selectable = true
	teamBtn.Parent = gui
	teamBtn.Activated:Connect(function()
		if rosterOpen() then
			closeRoster()
		else
			openRoster()
		end
	end)

	-- Bouton « + Invite » AUTONOME (⛔ JAMAIS dans la popup) : seul point d'invitation. Haut-droite.
	inviteBtn = Theme.button(Loc.get("party_invite"), c3(UI.INVITE_BG))
	inviteBtn.AnchorPoint = Vector2.new(1, 0.5)
	inviteBtn.Position = UDim2.fromScale(0.99, 0.5)
	inviteBtn.Size = UDim2.new(0.2, 0, 0, Theme.BUTTON_HEIGHT)
	inviteBtn.Selectable = true
	inviteBtn.Parent = gui
	inviteBtn.Activated:Connect(PartyClient.invite)

	-- « Changer de rôle » : DANS la barre de droite (empilé sous Invite/Équipe), piloté par PrepHud via
	-- PartyHud.setChangeRole. Position/visibilité/nav gérées par refreshButtons (⛔ source unique).
	changeRoleBtn = Theme.button(Loc.get("party_role"), c3(UI.MENU_ROLE))
	changeRoleBtn.AnchorPoint = Vector2.new(1, 0.5)
	changeRoleBtn.Position = UDim2.fromScale(0.99, 0.5)
	changeRoleBtn.Size = UDim2.new(0.2, 0, 0, Theme.BUTTON_HEIGHT)
	changeRoleBtn.Selectable = true
	changeRoleBtn.Visible = false
	changeRoleBtn.Parent = gui
	changeRoleBtn.Activated:Connect(function()
		if changeRoleActivate then
			changeRoleActivate()
		end
	end)

	-- ===== Popup roster (kit, ScreenGui dédié) =====
	rosterGui = Instance.new("ScreenGui")
	rosterGui.Name = "PartyRoster"
	rosterGui.ResetOnSpawn = false
	rosterGui.IgnoreGuiInset = true
	rosterGui.DisplayOrder = 20
	rosterGui.Enabled = false
	rosterGui.Parent = player:WaitForChild("PlayerGui")

	Theme.dimOverlay(rosterGui)

	local dialog = Theme.dialog(Loc.get("party_title", { count = 0 }))
	rosterPanel = dialog.panel
	rosterPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	rosterPanel.Position = UDim2.fromScale(0.5, 0.5)
	rosterPanel.Size = UDim2.fromScale(0.5, 0.62)
	rosterPanel.Parent = rosterGui
	local pSize = Instance.new("UISizeConstraint")
	pSize.MinSize = Vector2.new(320, 300)
	pSize.MaxSize = Vector2.new(460, 480)
	pSize.Parent = rosterPanel
	rosterTitle = rosterPanel:FindFirstChild("ShopLabel", true) :: TextLabel?
	if dialog.close then
		dialog.close.Activated:Connect(closeRoster)
	end

	-- Liste des équipiers (haut du corps).
	rosterList = Instance.new("Frame")
	rosterList.Name = "List"
	rosterList.AnchorPoint = Vector2.new(0.5, 0)
	rosterList.Position = UDim2.fromScale(0.5, 0)
	rosterList.Size = UDim2.fromScale(1, 0.58)
	rosterList.BackgroundTransparency = 1
	rosterList.Parent = dialog.body
	local rList = Instance.new("UIListLayout")
	rList.FillDirection = Enum.FillDirection.Vertical
	rList.Padding = UDim.new(0, 6)
	rList.SortOrder = Enum.SortOrder.LayoutOrder
	rList.Parent = rosterList

	-- Actions (bas du corps) : [Quitter | Rejoindre] puis [+ Invite].
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.AnchorPoint = Vector2.new(0.5, 1)
	actions.Position = UDim2.fromScale(0.5, 1)
	actions.Size = UDim2.fromScale(1, 0.4)
	actions.BackgroundTransparency = 1
	actions.Parent = dialog.body
	local aList = Instance.new("UIListLayout")
	aList.FillDirection = Enum.FillDirection.Vertical
	aList.Padding = UDim.new(0, 8)
	aList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	aList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	aList.SortOrder = Enum.SortOrder.LayoutOrder
	aList.Parent = actions

	leaveRow = Instance.new("Frame")
	leaveRow.Name = "LeaveRejoin"
	leaveRow.Size = UDim2.new(0.96, 0, 0, Theme.BUTTON_HEIGHT)
	leaveRow.BackgroundTransparency = 1
	leaveRow.LayoutOrder = 1
	leaveRow.Parent = actions
	leaveBtn = Theme.button(Loc.get("common_leave"), c3(UI.DANGER_BG))
	leaveBtn.AnchorPoint = Vector2.new(0, 0.5)
	leaveBtn.Position = UDim2.fromScale(0, 0.5)
	leaveBtn.Size = UDim2.fromScale(0.48, 1)
	leaveBtn.Selectable = true
	leaveBtn.Visible = false
	leaveBtn.Parent = leaveRow
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)
	rejoinBtn = Theme.button(Loc.get("common_join"), c3(UI.INVITE_BG))
	rejoinBtn.AnchorPoint = Vector2.new(1, 0.5)
	rejoinBtn.Position = UDim2.fromScale(1, 0.5)
	rejoinBtn.Size = UDim2.fromScale(0.48, 1)
	rejoinBtn.Selectable = true
	rejoinBtn.Visible = false
	rejoinBtn.Parent = leaveRow

	rejoinBtn.Activated:Connect(function()
		Net.event("ReqRejoinTeam"):FireServer({})
	end)

	-- ⛔ PAS de bouton Invite dans la popup — l'invite est le bouton autonome (créé plus haut).

	-- ROND (Keys.BACK) = QUITTER (convention projet : Rond = annuler/quitter PARTOUT). Priorité : ferme la
	-- popup roster si ouverte ; sinon quitte le menu de droite (Invite/Équipe/Changer de rôle) -> déplacement.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Keys.BACK then
			if rosterOpen() then
				closeRoster()
			elseif PartyHud.hasFocus() then
				PartyHud.releaseFocus()
			end
		end
	end)

	-- ===== Remotes -> popups (composant Popup, kit) =====
	local function portalCancel()
		Net.event("ReqPortalChoice"):FireServer({ choice = "CANCEL" })
	end
	Net.event("PartyPopup").OnClientEvent:Connect(function(p: { kind: string, dest: string })
		if p.kind == "JOIN_OR_LEAVE" then
			Popup.show({
				title = Loc.get("portal_join_title"),
				message = Loc.get("portal_join_message"),
				confirm = {
					text = Loc.get("common_join"),
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "JOIN" })
					end,
				},
				cancel = {
					text = Loc.get("common_leave"),
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
					end,
				},
				onEscape = portalCancel,
			})
		else -- LEAVE_OR_CANCEL (équipe en expédition)
			Popup.show({
				title = Loc.get("portal_busy_title"),
				message = Loc.get("portal_busy_message"),
				confirm = {
					text = Loc.get("portal_busy_leave"),
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
					end,
				},
				cancel = { text = Loc.get("common_cancel"), fn = portalCancel },
				onEscape = portalCancel,
			})
		end
	end)

	Net.event("PartyInviteOffer").OnClientEvent
		:Connect(function(p: { fromName: string, fromUserId: number, partyId: string })
			Popup.show({
				title = Loc.get("invite_title"),
				message = Loc.get("invite_offer", { name = p.fromName }),
				image = "rbxthumb://type=AvatarHeadShot&id=" .. p.fromUserId .. "&w=150&h=150",
				confirm = {
					text = Loc.get("common_join"),
					fn = function()
						Net.event("ReqAcceptInvite"):FireServer({ partyId = p.partyId })
					end,
				},
				cancel = { text = Loc.get("common_ignore") },
			})
		end)

	Net.event("PartyState").OnClientEvent:Connect(function(p: {
		partyId: string,
		leaderId: number,
		members: { Member },
		phase: string,
	})
		leaderId = p.leaderId or 0
		members = p.members or {}
		teamPhase = p.phase or ""
		applyState()
	end)

	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		refreshButtons()
	end)

	applyState()
	refreshButtons()

	-- Changement de langue EN DIRECT -> re-localise les libellés (boutons de droite + contenu du roster).
	Loc.changed:Connect(function()
		Theme.setText(inviteBtn, Loc.get("party_invite"))
		Theme.setText(changeRoleBtn, Loc.get("party_role"))
		Theme.setText(leaveBtn, Loc.get("common_leave"))
		Theme.setText(rejoinBtn, Loc.get("common_join"))
		applyState() -- teamBtn (Équipe/Team) + roster (titre, Exclure, lieux)
	end)
end

return PartyHud
