--!strict
-- PROJET EXPEDITION — Bootstrap serveur P0 : point d'entrée UNIQUE (ordre garanti). Autorité serveur
-- (R-GD-19). Séquence : Net.init (remotes) -> carte greybox -> démarrage des systèmes (MatchController,
-- puis services au fil des tâches). Un seul Script pour éviter les courses d'ordre entre systèmes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local P0Map = require(ReplicatedStorage.Shared.Models.P0Map)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local InventoryService = require(script.Parent.InventoryService)
local DepositService = require(script.Parent.DepositService)
local DangerDirector = require(script.Parent.DangerDirector)
local CollapseSequencer = require(script.Parent.CollapseSequencer)
local PlayerStateService = require(script.Parent.PlayerStateService)
local ExtractionService = require(script.Parent.ExtractionService)
local ScoreService = require(script.Parent.ScoreService)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- 2. Carte (les services lient ensuite les instances nommées de la couture, jamais la géométrie).
P0Map.build(Workspace)

-- 3. Systèmes. La partie P0 démarre en EXPEDITION (scripté, 1 carte).
MatchController.start()
CarryService.start() -- mécanique signature T-10 (statue HEAVY)
InventoryService.start() -- ramassage léger + charge
DepositService.start() -- dépôt au camp -> sécurisé
DangerDirector.start() -- Danger scripté 0->5 (après Inventory : hook relique)
CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
PlayerStateService.start() -- états ; s'abonne à SCORING AVANT ScoreService (deaths figé)
ExtractionService.start() -- extraction volontaire au camp
ScoreService.start() -- score serveur en SCORING -> écran de fin

print(
	"[P0] Bootstrap : remotes + carte + MatchController (phase "
		.. MatchController.getPhase()
		.. ")."
)
print("[P0] Marche vers la Statue (zone or, nord-est) puis reviens au pad de dépôt jaune.")
