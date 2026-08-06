--!strict
-- PROJET EXPEDITION — MatchReturn : RETOUR AU HUB après la fin d'UNE game (CORE §1.3). Dès SCORING d'une
-- game, laisse l'écran de fin s'afficher (Config.Expedition.SCORE_SECONDS), puis ferme la game et REMET SES
-- participants au Hub (LoadCharacter -> respawn ALIVE au RespawnLocation ; dé-gèle, Vie pleine, caméra). La
-- fin d'UNE game ne touche PAS les autres games en cours (par-game). Phase -> LOBBY (par-joueur). Détruit la
-- game. Autorité serveur. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local Games = require(script.Parent.Games)
local RoleService = require(script.Parent.RoleService)

local MatchReturn = {}

-- SÉQUENCE UNIQUE « ce joueur repart au Hub » (⛔ zéro duplication) : fin de game (ci-dessous) ET abandon
-- individuel (AbandonService) passent par ici. Sort de l'expédition, ré-initialise le rôle, repasse en
-- LOBBY, puis respawn : LoadCharacter donne un perso ALIVE au Hub (seul SpawnLocation actif, cf. Main),
-- dé-gèle, soigne et rend la caméra (onCharacter). L'appelant reste maître du retrait de la game.
function MatchReturn.returnPlayer(player: Player)
	player:SetAttribute(Config.Expedition.IN_EXPEDITION_ATTR, false) -- de retour au Hub
	RoleService.clear(player) -- fin de game = ré-init du rôle
	Games.sendPhaseTo(player, GamePhase.LOBBY) -- hors game
	player:LoadCharacter() -- fresh ALIVE au Hub : dé-gèle + soigne + rend la caméra (onCharacter)
end

function MatchReturn.start()
	Games.onPhase(function(g: Games.Game, phase: string)
		if phase ~= GamePhase.SCORING then
			return
		end
		local participants = Games.connectedParticipants(g) -- photo avant de fermer la game
		task.delay(Config.Expedition.SCORE_SECONDS, function()
			Games.disarm(g)
			for _, player in ipairs(participants) do
				MatchReturn.returnPlayer(player)
			end
			Games.destroy(g)
		end)
	end)
end

return MatchReturn
