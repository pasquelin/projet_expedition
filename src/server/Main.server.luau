--!strict
-- PROJET EXPEDITION — Main serveur : point d'entrée UNIQUE (autorité serveur R-GD-19). Modèle HALL +
-- PORTAILS : on spawne sur la carte `Launch`, et on marche sur un bloc `Portal_<Map>` pour se téléporter
-- vers une carte (Entrainement / Jouer / Score…). Plus de menu 2D, plus de verrouillage de mode. Respawn
-- normal (banc de test global) — les règles spécifiques par carte (no-respawn de l'expédition, score) se
-- rebrancheront ensuite. Toutes les cartes coexistent dans Workspace.Maps (le monde appartient au
-- propriétaire, construit dans Studio). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local MapLoader = require(ReplicatedStorage.Shared.Models.MapLoader)
local Games = require(script.Parent.Games)
local HubPortals = require(script.Parent.HubPortals)
local PrepFlow = require(script.Parent.PrepFlow)
local ExitService = require(script.Parent.ExitService)
local CarryService = require(script.Parent.CarryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local ReviveService = require(script.Parent.ReviveService)
local ScoreService = require(script.Parent.ScoreService)
local SprintService = require(script.Parent.SprintService)
local ElevatorController = require(script.Parent.ElevatorController)
local StatsService = require(script.Parent.StatsService)
local RoleService = require(script.Parent.RoleService)
local MatchResolver = require(script.Parent.MatchResolver)
local MatchReturn = require(script.Parent.MatchReturn)
local Env = require(script.Parent.Env)
local Transport = require(script.Parent.Transport)
local Party = require(script.Parent.Party)
local HubGateway = require(script.Parent.HubGateway)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()
Games.start() -- registre des parties PAR-GAME (remplace MatchController/MatchSession) : PlayerAdded -> LOBBY,
-- PlayerRemoving -> nettoyage. Les services s'abonnent à Games.onPhase dans leur .start() (section 3).

-- Personne ne spawne tant que le point d'apparition (le hall) n'est pas fixé (sinon spawn ALÉATOIRE au
-- démarrage, avant que le code n'ait choisi). Réactivé en section 5.
Players.CharacterAutoLoads = false

-- 2. Coudre TOUTES les cartes présentes dans Workspace.Maps : la couture (tags/attributs/prompts) est
-- posée par nom, donc le gameplay de chaque carte marche quand on y est (butin, dépôt, orbes, ascenseur…).
local maps = Workspace:WaitForChild(Config.Maps.FOLDER)
for _, map in ipairs(maps:GetChildren()) do
	pcall(function()
		MapLoader.activate(map.Name)
	end)
end

-- 3. Démarrer tous les services de gameplay (ils lisent les tags posés ci-dessus).
CarryService.start() -- portage universel (R-GD-82)
DepositService.start() -- dépôt par zone (R-GD-85)
DangerDirector.start() -- Danger (dormant tant qu'aucune expédition ne tourne)
PlayerStateService.start() -- états + budget de vies (CORE §2.2)
DamageService.start() -- dégâts de chute (R-GD-16/57)
ReviveService.start() -- kits + réanimation (R-GD-17/48/74)
ScoreService.start()
SprintService.start()
StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes
ElevatorController.start() -- ascenseur (T-03)
RoleService.start() -- choix de rôle en Préparation (CORE §2.3) — autorité serveur
MatchResolver.start() -- fin de partie 3 issues (CORE §1.4) -> SCORING (après états + score)
MatchReturn.start() -- retour au Hub après l'écran de fin (CORE §1.3)

-- 4. Navigation : sas de préparation (PrepFlow) + portails du Hub. Marcher sur un portail du Hub → effet →
-- entrée dans le sas `Preparation` (P-01) ; là, timer 60 s OU marcher dans le Portal de la prép → téléport
-- vers la map choisie.
PrepFlow.start()
HubPortals.setup()
ExitService.start() -- portails de SORTIE des cartes de match (§1.4 amendé) : sortir = devenir spectateur
HubGateway.start() -- brique 3 : porte d'entrée équipe (LOCAL = comportement brique 2 ; LIVE = serveurs réservés)

-- BRIQUE 3 (LIVE) — sur un serveur MATCH réservé, les joueurs arrivent avec leur destination dans le
-- TeleportData : on les met directement dans le sas de préparation (pas de portails ici) et on reflète la
-- phase dans le carnet d'équipe. ⛔ Gardé par Env.isMatchServer() -> JAMAIS actif en LOCAL/Studio (donc le
-- jeu actuel n'est pas touché). Chemin non testable en Studio ; validé à la publication.
if Env.isMatchServer() then
	local matchPartyId: string? = nil
	local function onMatchArrival(player: Player)
		local arr = Transport.readArrival(player)
		matchPartyId = matchPartyId or arr.partyId
		if arr.dest then
			PrepFlow.enter(player, arr.dest)
		end
	end
	Players.PlayerAdded:Connect(onMatchArrival)
	for _, player in ipairs(Players:GetPlayers()) do
		onMatchArrival(player)
	end
	Games.onPhase(function(_g: Games.Game, phase: string)
		if not matchPartyId then
			return
		end
		if phase == GamePhase.EXPEDITION then
			Party.setPhase(matchPartyId, GamePhase.EXPEDITION)
		elseif phase == GamePhase.SCORING then
			Party.clearCurrentGame(matchPartyId)
		end
	end)
end

-- 5. Spawn TOUJOURS au HUB (carte `Hub` du monde acheté). Les zones ont aussi des points d'apparition :
-- on DÉSACTIVE tous les SpawnLocation sauf celui du Hub, au runtime (ne touche PAS les fichiers de carte).
-- Puis respawn actif (banc de test) mais toujours au Hub.
local hub = maps:FindFirstChild(Config.Hub.MAP)
local hubSpawn = hub and hub:FindFirstChildWhichIsA("SpawnLocation", true) :: SpawnLocation?

if hubSpawn then
	for _, inst in ipairs(maps:GetDescendants()) do
		if inst:IsA("SpawnLocation") then
			inst.Enabled = (inst == hubSpawn)
		end
	end
end

Players.CharacterAutoLoads = true
local function sendToHub(player: Player)
	if hubSpawn then
		player.RespawnLocation = hubSpawn
	end
	if not player.Character then
		player:LoadCharacter()
	end
end
for _, player in ipairs(Players:GetPlayers()) do
	sendToHub(player)
end
Players.PlayerAdded:Connect(sendToHub)

if hubSpawn then
	print("[HUB] Prêt — spawn sur Hub.")
else
	warn(
		"[HUB] Carte 'Hub' ou son SpawnLocation introuvable dans Workspace.Maps (spawn par défaut en attendant)."
	)
end
