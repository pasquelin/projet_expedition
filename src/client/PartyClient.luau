--!strict
-- PROJET EXPEDITION — PartyClient : logique CLIENT d'invitation, SOURCE UNIQUE (⛔ pas dupliquée entre
-- PrepHud et PartyHud — l'invite existe dans les DEUX écrans mais UNE seule implémentation ici). Suit le
-- partyId (PartyState) et déclenche l'invitation : ReqInvitePrep (le serveur crée l'équipe si besoin + en
-- LOCAL propose aux autres joueurs), puis invitation NATIVE avec LaunchData=partyId. En Studio l'invite
-- native échoue -> on la saute, l'invitation « en serveur » (PartyInviteOffer) prend le relais.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)

local PartyClient = {}

local partyId = ""
local wantPrompt = false
local started = false

local function nativePrompt()
	if RunService:IsStudio() then
		return -- en Studio l'invite native échoue ; l'invitation « en serveur » relaie
	end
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
