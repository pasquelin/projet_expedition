--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : UI d'équipe côté client. Affiche le ROSTER, les boutons Invite
-- (invitation native avec LaunchData=partyId), Quitter l'équipe, Rejoindre mon équipe, et le POPUP de portail
-- (Rejoindre/Quitter ou Quitter/Annuler). Le client n'émet que des REQUÊTES ; le serveur (HubGateway) tranche.
-- Le POPUP est critique : sans lui, un joueur en équipe qui vise une autre map resterait bloqué.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)
local Theme = require(script.Parent.Theme)

local PartyHud = {}

local player = Players.LocalPlayer
local c3 = UiTemplate.color3
local UI = Config.Ui

local partyId = ""
local memberCount = 0
local wantPrompt = false -- on a cliqué Invite en étant solo -> prompter dès qu'on a un partyId

local gui: ScreenGui
local rosterLabel: TextLabel
local leaveBtn: TextButton
local rejoinBtn: TextButton
local popup: Frame
local popupText: TextLabel
local popupLeft: TextButton
local popupRight: TextButton

local function promptInvite()
	local options = Instance.new("ExperienceInviteOptions")
	if partyId ~= "" then
		options.LaunchData = partyId
	end
	pcall(function()
		SocialService:PromptGameInvite(player, options)
	end)
end

-- Reflète l'état d'équipe reçu du serveur.
local function applyState()
	local inParty = partyId ~= "" and memberCount > 0
	rosterLabel.Text = if inParty then ("Équipe : " .. memberCount .. "/4") else "Solo"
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
	rosterLabel.Text = "Solo"
	rosterLabel.Parent = gui
	local rCorner = Instance.new("UICorner")
	rCorner.CornerRadius = UDim.new(0, 8)
	rCorner.Parent = rosterLabel
	local rMax = Instance.new("UITextSizeConstraint")
	rMax.MaxTextSize = 18
	rMax.Parent = rosterLabel

	local inviteBtn = makeButton("+ Invite", c3(UI.INVITE_BG), 0.24)
	inviteBtn.Visible = true
	inviteBtn.Activated:Connect(function()
		if partyId == "" then
			wantPrompt = true
			Net.event("ReqInvitePrep"):FireServer({}) -- crée l'équipe côté serveur, renvoie PartyState
		else
			promptInvite()
		end
	end)

	leaveBtn = makeButton("Quitter l'équipe", c3(UI.CARD_BG), 0.32)
	leaveBtn.Activated:Connect(function()
		Net.event("ReqLeaveParty"):FireServer({})
	end)

	rejoinBtn = makeButton("Rejoindre mon équipe", c3(UI.CARD_BG), 0.4)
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

	local function hidePopup()
		popup.Visible = false
	end
	local function choose(choice: string)
		hidePopup()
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

	Net.event("PartyState").OnClientEvent:Connect(function(p: {
		partyId: string,
		members: { number },
		phase: string,
	})
		partyId = p.partyId
		memberCount = #p.members
		applyState()
		if wantPrompt and partyId ~= "" then
			wantPrompt = false
			promptInvite()
		end
	end)

	applyState()
end

return PartyHud
