--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : UI d'équipe côté client. ROSTER + Quitter l'équipe + Rejoindre
-- mon équipe + POPUP de portail (Rejoindre/Quitter ou Quitter/Annuler). ⛔ PAS d'invite ici : l'invitation
-- (party-aware, accessible manette Triangle) est UNIQUE, dans PrepHud. MASQUÉ en EXPÉDITION (team-UI hors jeu).
-- Le client n'émet que des REQUÊTES ; le serveur (HubGateway) tranche. Le POPUP est critique (sinon blocage).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)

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
local popup: Frame
local popupText: TextLabel
local popupLeft: TextButton
local popupRight: TextButton

-- Reflète l'état d'équipe : roster/boutons visibles SEULEMENT quand on est réellement en équipe.
local function applyState()
	local inParty = partyId ~= "" and memberCount > 0
	rosterLabel.Visible = inParty
	rosterLabel.Text = "Équipe : " .. memberCount .. "/4"
	leaveBtn.Visible = inParty
	rejoinBtn.Visible = inParty
end

local function makeButton(text: string, accent: Color3, posY: number): TextButton
	local b = Theme.button(text, accent)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.fromScale(0.98, posY)
	b.Size = UDim2.fromScale(0.17, 0.06)
	b.Visible = false
	b.Selectable = true
	b.Parent = gui
	return b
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
	rosterLabel.Position = UDim2.fromScale(0.98, 0.16)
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

	leaveBtn = makeButton("Quitter l'équipe", c3(UI.CARD_BG), 0.24)
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)

	rejoinBtn = makeButton("Rejoindre mon équipe", c3(UI.CARD_BG), 0.32)
	rejoinBtn.Activated:Connect(function()
		Net.event("ReqRejoinTeam"):FireServer({})
	end)

	-- Popup de portail (modal).
	popup = Instance.new("Frame")
	popup.Name = "Popup"
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.5, 0.5)
	popup.Size = UDim2.fromScale(0.4, 0.22)
	popup.BackgroundColor3 = c3(UI.PANEL_BG)
	popup.BackgroundTransparency = 0.05
	popup.Visible = false
	popup.ZIndex = 20
	popup.Parent = gui
	local pCorner = Instance.new("UICorner")
	pCorner.CornerRadius = UDim.new(0, 14)
	pCorner.Parent = popup

	popupText = Instance.new("TextLabel")
	popupText.AnchorPoint = Vector2.new(0.5, 0)
	popupText.Position = UDim2.fromScale(0.5, 0.1)
	popupText.Size = UDim2.fromScale(0.9, 0.4)
	popupText.BackgroundTransparency = 1
	popupText.TextColor3 = c3(UI.TEXT)
	popupText.TextScaled = true
	popupText.TextWrapped = true
	popupText.Font = Enum.Font.GothamBold
	popupText.ZIndex = 21
	popupText.Parent = popup
	local ptMax = Instance.new("UITextSizeConstraint")
	ptMax.MaxTextSize = 22
	ptMax.Parent = popupText

	popupLeft = Theme.button("", c3(UI.INVITE_BG))
	popupLeft.AnchorPoint = Vector2.new(0, 1)
	popupLeft.Position = UDim2.fromScale(0.05, 0.9)
	popupLeft.Size = UDim2.fromScale(0.42, 0.3)
	popupLeft.ZIndex = 21
	popupLeft.Parent = popup

	popupRight = Theme.button("", c3(UI.CARD_BG))
	popupRight.AnchorPoint = Vector2.new(1, 1)
	popupRight.Position = UDim2.fromScale(0.95, 0.9)
	popupRight.Size = UDim2.fromScale(0.42, 0.3)
	popupRight.ZIndex = 21
	popupRight.Parent = popup

	local function choose(choice: string)
		popup.Visible = false
		Net.event("ReqPortalChoice"):FireServer({ choice = choice })
	end

	Net.event("PartyPopup").OnClientEvent:Connect(function(p: { kind: string, dest: string })
		if p.kind == "JOIN_OR_LEAVE" then
			popupText.Text =
				"Ton équipe joue ailleurs. Rejoindre l'équipe, ou quitter l'équipe pour aller sur cette map ?"
			Theme.setText(popupLeft, "Rejoindre l'équipe")
			Theme.setText(popupRight, "Quitter l'équipe")
			popupLeft.Activated:Once(function()
				choose("JOIN")
			end)
			popupRight.Activated:Once(function()
				choose("LEAVE")
			end)
		else -- LEAVE_OR_CANCEL
			popupText.Text =
				"Ton équipe est déjà en expédition — impossible de la rejoindre. Quitter l'équipe pour partir, ou annuler ?"
			Theme.setText(popupLeft, "Quitter et partir")
			Theme.setText(popupRight, "Annuler")
			popupLeft.Activated:Once(function()
				choose("LEAVE")
			end)
			popupRight.Activated:Once(function()
				choose("CANCEL")
			end)
		end
		popup.Visible = true
	end)

	-- Invitation « en serveur » (mode LOCAL/Studio) : pastille « X t'invite -> Rejoindre » (l'invite native
	-- ne marche pas en Studio ; ceci permet de former une équipe avec plusieurs instances pour tester).
	local offer = Instance.new("Frame")
	offer.Name = "InviteOffer"
	offer.AnchorPoint = Vector2.new(0.5, 0)
	offer.Position = UDim2.fromScale(0.5, 0.04)
	offer.Size = UDim2.fromScale(0.34, 0.07)
	offer.BackgroundColor3 = c3(UI.PANEL_BG)
	offer.BackgroundTransparency = 0.1
	offer.Visible = false
	offer.ZIndex = 22
	offer.Parent = gui
	local oCorner = Instance.new("UICorner")
	oCorner.CornerRadius = UDim.new(0, 10)
	oCorner.Parent = offer
	local offerText = Instance.new("TextLabel")
	offerText.AnchorPoint = Vector2.new(0, 0.5)
	offerText.Position = UDim2.fromScale(0.03, 0.5)
	offerText.Size = UDim2.fromScale(0.55, 0.7)
	offerText.BackgroundTransparency = 1
	offerText.TextColor3 = c3(UI.TEXT)
	offerText.TextScaled = true
	offerText.TextXAlignment = Enum.TextXAlignment.Left
	offerText.Font = Enum.Font.GothamBold
	offerText.Text = ""
	offerText.ZIndex = 23
	offerText.Parent = offer
	local oMax = Instance.new("UITextSizeConstraint")
	oMax.MaxTextSize = 16
	oMax.Parent = offerText
	local joinBtn = Theme.button("Rejoindre", c3(UI.INVITE_BG))
	joinBtn.AnchorPoint = Vector2.new(1, 0.5)
	joinBtn.Position = UDim2.fromScale(0.98, 0.5)
	joinBtn.Size = UDim2.fromScale(0.28, 0.7)
	joinBtn.ZIndex = 23
	joinBtn.Parent = offer
	local offerPartyId = ""
	Net.event("PartyInviteOffer").OnClientEvent
		:Connect(function(p: { fromName: string, partyId: string })
			offerPartyId = p.partyId
			offerText.Text = p.fromName .. " t'invite"
			offer.Visible = true
		end)
	joinBtn.Activated:Connect(function()
		if offerPartyId ~= "" then
			Net.event("ReqAcceptInvite"):FireServer({ partyId = offerPartyId })
		end
		offer.Visible = false
	end)

	Net.event("PartyState").OnClientEvent:Connect(function(p: {
		partyId: string,
		members: { number },
		phase: string,
	})
		partyId = p.partyId
		memberCount = #p.members
		if memberCount > 1 then
			offer.Visible = false -- on est dans une équipe -> plus d'offre en attente
		end
		applyState()
	end)

	-- Team-UI HORS jeu : masqué pendant l'EXPÉDITION (on gère son équipe au Hub / en prépa, pas en jeu).
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		gui.Enabled = p.phase ~= GamePhase.EXPEDITION
	end)

	applyState()
end

return PartyHud
