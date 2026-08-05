--!strict
-- PROJET EXPEDITION — PrepFlow : SALLE D'ÉQUIPE de la Préparation (CORE §1.3, décisions du 2026-08-05).
-- Passer un portail du Hub appelle `enter(player, dest)` : le joueur rejoint la salle `Preparation`, on
-- retient sa destination (monde choisi) et on démarre un CHRONO PARTAGÉ. Dans la salle, marcher dans le
-- portail vers la game (couture `Portal` Destination=CHOSEN) = « je suis PRÊT » (le joueur passe en
-- spectateur-attente, il ne part PAS seul) ; un autre portail (ex. `Hub`) = retour direct.
--
-- LANCEMENT (PrepCore, source unique) : dès que TOUS les présents sont prêts, OU quand le chrono tombe à
-- zéro. Au lancement : snapshot de l'équipe, phase -> EXPEDITION, remise de chaque joueur à ExpeditionStart.
-- Autorité serveur (R-GD-19). Runtime : require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local PrepCore = require(ReplicatedStorage.Shared.Core.PrepCore)
local PortalService = require(script.Parent.PortalService)
local StepTrigger = require(script.Parent.StepTrigger)
local PortalScan = require(script.Parent.PortalScan)
local MatchController = require(script.Parent.MatchController)
local MatchSession = require(script.Parent.MatchSession)
local RoleService = require(script.Parent.RoleService)
local ExpeditionStart = require(script.Parent.ExpeditionStart)

local PrepFlow = {}

local present: { [Player]: string } = {} -- joueurs dans la salle -> monde choisi (dest)
local ready: { [Player]: boolean } = {} -- présents entrés dans le portail vers la game (prêts)
local chronoRunning = false
local secondsLeft = 0

-- Comptes (runtime : itération généralisée autorisée hors zone pure).
local function presentCount(): number
	local n = 0
	for _ in present do
		n += 1
	end
	return n
end
local function readyCount(): number
	local n = 0
	for player in ready do
		if present[player] then
			n += 1
		end
	end
	return n
end

-- Diffuse l'état de la salle à CHAQUE présent (meReady est propre au joueur -> FireClient, pas FireAllClients).
local function broadcast()
	local nP, nR = presentCount(), readyCount()
	for player in present do
		Net.event("PrepState"):FireClient(player, {
			present = nP,
			ready = nR,
			seconds = secondsLeft,
			meReady = ready[player] == true,
		})
	end
end

-- Dit à un joueur QUI QUITTE la salle de masquer l'UI de prépa.
local function clearFor(player: Player)
	Net.event("PrepState")
		:FireClient(player, { present = 0, ready = 0, seconds = 0, meReady = false })
end

local function launch()
	chronoRunning = false
	-- Snapshot de l'équipe AVANT de vider l'état (déterministe : on part avec la photo, pas l'état vivant).
	local team: { { player: Player, dest: string } } = {}
	for player, dest in present do
		table.insert(team, { player = player, dest = dest })
	end
	present = {}
	ready = {}
	MatchController.setPhase(GamePhase.EXPEDITION)
	ExpeditionStart.begin(team) -- une seule séquence de match (intro + chrono partagés)
end

-- Évalue la règle de lancement (PrepCore) ; lance si vrai. true si on a lancé.
local function evaluate(): boolean
	if PrepCore.shouldLaunch(presentCount(), readyCount(), secondsLeft) then
		launch()
		return true
	end
	return false
end

-- Une seule boucle de chrono partagé (démarrée au 1ᵉʳ entrant, arrêtée au lancement ou salle vide).
local function startChrono()
	if chronoRunning then
		return
	end
	chronoRunning = true
	secondsLeft = Config.Prep.COUNTDOWN
	task.spawn(function()
		while chronoRunning do
			broadcast()
			if evaluate() then
				return -- lancé (tous prêts, ou chrono écoulé)
			end
			if presentCount() == 0 then
				chronoRunning = false -- salle vide : on éteint le chrono (il repartira au prochain entrant)
				return
			end
			task.wait(1)
			secondsLeft -= 1
		end
	end)
end

-- Marcher dans le portail vers la game = PRÊT (spectateur-attente côté client via meReady). Ne part PAS seul.
local function setReady(player: Player)
	if not present[player] or ready[player] then
		return
	end
	ready[player] = true
	broadcast()
	evaluate() -- dernier prêt -> lancement immédiat (sans attendre le tick)
end

-- Quitter la salle vers une autre destination (ex. retour Hub) : on sort de l'équipe et on téléporte.
local function departTo(player: Player, dest: string)
	present[player] = nil
	ready[player] = nil
	RoleService.clear(player) -- quitter la prépa = oublier son rôle (ré-init)
	clearFor(player)
	broadcast()
	PortalService.teleport(player, dest)
end

-- Un joueur passe un portail du Hub : rejoint la salle d'équipe pour `dest`, démarre/rejoint le chrono.
function PrepFlow.enter(player: Player, dest: string)
	present[player] = dest
	ready[player] = nil
	-- Repasser en PREPARATION dès qu'AUCUNE partie n'est active (couvre tout état périmé : SCORING resté,
	-- EXPEDITION fantôme…). On ne perturbe PAS un match réellement en cours (session active).
	if not MatchSession.isActive() and MatchController.getPhase() ~= GamePhase.PREPARATION then
		MatchController.setPhase(GamePhase.PREPARATION)
	end
	PortalService.teleport(player, Config.Prep.MAP)
	startChrono()
	broadcast()
end

function PrepFlow.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		if present[player] or ready[player] then
			present[player] = nil
			ready[player] = nil
			broadcast() -- les comptes des autres bougent
		end
	end)

	-- Câbler les portails de la salle Preparation SANS BLOQUER le boot (la map peut arriver après). Le départ
	-- par chrono fonctionne de toute façon. HOMOGÈNE AVEC LE HUB (PortalScan, couture unique).
	task.spawn(function()
		local maps = Workspace:FindFirstChild("Maps")
		local prep = maps and maps:WaitForChild(Config.Prep.MAP, 20)
		if not prep then
			warn("[PrepFlow] map " .. Config.Prep.MAP .. " absente — lancement par chrono seul.")
			return
		end
		local count = PortalScan.each(
			prep,
			function(ground: BasePart, dest: string, _model: Instance)
				if dest == Config.Prep.CHOSEN then
					StepTrigger.on(ground, 1, setReady) -- portail vers la game = PRÊT
				else
					StepTrigger.on(ground, 1, function(player: Player)
						departTo(player, dest) -- ex. `Hub` = retour direct
					end)
				end
			end
		)
		if count == 0 then
			warn(
				"[PrepFlow] aucun `Portal` dans "
					.. Config.Prep.MAP
					.. " — lancement par chrono seul."
			)
		end
	end)
end

return PrepFlow
