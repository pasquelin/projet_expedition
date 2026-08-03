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
local MatchController = require(script.Parent.MatchController)
local PortalService = require(script.Parent.PortalService)
local WallBuilder = require(script.Parent.WallBuilder)
local CarryService = require(script.Parent.CarryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local CollapseSequencer = require(script.Parent.CollapseSequencer)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local ReviveService = require(script.Parent.ReviveService)
local ExtractionService = require(script.Parent.ExtractionService)
local ScoreService = require(script.Parent.ScoreService)
local SprintService = require(script.Parent.SprintService)
local ElevatorController = require(script.Parent.ElevatorController)
local StatsService = require(script.Parent.StatsService)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()
MatchController.start() -- machine de phases prête (les services s'y abonnent) ; reste dormante pour l'instant.

-- Personne ne spawne tant que le point d'apparition (le hall) n'est pas fixé (sinon spawn ALÉATOIRE au
-- démarrage, avant que le code n'ait choisi). Réactivé en section 5.
Players.CharacterAutoLoads = false

-- 2. Coudre TOUTES les cartes présentes dans Workspace.Maps : la couture (tags/attributs/prompts) est
-- posée par nom, donc le gameplay de chaque carte marche quand on y est (butin, dépôt, orbes, ascenseur…).
local maps = Workspace:WaitForChild("Maps")
for _, map in ipairs(maps:GetChildren()) do
	pcall(function()
		MapLoader.activate(map.Name)
	end)
end

-- 2b. Murs UNIFORMES autour de chaque carte (lit la boîte englobante réelle ; retire les anciens murs).
WallBuilder.buildAll()

-- 3. Démarrer tous les services de gameplay (ils lisent les tags posés ci-dessus).
CarryService.start() -- portage universel (R-GD-82)
DepositService.start() -- dépôt par zone (R-GD-85)
DangerDirector.start() -- Danger (dormant tant qu'aucune expédition ne tourne)
CollapseSequencer.start()
PlayerStateService.start() -- états (R-GD-16) — respawn actif ici
DamageService.start() -- dégâts de chute (R-GD-16/57)
ReviveService.start() -- kits + réanimation (R-GD-17/48/74)
ExtractionService.start() -- extraction (mode test tant que Session non verrouillée)
ScoreService.start()
SprintService.start()
StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes
ElevatorController.start() -- ascenseur (T-03)

-- 4. Navigation par blocs physiques (hall + portails) — remplace le menu.
PortalService.start()

-- 5. Spawn TOUJOURS au HALL `Launch`. Les cartes Entrainement/Jouer ont aussi un SpawnLocation activé
-- (Roblox répartirait le spawn au hasard) : on DÉSACTIVE tous les SpawnLocation sauf celui du hall, au
-- runtime (ne touche PAS les fichiers de carte). Puis respawn actif (banc de test) mais toujours au hall.
local launch = maps:FindFirstChild("Launch")
local launchSpawn = launch
	and launch:FindFirstChildWhichIsA("SpawnLocation", true) :: SpawnLocation?

if launchSpawn then
	for _, inst in ipairs(maps:GetDescendants()) do
		if inst:IsA("SpawnLocation") then
			inst.Enabled = (inst == launchSpawn)
		end
	end
end

Players.CharacterAutoLoads = true
local function sendToLaunch(player: Player)
	if launchSpawn then
		player.RespawnLocation = launchSpawn
	end
	if not player.Character then
		player:LoadCharacter()
	end
end
for _, player in ipairs(Players:GetPlayers()) do
	sendToLaunch(player)
end
Players.PlayerAdded:Connect(sendToLaunch)

if launch then
	print("[HALL] Prêt — spawn sur Launch, portails actifs.")
else
	warn(
		"[HALL] Aucune carte 'Launch' dans Workspace.Maps — importe Launch.rbxmx (spawn par défaut en attendant)."
	)
end
