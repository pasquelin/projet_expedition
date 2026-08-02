--!strict
-- PROJET EXPEDITION — ExtractionService : borne d'extraction. Verse le butin PORTÉ au sécurisé
-- (R-GD-06) et notifie. Dans la carte ENTRAÎNEMENT (bac à sable) l'extraction NE FIGE PAS le joueur
-- (il continue de tester) — l'état EXTRACTED -> spectateur du vrai jeu (R-GD-45) sera géré par un
-- SpectatorController dédié plus tard. Autorité serveur. Runtime : require par instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DepositService = require(script.Parent.DepositService)
local CarryService = require(script.Parent.CarryService)

local ExtractionService = {}

function ExtractionService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "ExtractPrompt" then
			return
		end
		if CarryService.isCarrying(player) then
			DepositService.secure(player) -- le porté est versé au sécurisé (R-GD-06)
			Net.event("Notice"):FireClient(player, { text = "Extrait ! Butin sécurisé." })
		else
			Net.event("Notice")
				:FireClient(player, { text = "Rien à extraire (tu ne portes rien)." })
		end
	end)
end

return ExtractionService
