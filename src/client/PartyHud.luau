--!strict
-- PROJET EXPEDITION — PartyHud (brique 3) : UI d'équipe côté client. TOUTE la barre d'équipe est ici,
-- empilée en HAUT-DROITE (source unique, ⛔ zéro dup avec PrepHud) : + Invite, Changer de rôle, roster,
-- Quitter, Rejoindre (masqués en EXPÉDITION). « Invite » et « Changer de rôle » réutilisent la MÊME logique
-- que la prépa : l'invite via PartyClient (source unique) ; « Changer de rôle » déclenche l'ACTION enregistrée
-- par PrepHud (le BOUTON déménage ici, le choix de rôle reste géré par PrepHud/serveur). Les popups (portail +
-- offre d'invitation) passent par le COMPOSANT Popup (kit, source unique). Accès manette : TRIANGLE
-- (Keys.INTERACT) entre/sort de la barre ; la navigation DPad + CROIX (A) valide (natif). Le serveur tranche.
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

local PartyHud = {}

local player = Players.LocalPlayer
local c3 = UiTemplate.color3
local UI = Config.Ui

local partyId = ""
local memberCount = 0
local prepActive = false -- true en prépa : PrepHud pilote le focus manette (la barre se met en retrait ici)

local gui: ScreenGui
local inviteBtn: TextButton
local rosterLabel: TextLabel
local leaveBtn: TextButton
local rejoinBtn: TextButton
local changeRoleBtn: TextButton -- « Changer de rôle » : le BOUTON vit ici (barre équipe), l'ACTION reste PrepHud.
local onChangeRoleFn: (() -> ())? = nil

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

-- ===== Focus manette de la barre d'équipe (Triangle entre/sort ; DPad navigue par géométrie ; A valide) =====
local function firstVisibleButton(): TextButton?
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
	local b = firstVisibleButton()
	if b then
		GuiService.SelectedObject = b
	end
end

function PartyHud.releaseFocus()
	if PartyHud.hasFocus() then
		GuiService.SelectedObject = nil
	end
end

-- PrepHud signale qu'il gère le focus manette (prépa) : la barre d'équipe ne prend PAS le Triangle.
function PartyHud.setPrepActive(active: boolean)
	prepActive = active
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

	-- Barre d'équipe empilée (haut-droite), dans l'ORDRE : Invite, Changer de rôle, [roster], Quitter, Rejoindre.
	-- Invite AU HUB ET en prépa (même logique unique que la prépa, via PartyClient). Toujours dispo.
	inviteBtn = makeSideButton("+ Invite", c3(UI.INVITE_BG), 0.08)
	inviteBtn.Visible = true
	inviteBtn.Activated:Connect(PartyClient.invite)

	-- « Changer de rôle » : le BOUTON vit ici, mais l'ACTION (ré-ouvrir les cartes) reste PrepHud, enregistrée
	-- via PartyHud.onChangeRole. Visibilité pilotée par PrepHud (prépa + rôle choisi) via setChangeRoleVisible.
	changeRoleBtn = makeSideButton("Changer de rôle", c3(UI.CARD_BG), 0.155)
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

	-- Manette : TRIANGLE entre dans la barre d'équipe (focus 1er bouton) / en ressort. Actif seulement au Hub
	-- (hors prépa : PrepHud pilote alors le focus) et si aucune popup n'est ouverte (Popup a la priorité).
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not gui.Enabled or prepActive or Popup.isOpen() then
			return
		end
		if input.KeyCode ~= Keys.INTERACT then
			return
		end
		if PartyHud.hasFocus() then
			PartyHud.releaseFocus()
		else
			PartyHud.focusFirst()
		end
	end)

	-- ===== Remotes -> popups (composant Popup, kit) =====
	-- Convention popup : CONFIRM (bleu, A/Croix) = action positive ; CANCEL (rouge) = négative ; onEscape
	-- (Rond/X) = sortie SÛRE. Pour les portails, la sortie sûre renvoie CANCEL (ne quitte jamais par erreur).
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
		else -- LEAVE_OR_CANCEL (équipe en expédition — même map OU autre map)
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
				cancel = { text = "Ignorer" }, -- fn nil = simple fermeture
			})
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

-- Pilotage du bouton « Changer de rôle » depuis PrepHud (le seul à connaître phase + rôle choisi).
function PartyHud.setChangeRoleVisible(visible: boolean)
	if changeRoleBtn then
		changeRoleBtn.Visible = visible
	end
end

-- PrepHud enregistre ici l'ACTION du bouton « Changer de rôle » (ré-ouvrir les cartes de rôle).
function PartyHud.onChangeRole(fn: () -> ())
	onChangeRoleFn = fn
end

return PartyHud
