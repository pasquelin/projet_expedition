--!strict
-- PROJET EXPEDITION — ExitService : la SORTIE d'une carte de match (§1.4 amendé). Le Model `Portal` posé
-- dans la carte, avec Destination = la carte Hub, est LA sortie : marcher sur son `Ground` en EXPÉDITION
-- fait quitter la carte — le joueur devient SPECTATEUR de ceux qui restent, sans malus, et garde ce que
-- l'équipe a mis dans le coffre. Il RESTE membre de la game (il aura l'écran de fin) ; c'est MatchResolver
-- qui voit la carte se vider et termine la partie (le dernier sorti la clôt). Un joueur encore dans la
-- carte quand le chrono tombe à zéro = échec, 0 point.
--
-- ⛔ zéro duplication : la couture portail est lue par PortalScan (lecteur unique), le motif touch+cooldown
-- vient de StepTrigger, la règle est dans ExitCore (pur) et le passage spectateur est celui de
-- PlayerStateService. Câblage UNE fois par carte au démarrage (jamais par transition de phase : plusieurs
-- games partagent la même carte physique en brique 2). Autorité serveur. Require par instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local ExitCore = require(ReplicatedStorage.Shared.Core.ExitCore)
local Games = require(script.Parent.Games)
local PlayerStateService = require(script.Parent.PlayerStateService)
local PortalScan = require(script.Parent.PortalScan)
local StepTrigger = require(script.Parent.StepTrigger)

local ExitService = {}

-- Marcher sur ce portail → le joueur QUITTE la carte : spectateur des restants, marqué « sorti » dans sa
-- game. MatchResolver fait le reste (carte vide -> fin de partie).
local function wirePortal(ground: BasePart, mapName: string)
	StepTrigger.on(ground, Config.Expedition.PORTAL_COOLDOWN, function(player: Player)
		local g = Games.ofPlayer(player)
		if
			not (
				g
				and ExitCore.shouldExit({
					active = g.active,
					phase = g.phase,
					gameDest = g.dest,
					mapName = mapName,
				})
			)
		then
			return
		end
		g.exited[player] = true -- sorti VIVANT : compte pour l'issue (le butin du coffre est validé)
		PlayerStateService.exit(player) -- spectateur, sans mort ni vie consommée
	end)
end

-- Câble les portails de SORTIE de TOUTES les cartes de match (tout sauf le Hub et le sas de prépa, qui ont
-- déjà leurs propres consommateurs : HubPortals et PrepFlow).
function ExitService.start()
	task.spawn(function()
		local maps = Workspace:WaitForChild(Config.Maps.FOLDER)
		local count = 0
		for _, map in ipairs(maps:GetChildren()) do
			if map.Name == Config.Hub.MAP or map.Name == Config.Prep.MAP then
				continue
			end
			PortalScan.each(map, function(ground: BasePart, dest: string, _model: Instance)
				if dest ~= Config.Hub.MAP then
					return -- ce portail mène ailleurs : il ne fait pas sortir de l'expédition
				end
				wirePortal(ground, map.Name)
				count += 1
			end)
		end
		print(
			"[ExitService] " .. count .. " portail(s) de sortie câblé(s) sur les cartes de match."
		)
	end)
end

return ExitService
