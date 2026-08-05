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

type Member = { userId: number, name: string, location: string }

local PartyHud = {}

local player = Players.LocalPlayer
local myUserId = player.UserId
local c3 = UiTemplate.color3
local UI = Config.Ui

local leaderId = 0
local members: { Member } = {}
local teamPhase = "" -- phase de la partie en cours de l'équipe (gate « Rejoindre »)
local phase = GamePhase.LOBBY -- MA phase (cache le bouton Équipe en expédition)

local gui: ScreenGui
local teamBtn: TextButton
local rosterGui: ScreenGui
local rosterPanel: GuiObject
local rosterTitle: TextLabel?
local rosterList: Frame
local inviteBtn: TextButton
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
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, m in ipairs(members) do
		local row = Instance.new("Frame")
		row.Name = "Row_" .. m.userId
		row.Size = UDim2.new(1, 0, 0, 52)
		row.BackgroundColor3 = c3(UI.CARD_BG)
		row.BackgroundTransparency = 0.15
		row.BorderSizePixel = 0
		row.LayoutOrder = i
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 8)
		rc.Parent = row

		local name = Instance.new("TextLabel")
		name.BackgroundTransparency = 1
		name.AnchorPoint = Vector2.new(0, 0)
		name.Position = UDim2.fromScale(0.05, 0.1)
		name.Size = UDim2.fromScale(0.62, 0.5)
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.Font = Enum.Font.FredokaOne
		name.TextScaled = true
		name.TextColor3 = c3(UI.TEXT)
		name.Text = (if m.userId == leaderId then "👑 " else "") .. m.name
		name.Parent = row
		local nMax = Instance.new("UITextSizeConstraint")
		nMax.MaxTextSize = 18
		nMax.Parent = name

		local loc = Instance.new("TextLabel")
		loc.BackgroundTransparency = 1
		loc.AnchorPoint = Vector2.new(0, 1)
		loc.Position = UDim2.fromScale(0.05, 0.92)
		loc.Size = UDim2.fromScale(0.62, 0.38)
		loc.TextXAlignment = Enum.TextXAlignment.Left
		loc.Font = Enum.Font.GothamMedium
		loc.TextScaled = true
		loc.TextColor3 = c3(UI.TEXT_DIM)
		loc.Text = m.location
		loc.Parent = row
		local lMax = Instance.new("UITextSizeConstraint")
		lMax.MaxTextSize = 14
		lMax.Parent = loc

		if iAmLeader() and m.userId ~= myUserId then
			local kick = Theme.button("Exclure", c3(UI.DANGER_BG))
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
	local expedition = phase == GamePhase.EXPEDITION
	inviteBtn.Visible = (n < 4) and not expedition
	teamBtn.Visible = (n >= 2) and not expedition -- ⛔ pas de bouton Équipe en solo
	inviteBtn.Position = UDim2.new(0.99, 0, 0, 16)
	teamBtn.Position = if inviteBtn.Visible
		then UDim2.new(0.99, 0, 0, 16 + Theme.BUTTON_HEIGHT + 6)
		else UDim2.new(0.99, 0, 0, 16)
	if expedition and rosterOpen() then
		closeRoster()
	end
end

-- Met à jour le contenu de la popup + le libellé du bouton Équipe + la visibilité des boutons.
local function applyState()
	local n = memberCount()
	local inTeam = n >= 2
	if rosterTitle then
		rosterTitle.Text = "Équipe " .. n .. "/4"
	end
	Theme.setText(teamBtn, "👥 Équipe " .. n .. "/4")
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

function PartyHud.focusFirst()
	if teamBtn.Visible then
		GuiService.SelectedObject = teamBtn
	end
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
	teamBtn = Theme.button("👥 Équipe", c3(UI.INVITE_BG))
	teamBtn.AnchorPoint = Vector2.new(1, 0)
	teamBtn.Position = UDim2.new(0.99, 0, 0, 8)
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
	inviteBtn = Theme.button("+ Invite", c3(UI.INVITE_BG))
	inviteBtn.AnchorPoint = Vector2.new(1, 0)
	inviteBtn.Position = UDim2.new(0.99, 0, 0, 8)
	inviteBtn.Size = UDim2.new(0.2, 0, 0, Theme.BUTTON_HEIGHT)
	inviteBtn.Selectable = true
	inviteBtn.Parent = gui
	inviteBtn.Activated:Connect(PartyClient.invite)

	-- ===== Popup roster (kit, ScreenGui dédié) =====
	rosterGui = Instance.new("ScreenGui")
	rosterGui.Name = "PartyRoster"
	rosterGui.ResetOnSpawn = false
	rosterGui.IgnoreGuiInset = true
	rosterGui.DisplayOrder = 20
	rosterGui.Enabled = false
	rosterGui.Parent = player:WaitForChild("PlayerGui")

	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Active = true
	dim.Parent = rosterGui

	local dialog = Theme.dialog("Équipe")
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
	leaveBtn = Theme.button("Quitter", c3(UI.DANGER_BG))
	leaveBtn.AnchorPoint = Vector2.new(0, 0.5)
	leaveBtn.Position = UDim2.fromScale(0, 0.5)
	leaveBtn.Size = UDim2.fromScale(0.48, 1)
	leaveBtn.Selectable = true
	leaveBtn.Visible = false
	leaveBtn.Parent = leaveRow
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)
	rejoinBtn = Theme.button("Rejoindre", c3(UI.INVITE_BG))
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

	-- ROND (Keys.BACK) ferme la popup roster (sortie).
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Keys.BACK and rosterOpen() then
			closeRoster()
		end
	end)

	-- ===== Remotes -> popups (composant Popup, kit) =====
	local function portalCancel()
		Net.event("ReqPortalChoice"):FireServer({ choice = "CANCEL" })
	end
	Net.event("PartyPopup").OnClientEvent:Connect(function(p: { kind: string, dest: string })
		if p.kind == "JOIN_OR_LEAVE" then
			Popup.show({
				title = "Équipe",
				message = "Ton équipe joue ailleurs. Rejoindre l'équipe, ou la quitter pour aller sur cette map ?",
				confirm = {
					text = "Rejoindre",
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "JOIN" })
					end,
				},
				cancel = {
					text = "Quitter",
					fn = function()
						Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
					end,
				},
				onEscape = portalCancel,
			})
		else -- LEAVE_OR_CANCEL (équipe en expédition)
			Popup.show({
				title = "Équipe en expédition",
				message = "Ton équipe est déjà en expédition — tu ne peux pas la rejoindre maintenant. Quitter l'équipe pour partir seul sur cette map, ou annuler ?",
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
		teamPhase = p.phase or ""
		applyState()
	end)

	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		refreshButtons()
	end)

	applyState()
	refreshButtons()
end

return PartyHud
