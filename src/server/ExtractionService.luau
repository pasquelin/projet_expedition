--!strict
-- PROJET EXPEDITION — ExtractionService : extraction volontaire au camp (doc §4.10, R-GD-45). Verse le
-- butin PORTÉ au sécurisé (R-GD-06) puis passe le joueur EXTRACTED (irréversible). Autorité serveur.
-- NB : le puits DROP_ONLY (S7, R-GD-29/30) exige une géométrie de salle -> déféré (greybox plate).
-- Runtime : require par instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DepositService = require(script.Parent.DepositService)
local PlayerStateService = require(script.Parent.PlayerStateService)

local ExtractionService = {}

function ExtractionService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "ExtractPrompt" then
			return
		end
		if PlayerStateService.getStatus(player) ~= "ALIVE" then
			return
		end
		DepositService.secure(player) -- le porté est versé au sécurisé (R-GD-06)
		PlayerStateService.extract(player)
		Net.event("Notice"):FireClient(player, { text = "Extrait ! En attente de l'équipe." })
	end)
end

return ExtractionService
