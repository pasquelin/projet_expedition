--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : PANNEAU D'ÉQUIPE persistant (haut-droite), bâti sur le KIT
-- (Theme.dialog = panneau ItemShop ; Theme.button). TOUJOURS présent ; son CONTENU s'adapte au contexte
-- (Hub / Préparation / Expédition) :
--   • Roster : un membre par ligne, avec son LIEU (Hub / Préparation / Expédition:<map>).
--   • + Invite : visible tant que l'équipe a < 4 membres (caché à 4/4).
--   • Changer de rôle : piloté par PrepHud (prépa + rôle choisi) — le BOUTON vit ici, l'ACTION reste PrepHud.
--   • Quitter / Rejoindre : à partir de 2 membres (une party de 1 = solo).
--   • Exclure (rouge) : seulement pour le CHEF (créateur = 1ᵉʳ membre), sur les autres membres.
--   • Réduire/agrandir : le X du kit réduit le panneau en une pastille ; en EXPÉDITION il est réduit d'office.
-- Manette : TRIANGLE (Keys.INTERACT) entre dans le panneau / en sort ; DPad navigue ; CROIX (A) valide (natif).
-- Les popups (portail + invitation) passent par le composant Popup. Le serveur (HubGateway) tranche.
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

type Member = { userId: number, name: string, location: string }

local PartyHud = {}

local player = Players.LocalPlayer
local myUserId = player.UserId
local c3 = UiTemplate.color3
local UI = Config.Ui

local leaderId = 0
local members: { Member } = {}
local phase = GamePhase.LOBBY
local minimized = false
local prepActive = false -- true en prépa : PrepHud pilote le focus manette
local onChangeRoleFn: (() -> ())? = nil

local gui: ScreenGui
local panel: GuiObject
local titleLabel: TextLabel?
local rosterScroll: ScrollingFrame
local inviteBtn: TextButton
local changeRoleBtn: TextButton
local leaveBtn: TextButton
local rejoinBtn: TextButton
local chip: TextButton -- pastille « Équipe (n) » quand réduit

local function memberCount(): number
	return #members
end

local function iAmLeader(): boolean
	return leaderId == myUserId and memberCount() >= 2
end

-- (Re)construit les lignes du roster (nom + lieu + Exclure si je suis chef). Kit pour les boutons.
local function rebuildRoster()
	for _, child in ipairs(rosterScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, m in ipairs(members) do
		local row = Instance.new("Frame")
		row.Name = "Row_" .. m.userId
		row.Size = UDim2.new(1, 0, 0, 46)
		row.BackgroundColor3 = c3(UI.CARD_BG)
		row.BackgroundTransparency = 0.25
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 6)
		rc.Parent = row

		local isLeaderRow = m.userId == leaderId
		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.AnchorPoint = Vector2.new(0, 0)
		name.Position = UDim2.fromScale(0.04, 0.08)
		name.Size = UDim2.fromScale(0.55, 0.5)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextYAlignment = Enum.TextYAlignment.Center
		name.Font = Enum.Font.GothamBold
		name.TextScaled = true
		name.TextColor3 = c3(UI.TEXT)
		name.Text = (if isLeaderRow then "👑 " else "") .. m.name
		name.Parent = row
		local nMax = Instance.new("UITextSizeConstraint")
		nMax.MaxTextSize = 16
		nMax.Parent = name

		local loc = Instance.new("TextLabel")
		loc.BackgroundTransparency = 1
		loc.AnchorPoint = Vector2.new(0, 1)
		loc.Position = UDim2.fromScale(0.04, 0.94)
		loc.Size = UDim2.fromScale(0.55, 0.42)
		loc.TextXAlignment = Enum.TextXAlignment.Left
		loc.TextYAlignment = Enum.TextYAlignment.Center
		loc.Font = Enum.Font.Gotham
		loc.TextScaled = true
		loc.TextColor3 = c3(UI.TEXT_DIM)
		loc.Text = m.location
		loc.Parent = row
		local lMax = Instance.new("UITextSizeConstraint")
		lMax.MaxTextSize = 13
		lMax.Parent = loc

		-- Chat privé 1v1 avec un équipier (autre que moi) : ouvre le canal (onglet dans le chat natif).
		if m.userId ~= myUserId then
			local chat = Theme.button("💬", c3(UI.INVITE_BG))
			chat.AnchorPoint = Vector2.new(1, 0.5)
			chat.Position = UDim2.fromScale(0.97, 0.5)
			chat.Size = UDim2.fromScale(0.15, 0.72)
			chat.Selectable = true
			chat.Parent = row
			local dmId = m.userId
			chat.Activated:Connect(function()
				Net.event("ReqWhisper"):FireServer({ userId = dmId })
			end)
		end
		-- Exclure : seulement si JE suis chef et que la ligne n'est pas moi (à gauche du bouton chat).
		if iAmLeader() and m.userId ~= myUserId then
			local kick = Theme.button("Exclure", c3(UI.DANGER_BG))
			kick.AnchorPoint = Vector2.new(1, 0.5)
			kick.Position = UDim2.fromScale(0.8, 0.5)
			kick.Size = UDim2.fromScale(0.15, 0.72)
			kick.Selectable = true
			kick.Parent = row
			local targetId = m.userId
			kick.Activated:Connect(function()
				Net.event("ReqKick"):FireServer({ userId = targetId })
			end)
		end
		row.Parent = rosterScroll
	end
