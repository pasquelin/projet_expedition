--!strict
-- PROJET EXPEDITION — Main serveur : point d'entrée UNIQUE (ordre garanti). Autorité serveur
-- (R-GD-19). Séquence : Net.init (remotes) -> carte ENTRAÎNEMENT -> démarrage des systèmes. Un seul
-- Script pour éviter les courses d'ordre. Charge pour l'instant la carte ENTRAÎNEMENT (bac à sable, menu
-- « Entraînement ») — distincte de la phase PREPARATION du jeu réel. Danger n'auto-avance qu'en
-- EXPEDITION ; ici il ne monte que via la relique (test des mécaniques).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local MapLoader = require(ReplicatedStorage.Shared.Models.MapLoader)
local MatchController = require(script.Parent.MatchController)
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

-- NB : la carte ENTRAÎNEMENT est un BANC DE TEST, pas une vraie partie. Le respawn Roblox reste ACTIF
-- (on retombe au camp après la mort) pour pouvoir re-tester. Le « aucun respawn -> spectateur » (R-GD-16,
-- §3.2) appartient au mode « Jouer » (différé) ; PlayerStateService remet le statut à ALIVE au respawn.

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- 2. Carte ENTRAÎNEMENT : clonée depuis l'asset éditable assets/maps/Entrainement.rbxmx (R-RBX-15), la
-- couture (tags/attributs/prompts) est (ré)appliquée par nom au chargement. Les services lient les
-- instances nommées/taggées, jamais la géométrie.
MapLoader.load(Workspace, "Entrainement", "Training")

-- 3. Systèmes.
MatchController.start()
CarryService.start() -- portage universel (R-GD-82) : tout objet en main
DepositService.start() -- dépôt au camp par zone (R-GD-85)
DangerDirector.start() -- Danger (auto en EXPEDITION ; bouton/relique en PREPARATION)
CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
PlayerStateService.start() -- états ; s'abonne à SCORING AVANT ScoreService (deaths figé)
DamageService.start() -- dégâts de chute -> Vie -> BLESSÉ (R-GD-16/57)
ReviveService.start() -- kits + réanimation (auto/allié) du BLESSÉ (R-GD-17/48/74)
ExtractionService.start() -- extraction volontaire au camp
ScoreService.start() -- score serveur en SCORING -> écran de fin
SprintService.start() -- sprint (Maj / L3)
StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes au contact
ElevatorController.start() -- ascenseur (spike T-03)

print("[TRAINING] Main OK — carte ENTRAÎNEMENT, phase " .. MatchController.getPhase() .. ".")
