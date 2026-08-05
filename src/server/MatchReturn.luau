--!strict
-- PROJET EXPEDITION — MatchReturn : RETOUR AU HUB après la fin de partie (CORE §1.3, « retour HUB »). Dès
-- SCORING, laisse l'écran de fin s'afficher (Config.Expedition.SCORE_SECONDS), puis ferme la session et
-- REMET chaque participant au Hub (LoadCharacter -> respawn ALIVE au RespawnLocation posé par Main : dé-gèle,
-- Vie pleine, caméra rendue). Sans ça, une partie finie laisse les joueurs bloqués dans le monde. Phase ->
-- LOBBY (hors match). Autorité serveur. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)
local MatchSession = require(script.Parent.MatchSession)

local MatchReturn = {}

function MatchReturn.start()
	MatchController.onPhase(function(phase: string)
		if phase ~= GamePhase.SCORING then
			return
		end
		local participants = MatchSession.connectedParticipants() -- photo avant de fermer la session
		task.delay(Config.Expedition.SCORE_SECONDS, function()
			MatchSession.disarm()
			MatchController.setPhase(GamePhase.LOBBY) -- de retour au Hub (hors match)
			for _, player in ipairs(participants) do
				player:SetAttribute(Config.Expedition.IN_EXPEDITION_ATTR, false) -- de retour au Hub : plus en expédition
				player:LoadCharacter() -- fresh ALIVE au Hub : dé-gèle + soigne + rend la caméra (onCharacter)
			end
		end)
	end)
end

return MatchReturn