end

local function applyState()
	local n = memberCount()
	local inTeam = n >= 2 -- une party de 1 = solo
	if titleLabel then
		titleLabel.Text = if n > 0 then "Équipe " .. n .. "/4" else "Équipe"
	end
	rebuildRoster()
	inviteBtn.Visible = n < 4 -- caché à 4/4
	leaveBtn.Visible = inTeam
	rejoinBtn.Visible = inTeam
	Theme.setText(chip, "👥 Équipe" .. (if n > 0 then " " .. n else ""))
end

-- Réduit/agrandit le panneau (pastille quand réduit). En EXPÉDITION on force la réduction (place à l'HUD).
local function setMinimized(v: boolean)
	minimized = v
	local forced = phase == GamePhase.EXPEDITION
	panel.Visible = not (v or forced)
	chip.Visible = v or forced
	if
		(v or forced)
		and GuiService.SelectedObject
		and GuiService.SelectedObject:IsDescendantOf(panel)
	then
		GuiService.SelectedObject = nil
	end
end

-- ===== Focus manette (Triangle entre/sort ; DPad par géométrie ; A valide) =====
local function firstFocusable(): TextButton?
	if chip.Visible then
		return chip
	end
	for _, b in { inviteBtn, changeRoleBtn, leaveBtn, rejoinBtn } do
		if b and b.Visible then
			return b
		end
	end
	return nil
end

function PartyHud.hasFocus(): boolean
	local cur = GuiService.SelectedObject
	return cur ~= nil and cur:IsDescendantOf(gui)
end

function PartyHud.focusFirst()
	if chip.Visible then
		setMinimized(false) -- agrandir avant de focaliser le contenu
	end
	local b = firstFocusable()
	if b then
		GuiService.SelectedObject = b
	end
end

function PartyHud.releaseFocus()
	if PartyHud.hasFocus() then
		GuiService.SelectedObject = nil
	end
end

function PartyHud.setPrepActive(active: boolean)
	prepActive = active
end

-- Pilotage du bouton « Changer de rôle » depuis PrepHud (seul à connaître phase + rôle choisi).
function PartyHud.setChangeRoleVisible(visible: boolean)
	if changeRoleBtn then
		changeRoleBtn.Visible = visible
	end
end

function PartyHud.onChangeRole(fn: () -> ())
	onChangeRoleFn = fn
end

function PartyHud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PartyHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Panneau du kit, placé à DROITE, persistant (pas modal). Le X du kit = réduire.
	local dialog = Theme.dialog("Équipe")
	panel = dialog.panel
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.fromScale(0.99, 0.5)
	panel.Size = UDim2.fromScale(0.24, 0.62)
	panel.Parent = gui
	local pSize = Instance.new("UISizeConstraint")
	pSize.MinSize = Vector2.new(180, 240)
	pSize.MaxSize = Vector2.new(360, 560)
	pSize.Parent = panel
	titleLabel = panel:FindFirstChild("ShopLabel", true) :: TextLabel?
	if dialog.close then
		dialog.close.Activated:Connect(function()
			setMinimized(true)
		end)
	end

	-- Zone roster (scroll) en haut du corps ; actions empilées en bas.
	rosterScroll = Instance.new("ScrollingFrame")
	rosterScroll.Name = "Roster"
	rosterScroll.AnchorPoint = Vector2.new(0.5, 0)
	rosterScroll.Position = UDim2.fromScale(0.5, 0)
	rosterScroll.Size = UDim2.fromScale(1, 0.52)
	rosterScroll.BackgroundTransparency = 1
	rosterScroll.BorderSizePixel = 0
	rosterScroll.ScrollBarThickness = 4
	rosterScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	rosterScroll.CanvasSize = UDim2.new()
	rosterScroll.Parent = dialog.body
	local rList = Instance.new("UIListLayout")
	rList.FillDirection = Enum.FillDirection.Vertical
	rList.Padding = UDim.new(0, 4)
	rList.SortOrder = Enum.SortOrder.LayoutOrder
	rList.Parent = rosterScroll

	-- Actions empilées en bas du corps.
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.AnchorPoint = Vector2.new(0.5, 1)
	actions.Position = UDim2.fromScale(0.5, 1)
	actions.Size = UDim2.fromScale(1, 0.46)
	actions.BackgroundTransparency = 1
	actions.Parent = dialog.body
	local aList = Instance.new("UIListLayout")
	aList.FillDirection = Enum.FillDirection.Vertical
	aList.Padding = UDim.new(0, 6)
	aList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	aList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	aList.SortOrder = Enum.SortOrder.LayoutOrder
	aList.Parent = actions

	local function makeAction(text: string, accent: Color3, order: number): TextButton
		local b = Theme.button(text, accent)
		b.Size = UDim2.fromScale(0.94, 0.22)
		b.LayoutOrder = order
		b.Selectable = true
		b.Parent = actions
		return b
	end

	inviteBtn = makeAction("+ Invite", c3(UI.INVITE_BG), 1)
	inviteBtn.Activated:Connect(PartyClient.invite)
	changeRoleBtn = makeAction("Changer de rôle", c3(UI.CARD_BG), 2)
	changeRoleBtn.Visible = false
	changeRoleBtn.Activated:Connect(function()
		if onChangeRoleFn then
			onChangeRoleFn()
		end
	end)
	leaveBtn = makeAction("Quitter l'équipe", c3(UI.DANGER_BG), 3)
	leaveBtn.Visible = false
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)
	rejoinBtn = makeAction("Rejoindre mon équipe", c3(UI.CARD_BG), 4)
	rejoinBtn.Visible = false
	rejoinBtn.Activated:Connect(function()
		Net.event("ReqRejoinTeam"):FireServer({})
	end)

	-- Pastille « réduit » (kit) : cliquer pour agrandir.
	chip = Theme.button("👥 Équipe", c3(UI.INVITE_BG))
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.Position = UDim2.fromScale(0.99, 0.06)
	chip.Size = UDim2.fromScale(0.16, 0.06)
	chip.Selectable = true
	chip.Visible = false
	chip.Parent = gui
	chip.Activated:Connect(function()
		setMinimized(false)
	end)

	-- Manette : TRIANGLE entre/sort du panneau (actif hors prépa — PrepHud pilote alors le focus — et si aucune
	-- popup n'est ouverte). ROND (Keys.BACK) réduit le panneau (sortie).
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or prepActive or Popup.isOpen() then
			return
		end
		if input.KeyCode == Keys.INTERACT then
			if PartyHud.hasFocus() then
				PartyHud.releaseFocus()
			else
				PartyHud.focusFirst()
			end
		elseif input.KeyCode == Keys.BACK and PartyHud.hasFocus() then
			PartyHud.releaseFocus()
			setMinimized(true)
		end
	end)

	-- ===== Remotes =====
	local function portalCancel()
		Net.event("ReqPortalChoice"):FireServer({ choice = "CANCEL" })
	end
	Net.event("PartyPopup").OnClientEvent:Connect(function(p: { kind: string, dest: string })
		if p.kind == "JOIN_OR_LEAVE" then
			Popup.show({
				title = "Équipe",
				message = "Ton équipe joue ailleurs. Rejoindre l'équipe, ou la quitter pour aller sur cette map ?",
				confirm = {
					text = "Rejoindre l'équipe",
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "JOIN" })
					end,
				},
				cancel = {
					text = "Quitter l'équipe",
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
					end,
				},
				onEscape = portalCancel,
			})
		else -- LEAVE_OR_CANCEL (équipe en expédition)
			Popup.show({
				title = "Équipe en expédition",
				message = "Impossible de rejoindre ton équipe maintenant. Quitter l'équipe pour partir sur cette map, ou annuler ?",
				confirm = {
					text = "Quitter et partir",
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
					end,
				},
				cancel = { text = "Annuler", fn = portalCancel },
				onEscape = portalCancel,
			})
		end
	end)

	Net.event("PartyInviteOffer").OnClientEvent
		:Connect(function(p: { fromName: string, partyId: string })
			Popup.show({
				title = "Invitation",
				message = p.fromName .. " t'invite dans son équipe.",
				confirm = {
					text = "Rejoindre",
					fn = function()
						Net.event("ReqAcceptInvite"):FireServer({ partyId = p.partyId })
					end,
				},
				cancel = { text = "Ignorer" },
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
		applyState()
	end)

	-- La phase pilote la réduction d'office en EXPÉDITION (place à l'HUD) et l'agrandissement au retour.
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		setMinimized(minimized) -- ré-applique (forced dépend de la phase)
	end)

	applyState()
	setMinimized(false)
end

return PartyHud
