--!strict
-- PROJET EXPEDITION — Main serveur : point d'entrée UNIQUE (ordre garanti, autorité serveur R-GD-19).
-- Boote en LOBBY sans carte ; la 1ʳᵉ sélection de mode (SelectMode) verrouille le serveur (Session, B-01),
-- charge la carte du mode, démarre les services et gère le spawn : TRAINING = banc de test (respawn
-- actif) ; PLAY = vrai jeu (no-respawn R-GD-16). Une seule liste de services (⛔ zéro duplication) ; les
-- différences de mode sont gérées par PlayLoop (PLAY-only, Task 7) et des gardes Session.isPlay().
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MapLoader = require(ReplicatedStorage.Shared.Models.MapLoader)
local Session = require(script.Parent.Session)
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
local PlayLoop = require(script.Parent.PlayLoop)

-- 1. Remotes disponibles avant tout (les clients les attendent).
Net.init()

-- Aucun personnage tant qu'un mode n'est pas choisi (spawn au camp de la carte chargée).
Players.CharacterAutoLoads = false

-- 2. MatchController prêt (reste en LOBBY jusqu'au choix de mode).
MatchController.start()

-- Démarre TOUS les services (identique aux deux modes ; le comportement mode-spécifique est interne,
-- gardé par Session.isPlay()). Appelé une seule fois, après le chargement de la carte.
local function startServices()
	CarryService.start() -- portage universel (R-GD-82)
	DepositService.start() -- dépôt par zone (R-GD-85) ; lit les tags -> APRÈS le chargement de la carte
	DangerDirector.start() -- Danger (auto en EXPEDITION)
	CollapseSequencer.start() -- palier 5 -> COLLAPSE -> SCORING
	PlayerStateService.start() -- états (R-GD-16)
	DamageService.start() -- dégâts de chute (R-GD-16/57)
	ReviveService.start() -- kits + réanimation (R-GD-17/48/74)
	ExtractionService.start() -- extraction volontaire (R-GD-45)
	ScoreService.start() -- score serveur (R-GD-07/08)
	SprintService.start() -- sprint
	StatsService.start() -- barres Vitesse/Endurance (R-GD-83) + orbes
	ElevatorController.start() -- ascenseur (T-03)
end

-- Charge un personnage pour un joueur s'il n'en a pas (spawn au SpawnLocation de la carte).
local function spawnPlayer(player: Player)
	if not player.Character then
		player:LoadCharacter()
	end
end

-- Verrouillage effectué : charge la carte du mode, démarre les services, gère le régime de spawn, puis
-- pilote LOADING -> PREPARATION. Appelé UNE seule fois (mode verrouillé).
local function beginSession(mode: string)
	MatchController.setPhase(GamePhase.LOADING)

	if mode == GameMode.PLAY then
		MapLoader.load(Workspace, "Jouer", "Play") -- vraie carte (R-AT-03)
	else
		MapLoader.load(Workspace, "Entrainement", "Training") -- banc de test
	end

	startServices() -- APRÈS le chargement (DepositService lit les tags de la carte)

	if mode == GameMode.PLAY then
		PlayLoop.start() -- départ d'expédition (pad/timer) + fin de partie (PLAY-only, B-01)
	end

	-- Régime de spawn : TRAINING = respawn auto (banc de test) ; PLAY = spawn unique, no-respawn (R-GD-16).
	Players.CharacterAutoLoads = (mode == GameMode.TRAINING)
	for _, player in ipairs(Players:GetPlayers()) do
		spawnPlayer(player)
	end
	Players.PlayerAdded:Connect(function(player)
		Net.event("Mode"):FireClient(player, { mode = mode })
		if mode == GameMode.PLAY then
			spawnPlayer(player) -- CharacterAutoLoads=false en PLAY : spawn explicite unique
		end
	end)

	Net.event("Mode"):FireAllClients({ mode = mode })
	MatchController.setPhase(GamePhase.PREPARATION)
	print(
		"[MODE] Session " .. mode .. " démarrée — phase " .. MatchController.getPhase() .. "."
	)
end

-- 3. Attendre le choix de mode (B-01). La 1ʳᵉ sélection valide verrouille et démarre la session.
Net.event("SelectMode").OnServerEvent:Connect(function(player: Player, payload: any)
	local mode = typeof(payload) == "table" and payload.mode
	if type(mode) ~= "string" then
		return
	end
	if Session.tryLock(mode) then
		beginSession(Session.getMode() :: string)
	else
		-- Déjà verrouillé (ou invalide) : informer ce client du mode effectif.
		local effective = Session.getMode()
		if effective then
			Net.event("Mode"):FireClient(player, { mode = effective })
		end
	end
end)

print("[MAIN] En LOBBY — en attente d'un choix de mode (Entraînement / Jouer).")
