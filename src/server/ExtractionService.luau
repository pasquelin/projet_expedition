--!strict
-- PROJET EXPEDITION — ExtractionService : borne d'extraction. Verse le butin PORTÉ au sécurisé
-- (R-GD-06) et notifie. En PLAY, l'extraction est vraie et irréversible (R-GD-45) : ALIVE->EXTRACTED
-- puis GEL du personnage (ancrage du HumanoidRootPart ; le passage en spectateur est côté client via
-- SpectatorController). En TRAINING (bac à sable), l'extraction NE FIGE PAS le joueur (il continue de
-- tester) — comportement historique inchangé. Autorité serveur. Runtime : require par instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DepositService = require(script.Parent.DepositService)
local CarryService = require(script.Parent.CarryService)
local PlayerStateService = require(script.Parent.PlayerStateService)
local Session = require(script.Parent.Session)

local ExtractionService = {}

-- Fige un personnage extrait (R-GD-45) : ancre le HumanoidRootPart (PAS de PlatformStand -> ragdoll qui
-- s'enfonce, cf. PlayerStateService). Le passage en spectateur est côté client (SpectatorController).
local function freeze(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
end

function ExtractionService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "ExtractPrompt" then
			return
		end
		-- Sécuriser le porté (R-GD-06) : une seule fois, quel que soit le mode (⛔ zéro duplication).
		local wasCarrying = CarryService.isCarrying(player)
		if wasCarrying then
			DepositService.secure(player)
		end
		if Session.isPlay() then
			-- Vrai jeu : s'extraire (volontaire, irréversible R-GD-45) puis geler + spectateur (client).
			if PlayerStateService.extract(player) then
				freeze(player)
				Net.event("Notice")
					:FireClient(player, { text = "Extrait ! Tu observes l'équipe." })
			end
		else
			-- Banc de test : l'extraction ne fige pas (on continue de tester) — comportement historique.
			local text = if wasCarrying
				then "Extrait ! Butin sécurisé."
				else "Rien à extraire (tu ne portes rien)."
			Net.event("Notice"):FireClient(player, { text = text })
		end
	end)
end

return ExtractionService
