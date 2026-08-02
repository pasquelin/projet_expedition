--!strict
-- PROJET EXPEDITION — Bootstrap serveur : point d'entrée UNIQUE (ordre garanti). Autorité serveur
-- (R-GD-19). Séquence : Net.init (remotes) -> carte ENTRAÎNEMENT -> démarrage des systèmes. Un seul
-- Script pour éviter les courses d'ordre. Charge pour l'instant la carte ENTRAÎNEMENT (bac à sable, menu
-- « Entraînement ») — distincte de la phase PREPARATION du jeu réel. Danger n'auto-avance qu'en
-- EXPEDITION ; ici il ne monte que via la relique (test des mécaniques).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Net = require(ReplicatedStorage.Shared.Net)
local TrainingMap = require(ReplicatedStorage.Shared.Models.TrainingMap)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local CollapseSequencer = require(script.Parent.CollapseSequencer)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local ExtractionService = require(script.Parent.ExtractionService)
local ScoreService = require(script.Parent.ScoreService)
local SprintService = require(script.Parent.SprintService)
local ElevatorController = require(script.Parent.ElevatorController)
local StatsService = require(script.Parent.StatsService)

-- 0. AUCUN respawn en cours de partie (R-GD-16) : on coupe l'auto-spawn et on charge les personnages
--    à la main une fois les services prêts (§3.2 : la mort mène au spectateur, jamais à un respawn).
Players.CharacterAutoLoads = false

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- 2. Carte ENTRAÎNEMENT (les services lient les instances nommées de la couture, jamais la géométrie).
TrainingMap.build(Workspace)

-- 3. Systèmes.
MatchController.start()
CarryService.start() -- portage universel (R-GD-82) : tout objet en main
DepositService.start() -- dépôt au camp par zone (R-GD-85)
DangerDirector.start() -- Danger (auto en EXPEDITION ; bouton/relique en PREPARATION)
CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
PlayerStateService.start() -- états ; s'abonne à SCORING AVANT ScoreService (deaths figé)
DamageService.start() -- dégâts de chute -> Vie -> BLESSÉ (R-GD-16/57)
ExtractionService.start() -- extraction volontaire au camp
ScoreService.start() -- score serveur en SCORING -> écran de fin
SprintService.start() -- sprint (Maj / L3)
StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes au contact
ElevatorController.start() -- ascenseur (spike T-03)

-- 4. Spawn manuel (auto-respawn coupé) : les binders CharacterAdded des services sont déjà connectés,
--    donc chaque personnage chargé ici est correctement pris en charge. Un seul spawn par joueur.
local function spawnOnce(player: Player)
	if not player.Character then
		player:LoadCharacter()
	end
end
for _, player in Players:GetPlayers() do
	spawnOnce(player)
end
Players.PlayerAdded:Connect(spawnOnce)

print(
	"[TRAINING] Bootstrap OK — carte ENTRAÎNEMENT, phase " .. MatchController.getPhase() .. "."
)
