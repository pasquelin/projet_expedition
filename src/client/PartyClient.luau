--!strict
-- PROJET EXPEDITION — PartyClient : logique CLIENT d'invitation, SOURCE UNIQUE (⛔ pas dupliquée entre
-- PrepHud et PartyHud — l'invite existe dans les DEUX écrans mais UNE seule implémentation ici). Suit le
-- partyId (PartyState) et déclenche l'invitation : ReqInvitePrep (le serveur crée l'équipe si besoin + en
-- LOCAL propose aux autres joueurs via PartyInviteOffer), PUIS ouvre le panneau d'invitation NATIF Roblox
-- (LaunchData=partyId) — MÊME en Studio. Les deux coexistent : le natif pour inviter un vrai ami, le relais
-- serveur pour tester l'équipe en multi-instances local. ⛔ AUCUN binding manette : Invite est un GuiButton.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Net = require(ReplicatedStorage.Shared.Net)

local PartyClient = {}

local partyId = ""
local wantPrompt = false
local started = false

-- Ouvre le panneau d'invitation NATIF Roblox (ExperienceInviteOptions + LaunchData=partyId), TOUJOURS — y
-- compris en Studio (le panneau s'ouvre ; son chargement d'amis peut échouer en local, sans conséquence pour
-- le jeu). En parallèle, le serveur a déjà relayé l'offre (PartyInviteOffer) aux autres clients -> l'invite
-- multi-instances reste testable en local. pcall : une erreur d'ouverture ne casse rien.
local function nativePrompt()
	local options = Instance.new("ExperienceInviteOptions")
	if partyId ~= "" then
		options.LaunchData = partyId
	end
	pcall(function()
		SocialService:PromptGameInvite(Players.LocalPlayer, options)
	end)
end

-- À appeler au clic d'un bouton Invite (Hub ou prépa). Crée l'équipe côté serveur puis prompte.
function PartyClient.invite()
	wantPrompt = true
	Net.event("ReqInvitePrep"):FireServer({})
end

function PartyClient.start()
	if started then
		return
	end
	started = true
	Net.event("PartyState").OnClientEvent:Connect(function(p: {
		partyId: string,
		members: { number },
		phase: string,
	})
		partyId = p.partyId
		if wantPrompt and partyId ~= "" then
			wantPrompt = false
			nativePrompt()
		end
	end)
end

return PartyClient
