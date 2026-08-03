--!strict
-- PROJET EXPEDITION — PlayLoop : orchestration de boucle PROPRE AU MODE JOUER (B-01, PLAY-only). Deux
-- rôles : (1) départ d'expédition — PREPARATION -> EXPEDITION par le pad `StartPrompt` maintenu (B-03,
-- R-CO-60) OU un timer de secours de 30 s (R-GD-03) ; (2) fin de partie — dès que tous les joueurs sont
-- résolus (MatchEndCore, §3.2), passage direct en SCORING sans attendre le COLLAPSE. Autorité serveur.
-- Démarré uniquement en PLAY par Main (le bac à sable TRAINING reste en PREPARATION). Runtime : require instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)
local PlayerStateService = require(script.Parent.PlayerStateService)

local PlayLoop = {}

local PREPARATION_TIMEOUT = 30 -- [À CALIBRER] : secours si personne ne lance (R-GD-03, <30 s dans le monument)

local function startExpedition()
	if MatchController.getPhase() == GamePhase.PREPARATION then
		MatchController.setPhase(GamePhase.EXPEDITION)
	end
end

function PlayLoop.start()
	-- (1) Départ par le pad maintenu (couture StartPrompt, R-GD-45 esprit).
	ProximityPromptService.PromptTriggered:Connect(
		function(prompt: ProximityPrompt, _player: Player)
			if prompt.Name == "StartPrompt" then
				startExpedition()
			end
		end
	)

	-- (1bis) Timer de secours : démarre l'expédition même si personne n'a maintenu le pad.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.PREPARATION then
			task.delay(PREPARATION_TIMEOUT, startExpedition)
		end
	end)

	-- (2) Fin anticipée : tous résolus (EXTRACTED/DEAD/SPECTATING) -> SCORING (§3.2, R-GD-16/45).
	PlayerStateService.onChanged(function()
		local phase = MatchController.getPhase()
		if phase ~= GamePhase.EXPEDITION and phase ~= GamePhase.COLLAPSE then
			return
		end
		-- allResolved({}) est déjà false (0 joueur) : pas besoin de garder #joueurs > 0.
		if MatchEndCore.allResolved(PlayerStateService.allStatuses()) then
			MatchController.setPhase(GamePhase.SCORING)
		end
	end)
end

return PlayLoop
