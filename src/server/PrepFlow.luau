--!strict
-- PROJET EXPEDITION — PrepFlow : SALLE D'ÉQUIPE de la Préparation (CORE §1.3). Passer un portail du Hub
-- appelle `enter(player, dest)` : le joueur rejoint la salle `Preparation`, on retient sa destination (monde
-- choisi) et on démarre un chrono. Dans la salle, marcher dans le portail vers la game (couture `Portal`
-- Destination=CHOSEN) = « je suis PRÊT » ; un autre portail (ex. `Hub`) = retour direct.
--
-- ⚠️ REGROUPEMENT PAR MAP (refonte par-game) : les présents sont regroupés PAR DESTINATION. Chaque groupe
-- (une map) se lance dans SA PROPRE game (id unique, Games.create) -> deux équipes qui préparent des maps
-- différentes en même temps ne se marchent plus dessus (chrono/score/roster indépendants). La phase est
-- PAR-JOUEUR : PREPARATION à l'entrée, LOBBY à la sortie.
--
-- LANCEMENT (PrepCore, source unique) : dès que TOUT le groupe est prêt, OU quand le chrono tombe à zéro.
-- Autorité serveur (R-GD-19). Runtime : require par instance.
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
local RoleService = require(script.Parent.RoleService)
local ExpeditionStart = require(script.Parent.ExpeditionStart)
local Games = require(script.Parent.Games)

local PrepFlow = {}

local present: { [Player]: string } = {} -- joueurs dans la salle -> monde choisi (dest)
local ready: { [Player]: boolean } = {} -- présents entrés dans le portail vers la game (prêts)
local chronoRunning = false
local secondsLeft = 0
local changeListeners: { (player: Player) -> () } = {} -- notifie « le lieu d'un joueur a changé » (roster équipe)

-- Destination de prépa d'un joueur (nil s'il n'est pas dans la salle) — pour afficher son LIEU au roster.
function PrepFlow.destOf(player: Player): string?
	return present[player]
end

-- S'abonner aux changements de présence en prépa (HubGateway rafraîchit alors le roster d'équipe).
function PrepFlow.onChange(fn: (player: Player) -> ())
	table.insert(changeListeners, fn)
end

local function fireChange(player: Player)
	for _, fn in ipairs(changeListeners) do
		fn(player)
	end
end

-- Comptes d'un GROUPE (même destination) : le lancement se décide PAR MAP (games concurrentes).
local function groupCounts(dest: string): (number, number)
	local nP, nR = 0, 0
	for player, d in present do
		if d == dest then
			nP += 1
			if ready[player] then
				nR += 1
			end
		end
	end
	return nP, nR
end

-- Diffuse l'état de la salle à CHAQUE présent (comptes de SON groupe ; meReady propre au joueur -> FireClient).
local function broadcast()
	for player, dest in present do
		local nP, nR = groupCounts(dest)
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

-- Lance le GROUPE `dest` (tous ses présents) : crée une game (id unique), y ajoute les joueurs, phase
-- EXPEDITION (ciblée), puis ExpeditionStart.begin. Déterministe : on part avec la photo, pas l'état vivant.
local function launchGroup(dest: string)
	local team: { { player: Player, dest: string } } = {}
	for player, d in present do
		if d == dest then
			table.insert(team, { player = player, dest = dest })
		end
	end
	if #team == 0 then
		return
	end
	for _, member in ipairs(team) do
		present[member.player] = nil
		ready[member.player] = nil
	end
	local g = Games.create(dest)
	for _, member in ipairs(team) do
		Games.addPlayer(g, member.player)
	end
	Games.setPhase(g, GamePhase.EXPEDITION)
	ExpeditionStart.begin(g, team)
end

-- Évalue le lancement PAR GROUPE (dest) ; lance chaque groupe prêt (tous prêts, ou chrono écoulé).
local function evaluate()
	local dests: { [string]: boolean } = {}
	for _, dest in present do
		dests[dest] = true
	end
	for dest in dests do
		local nP, nR = groupCounts(dest)
		if PrepCore.shouldLaunch(nP, nR, secondsLeft) then
			launchGroup(dest)
		end
	end
end

local function anyPresent(): boolean
	for _ in present do
		return true
	end
	return false
end

-- Une seule boucle de chrono partagée (démarrée au 1ᵉʳ entrant, arrêtée quand la salle est vide). Le
-- LANCEMENT, lui, est par groupe (map).
local function startChrono()
	if chronoRunning then
		return
	end
	chronoRunning = true
	secondsLeft = Config.Prep.COUNTDOWN
	task.spawn(function()
		while chronoRunning do
			broadcast()
			evaluate()
			if not anyPresent() then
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
	evaluate() -- dernier prêt du groupe -> lancement immédiat (sans attendre le tick)
end

-- Quitter la salle vers une autre destination (ex. retour Hub) : on sort de l'équipe et on téléporte.
local function departTo(player: Player, dest: string)
	present[player] = nil
	ready[player] = nil
	RoleService.clear(player) -- quitter la prépa = oublier son rôle (ré-init)
	clearFor(player)
	Games.sendPhaseTo(player, GamePhase.LOBBY) -- de retour au Hub (hors game)
	broadcast()
	fireChange(player) -- son LIEU passe Préparation -> Hub (roster d'équipe)
	PortalService.teleport(player, dest)
end

-- Un joueur passe un portail du Hub : rejoint la salle d'équipe pour `dest`, démarre/rejoint le chrono.
function PrepFlow.enter(player: Player, dest: string)
	present[player] = dest
	ready[player] = nil
	Games.sendPhaseTo(player, GamePhase.PREPARATION) -- phase PAR-JOUEUR : entre en préparation
	PortalService.teleport(player, Config.Prep.MAP)
	startChrono()
	broadcast()
	fireChange(player) -- son LIEU passe Hub -> Préparation (roster d'équipe)
end

function PrepFlow.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		if present[player] or ready[player] then
			present[player] = nil
			ready[player] = nil
			broadcast() -- les comptes des autres bougent
			fireChange(player)
		end
	end)

	-- Câbler les portails de la salle Preparation SANS BLOQUER le boot (la map peut arriver après). Le départ
	-- par chrono fonctionne de toute façon. HOMOGÈNE AVEC LE HUB (PortalScan, couture unique).
	task.spawn(function()
		local maps = Workspace:FindFirstChild(Config.Maps.FOLDER)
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
