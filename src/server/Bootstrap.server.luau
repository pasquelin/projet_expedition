--!strict
-- PROJET EXPEDITION — Bootstrap serveur : point d'entrée UNIQUE (ordre garanti). Autorité serveur
-- (R-GD-19). Séquence : Net.init (remotes) -> carte PREPARATION -> démarrage des systèmes. Un seul
-- Script pour éviter les courses d'ordre. Le jeu démarre en phase PREPARATION (camp/entraînement, §3.1) :
-- Danger n'auto-avance qu'en EXPEDITION ; ici il ne monte que via le bouton de test ou la relique.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local PreparationMap = require(ReplicatedStorage.Shared.Models.PreparationMap)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local InventoryService = require(script.Parent.InventoryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local CollapseSequencer = require(script.Parent.CollapseSequencer)
local PlayerStateService = require(script.Parent.PlayerStateService)
local ExtractionService = require(script.Parent.ExtractionService)
local ScoreService = require(script.Parent.ScoreService)
local SprintService = require(script.Parent.SprintService)
local ElevatorController = require(script.Parent.ElevatorController)
local StatsService = require(script.Parent.StatsService)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- 2. Carte PREPARATION (les services lient les instances nommées de la couture, jamais la géométrie).
PreparationMap.build(Workspace)

-- 3. Systèmes. Démarrage en phase PREPARATION (camp / entraînement).
MatchController.start()
CarryService.start() -- mécanique signature T-10 (statue HEAVY)
InventoryService.start() -- ramassage léger + charge
DepositService.start() -- dépôt au camp -> sécurisé
DangerDirector.start() -- Danger (auto en EXPEDITION ; bouton/relique en PREPARATION)
CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
PlayerStateService.start() -- états ; s'abonne à SCORING AVANT ScoreService (deaths figé)
ExtractionService.start() -- extraction volontaire au camp
ScoreService.start() -- score serveur en SCORING -> écran de fin
SprintService.start() -- sprint (Maj / L3)
StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes au contact
ElevatorController.start() -- ascenseur (spike T-03)

print(
	"[EXPEDITION] Bootstrap OK — carte PREPARATION, phase " .. MatchController.getPhase() .. "."
)
