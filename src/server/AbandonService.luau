--!strict
-- PROJET EXPEDITION — AbandonService : ABANDON INDIVIDUEL depuis une carte de match (CORE §11 « quitter sans
-- attendre l'équipe, sans pénalité »). Dans une carte de match, un Model `Portal` avec Destination = la carte
-- Hub devient un RETOUR AU HUB : marcher sur son `Ground` en EXPÉDITION sort le joueur de sa game et le
-- renvoie au Hub. Sans malus et SANS nouvelle issue (MatchIssue reste fermé) : le partant est simplement
-- retiré des comptes, et MatchResolver (Heartbeat) re-tranche tout seul — un DOWNED qui abandonne débloque
-- donc l'EXTRACTION de ses coéquipiers vivants (§1.4). Il EMPORTE SA MISE : ce qu'il avait déposé sort du
-- butin sécurisé de l'équipe (SecuredStore.forfeit — amendement de R-GD-40, décision propriétaire).
--
-- ⛔ zéro duplication : la couture portail est lue par PortalScan (lecteur unique), le motif touch+cooldown
-- vient de StepTrigger, les règles sont dans AbandonCore (pur) et le retour Hub est la séquence unique
-- MatchReturn.returnPlayer. Câblage UNE fois par carte au démarrage (jamais par transition de phase :
-- plusieurs games partagent la même carte physique en brique 2). Autorité serveur. Require par instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local AbandonCore = require(ReplicatedStorage.Shared.Core.AbandonCore)
local Games = require(script.Parent.Games)
local MatchReturn = require(script.Parent.MatchReturn)
local SecuredStore = require(script.Parent.SecuredStore)
local PortalScan = require(script.Parent.PortalScan)
local StepTrigger = require(script.Parent.StepTrigger)

local AbandonService = {}

local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)

-- Ce joueur est-il en EXPÉDITION sur CETTE carte ? (état par-joueur / par-game, résolu au contact)
local function inExpeditionOn(player: Player, mapName: string): boolean
	local g = Games.ofPlayer(player)
	return g ~= nil and g.active and g.phase == GamePhase.EXPEDITION and g.dest == mapName
end

-- Marcher sur ce portail → (si abandon) sortir de la game puis retour Hub ; fermer la game si elle se vide.
local function wirePortal(ground: BasePart, dest: string, mapName: string)
	StepTrigger.on(ground, RETRIGGER_COOLDOWN, function(player: Player)
		if not AbandonCore.shouldReturn(inExpeditionOn(player, mapName), dest, Config.Hub.MAP) then
			return
		end
		local g = Games.ofPlayer(player)
		if g then
			SecuredStore.forfeit(g, player) -- il emporte sa mise : son dépôt quitte le butin d'équipe
		end
		Games.removePlayer(player) -- sort de la game AVANT le retour : ne fausse plus les comptes de fin
		MatchReturn.returnPlayer(player) -- chemin unique du retour au Hub
		if g and AbandonCore.shouldClose(#Games.connectedParticipants(g)) then
			Games.disarm(g) -- game vidée par les abandons : plus personne à résoudre
			Games.destroy(g)
		end
	end)
end

-- Câble les portails « retour Hub » de TOUTES les cartes de match (tout sauf le Hub et le sas de prépa,
-- qui ont déjà leurs propres consommateurs : HubPortals et PrepFlow).
function AbandonService.start()
	task.spawn(function()
		local maps = Workspace:WaitForChild("Maps")
		local count = 0
		for _, map in ipairs(maps:GetChildren()) do
			if map.Name == Config.Hub.MAP or map.Name == Config.Prep.MAP then
				continue
			end
			count += PortalScan.each(map, function(ground: BasePart, dest: string, _model: Instance)
				wirePortal(ground, dest, map.Name)
			end)
		end
		print(
			"[AbandonService] " .. count .. " portail(s) de carte de match câblé(s) (retour Hub)."
		)
	end)
end

return AbandonService
