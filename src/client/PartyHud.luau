--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : UI d'équipe côté client. TOUTE la barre d'équipe est ici,
-- empilée en HAUT-DROITE (source unique, ⛔ zéro dup avec PrepHud) : + Invite, ↻ Change role, roster,
-- Quitter, Rejoindre (masqués en EXPÉDITION). « Invite » et « Change role » réutilisent la MÊME logique que
-- la prépa : l'invite via PartyClient (source unique), et « Change role » déclenche l'ACTION enregistrée par
-- PrepHud (le BOUTON déménage ici, le choix de rôle reste géré par PrepHud/serveur). Les MODALES (popup de
-- portail + offre d'invitation en LOCAL) passent par le KIT thématisé (Theme.dialog = panneau ItemShop) dans
-- un ScreenGui DÉDIÉ à DisplayOrder élevé -> plus aucun ZIndex manuel. Accès manette = TRIANGLE
-- (Keys.INTERACT) / ROND (Keys.BACK). Le serveur (HubGateway) tranche.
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

local PartyHud = {}

local player = Players.LocalPlayer
local c3 = UiTemplate.color3
local UI = Config.Ui

local partyId = ""
local memberCount = 0

local gui: ScreenGui
local rosterLabel: TextLabel
local leaveBtn: TextButton
local rejoinBtn: TextButton
local changeRoleBtn: TextButton -- « ↻ Change role » : le BOUTON vit ici (stack équipe), l'ACTION reste PrepHud.
local onChangeRoleFn: (() -> ())? = nil

-- Modale (une seule, réutilisée). Actions courantes stockées -> pas d'empilement de connexions.
local modalGui: ScreenGui
local msgLabel: TextLabel
local primaryBtn: TextButton
local secondaryBtn: TextButton
local titleLabel: TextLabel?
local curPrimary: (() -> ())? = nil
local curSecondary: (() -> ())? = nil

local function applyState()
	-- Une party de 1 n'existe que pour pouvoir inviter : elle est SOLO visuellement. On n'est « en équipe »
	-- (roster + Quitter + Rejoindre) qu'à partir de 2 membres (correction : « Équipe : 1/4 » en solo).
	local inParty = partyId ~= "" and memberCount >= 2
	rosterLabel.Visible = inParty
	rosterLabel.Text = "Équipe : " .. memberCount .. "/4"
	leaveBtn.Visible = inParty
	rejoinBtn.Visible = inParty
end

local function makeSideButton(text: string, accent: Color3, posY: number): TextButton
	local b = Theme.button(text, accent)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.fromScale(0.98, posY)
	b.Size = UDim2.fromScale(0.17, 0.06)
	b.Visible = false
	b.Selectable = true
	b.Parent = gui
	return b
end

local function hideModal()
	modalGui.Enabled = false
	curPrimary = nil
	curSecondary = nil
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(modalGui) then
		GuiService.SelectedObject = nil
	end
end

-- Affiche la modale thématisée : titre + message + 2 boutons (primaire = action « interaction »/Triangle).
local function showModal(
	title: string,
	message: string,
	primaryText: string,
	primaryFn: () -> (),
	secondaryText: string,
	secondaryFn: () -> ()
)
	if titleLabel then
		titleLabel.Text = title
	end
	msgLabel.Text = message
	Theme.setText(primaryBtn, primaryText)
	Theme.setText(secondaryBtn, secondaryText)
	curPrimary = primaryFn
	curSecondary = secondaryFn
	modalGui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = primaryBtn -- manette : focus sur l'action primaire (Croix pour valider)
	end
end

function PartyHud.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "PartyHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	rosterLabel = Instance.new("TextLabel")
	rosterLabel.Name = "Roster"
	rosterLabel.AnchorPoint = Vector2.new(1, 0.5)
	rosterLabel.Position = UDim2.fromScale(0.98, 0.23)
	rosterLabel.Size = UDim2.fromScale(0.17, 0.05)
	rosterLabel.BackgroundColor3 = c3(UI.PANEL_BG)
	rosterLabel.BackgroundTransparency = 0.3
	rosterLabel.TextColor3 = c3(UI.TEXT)
	rosterLabel.TextScaled = true
	rosterLabel.Font = Enum.Font.GothamBold
	rosterLabel.Text = ""
	rosterLabel.Visible = false
	rosterLabel.Parent = gui
	local rCorner = Instance.new("UICorner")
	rCorner.CornerRadius = UDim.new(0, 8)
	rCorner.Parent = rosterLabel
	local rMax = Instance.new("UITextSizeConstraint")
	rMax.MaxTextSize = 18
	rMax.Parent = rosterLabel

	-- Barre d'équipe empilée (haut-droite), dans l'ORDRE : Invite, Change role, [roster], Quitter, Rejoindre.
	-- Invite AU HUB ET en prépa (même logique unique que la prépa, via PartyClient). Toujours dispo.
	local inviteBtn = makeSideButton("+ Invite", c3(UI.INVITE_BG), 0.08)
	inviteBtn.Visible = true
	inviteBtn.Activated:Connect(PartyClient.invite)

	-- « ↻ Change role » : le BOUTON vit ici, mais l'ACTION (ré-ouvrir les cartes) reste PrepHud, enregistrée
	-- via PartyHud.onChangeRole. Visibilité pilotée par PrepHud (prépa + rôle choisi) via setChangeRoleVisible.
	changeRoleBtn = makeSideButton("↻ Change role", c3(UI.CARD_BG), 0.155)
	changeRoleBtn.Activated:Connect(function()
		if onChangeRoleFn then
			onChangeRoleFn()
		end
	end)

	leaveBtn = makeSideButton("Quitter l'équipe", c3(UI.CARD_BG), 0.305)
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)
	rejoinBtn = makeSideButton("Rejoindre mon équipe", c3(UI.CARD_BG), 0.38)
	rejoinBtn.Activated:Connect(function()
		Net.event("ReqRejoinTeam"):FireServer({})
	end)

	-- ===== Modale (ScreenGui dédié, au-dessus de tout : plus de ZIndex manuel) =====
	modalGui = Instance.new("ScreenGui")
	modalGui.Name = "PartyModal"
	modalGui.ResetOnSpawn = false
	modalGui.IgnoreGuiInset = true
	modalGui.DisplayOrder = 30
	modalGui.Enabled = false
	modalGui.Parent = player:WaitForChild("PlayerGui")

	-- Voile assombrissant (focalise + capte les clics hors dialogue).
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Parent = modalGui

	local dialog = Theme.dialog("Équipe")
	dialog.panel.AnchorPoint = Vector2.new(0.5, 0.5)
	dialog.panel.Position = UDim2.fromScale(0.5, 0.5)
	dialog.panel.Size = UDim2.fromScale(0.34, 0.42)
	dialog.panel.Parent = modalGui
	titleLabel = dialog.panel:FindFirstChild("ShopLabel", true) :: TextLabel?

	msgLabel = Instance.new("TextLabel")
	msgLabel.AnchorPoint = Vector2.new(0.5, 0)
	msgLabel.Position = UDim2.fromScale(0.5, 0.03)
	msgLabel.Size = UDim2.fromScale(0.94, 0.5)
	msgLabel.BackgroundTransparency = 1
	msgLabel.TextColor3 = c3(UI.TEXT)
	msgLabel.TextScaled = true
	msgLabel.TextWrapped = true
	msgLabel.Font = Enum.Font.GothamBold
	msgLabel.Text = ""
	msgLabel.Parent = dialog.body
	local mMax = Instance.new("UITextSizeConstraint")
	mMax.MaxTextSize = 20
	mMax.Parent = msgLabel

	primaryBtn = Theme.button("", c3(UI.INVITE_BG))
	primaryBtn.AnchorPoint = Vector2.new(0.5, 1)
	primaryBtn.Position = UDim2.fromScale(0.5, 0.74)
	primaryBtn.Size = UDim2.fromScale(0.86, 0.18)
	primaryBtn.Selectable = true
	primaryBtn.Parent = dialog.body
	secondaryBtn = Theme.button("", c3(UI.CARD_BG))
	secondaryBtn.AnchorPoint = Vector2.new(0.5, 1)
	secondaryBtn.Position = UDim2.fromScale(0.5, 0.98)
	secondaryBtn.Size = UDim2.fromScale(0.86, 0.18)
	secondaryBtn.Selectable = true
	secondaryBtn.Parent = dialog.body
	primaryBtn.NextSelectionDown = secondaryBtn
	secondaryBtn.NextSelectionUp = primaryBtn

	primaryBtn.Activated:Connect(function()
		local f = curPrimary
		hideModal()
		if f then
			f()
		end
	end)
	secondaryBtn.Activated:Connect(function()
		local f = curSecondary
		hideModal()
		if f then
			f()
		end
	end)
	if dialog.close then
		dialog.close.Activated:Connect(hideModal) -- X = fermer sans agir
	end

	-- Manette : TRIANGLE (Keys.INTERACT) = valide l'action PRIMAIRE ; ROND (Keys.BACK) = action SECONDAIRE
	-- (sortir / annuler). Convention unique du projet.
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not modalGui.Enabled then
			return
		end
		if input.KeyCode == Keys.INTERACT then
			local f = curPrimary
			hideModal()
			if f then
				f()
			end
		elseif input.KeyCode == Keys.BACK then
			local f = curSecondary
			hideModal()
			if f then
				f()
			end
		end
	end)

	-- ===== Remotes =====
	Net.event("PartyPopup").OnClientEvent:Connect(function(p: { kind: string, dest: string })
		if p.kind == "JOIN_OR_LEAVE" then
			showModal(
				"Équipe",
				"Ton équipe joue ailleurs. Rejoindre l'équipe, ou la quitter pour aller sur cette map ?",
				"Rejoindre l'équipe",
				function()
					Net.event("ReqPortalChoice"):FireServer({ choice = "JOIN" })
				end,
				"Quitter l'équipe",
				function()
					Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
				end
			)
		else -- LEAVE_OR_CANCEL
			showModal(
				"Équipe en expédition",
				"Impossible de rejoindre ton équipe maintenant. Quitter l'équipe pour partir sur cette map, ou annuler ?",
				"Quitter et partir",
				function()
					Net.event("ReqPortalChoice"):FireServer({ choice = "LEAVE" })
				end,
				"Annuler",
				function()
					Net.event("ReqPortalChoice"):FireServer({ choice = "CANCEL" })
				end
			)
		end
	end)

	Net.event("PartyInviteOffer").OnClientEvent
		:Connect(function(p: { fromName: string, partyId: string })
			showModal(
				"Invitation",
				p.fromName .. " t'invite dans son équipe.",
				"Rejoindre",
				function()
					Net.event("ReqAcceptInvite"):FireServer({ partyId = p.partyId })
				end,
				"Ignorer",
				function() end
			)
		end)

	Net.event("PartyState").OnClientEvent:Connect(function(p: {
		partyId: string,
		members: { number },
		phase: string,
	})
		partyId = p.partyId
		memberCount = #p.members
		applyState()
	end)

	-- Team-UI (roster/boutons) masqué en EXPÉDITION (on gère son équipe au Hub / en prépa).
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		gui.Enabled = p.phase ~= GamePhase.EXPEDITION
	end)

	applyState()
end

-- Pilotage du bouton « ↻ Change role » depuis PrepHud (le seul à connaître phase + rôle choisi).
function PartyHud.setChangeRoleVisible(visible: boolean)
	if changeRoleBtn then
		changeRoleBtn.Visible = visible
	end
end

-- PrepHud enregistre ici l'ACTION du bouton « Change role » (ré-ouvrir les cartes de rôle).
function PartyHud.onChangeRole(fn: () -> ())
	onChangeRoleFn = fn
end

return PartyHud
