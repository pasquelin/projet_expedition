--!strict
-- PROJET EXPEDITION — Games : REGISTRE des PARTIES concurrentes (une par id UNIQUE). Remplace les anciens
-- singletons MatchController + MatchSession (état GLOBAL au serveur). Motivation : en LOCAL (Studio) plusieurs
-- games tournent dans LE MÊME serveur ; avec un état global, la game d'un joueur écrasait celle d'un autre
-- (ex. le chrono se réinitialisait). Ici CHAQUE game porte tout son état (phase, chrono, camp, vies, issue,
-- Danger, butin, kits, morts, score) et toutes les diffusions sont CIBLÉES sur SES membres (fireToGame), plus
-- aucun FireAllClients d'état de partie. La géométrie/Lighting reste partagée (monde unique) : l'isolation
-- physique totale = brique 3 LIVE (serveurs réservés). Autorité serveur. Runtime : require par instance.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)

local Games = {}

export type Danger = { level: number, elapsed: number }
export type Game = {
	id: string,
	dest: string, -- carte de la game
	phase: string, -- PREPARATION / EXPEDITION / SCORING (LOBBY = pas dans une game)
	active: boolean, -- une expédition tourne (armée)
	campCFrame: CFrame?, -- point de respawn au camp
	exitPortal: BasePart?, -- zone d'extraction
	participants: { [Player]: boolean }, -- roster (photo d'équipe au lancement)
	lives: { [Player]: number }, -- budget de vies par joueur
	chronoLeft: number, -- chrono restant (secondes)
	chronoToken: number, -- jeton d'invalidation du décompte
	issue: string?, -- issue de fin (EXTRACTION / WIPE / TIMEOUT)
	danger: Danger, -- palier de Danger de CETTE game
	dangerLastBroadcast: number, -- dirty-check du palier diffusé
	secured: number, -- butin sécurisé d'équipe
	securedBy: { [Player]: number }, -- ce que CHACUN a déposé (l'abandon reprend sa part, CORE §11)
	kits: number, -- kits de réanimation d'équipe
	deaths: number, -- morts cumulées (pour le score)
	scoreComputed: boolean, -- garde : score déjà calculé
}

local games: { [string]: Game } = {}
local playerGame: { [Player]: string } = {}
local phaseListeners: { (game: Game, phase: string) -> () } = {}

-- Crée une game (id unique) sur `dest`. Phase initiale PREPARATION (le lancement passe aussitôt EXPEDITION).
function Games.create(dest: string): Game
	local g: Game = {
		id = HttpService:GenerateGUID(false),
		dest = dest,
		phase = GamePhase.PREPARATION,
		active = false,
		campCFrame = nil,
		exitPortal = nil,
		participants = {},
		lives = {},
		chronoLeft = 0,
		chronoToken = 0,
		issue = nil,
		danger = { level = 0, elapsed = 0 },
		dangerLastBroadcast = -1,
		secured = 0,
		securedBy = {},
		kits = 0,
		deaths = 0,
		scoreComputed = false,
	}
	games[g.id] = g
	return g
end

function Games.get(id: string): Game?
	return games[id]
end

-- La game d'un joueur (nil s'il est au Hub / en prépa, hors game).
function Games.ofPlayer(player: Player): Game?
	local id = playerGame[player]
	return if id then games[id] else nil
end

function Games.addPlayer(g: Game, player: Player)
	g.participants[player] = true
	playerGame[player] = g.id
end

function Games.removePlayer(player: Player)
	local g = Games.ofPlayer(player)
	if g then
		g.participants[player] = nil
		g.lives[player] = nil
		g.securedBy[player] = nil -- son ardoise ne sert plus (l'abandon l'a déjà reprise, cf. SecuredStore)
	end
	playerGame[player] = nil
end

-- Membres ENCORE connectés de la game (l'équipe photographiée, moins les partis).
function Games.connectedParticipants(g: Game): { Player }
	local out: { Player } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if g.participants[player] then
			out[#out + 1] = player
		end
	end
	return out
end

function Games.isParticipant(g: Game, player: Player): boolean
	return g.participants[player] == true
end

-- Toutes les games vivantes (pour les boucles : résolveur, Danger).
function Games.all(): { Game }
	local out: { Game } = {}
	for _, g in games do
		out[#out + 1] = g
	end
	return out
end

-- Diffuse un event à TOUS les membres connectés de la game (remplace un FireAllClients ciblé par-game).
function Games.fireToGame(g: Game, eventName: string, payload: any)
	for _, player in ipairs(Games.connectedParticipants(g)) do
		Net.event(eventName):FireClient(player, payload)
	end
end

-- Envoie la phase à UN joueur (helper : la phase est un concept par-joueur — game, prépa ou Hub/LOBBY).
function Games.sendPhaseTo(player: Player, phase: string)
	Net.event("MatchPhase"):FireClient(player, { phase = phase })
end

-- S'abonner aux transitions de phase d'UNE game (ScoreService, MatchReturn…). fn(game, phase).
function Games.onPhase(fn: (game: Game, phase: string) -> ())
	table.insert(phaseListeners, fn)
end

function Games.setPhase(g: Game, phase: string)
	if g.phase == phase then
		return
	end
	g.phase = phase
	Games.fireToGame(g, "MatchPhase", { phase = phase })
	for _, fn in ipairs(phaseListeners) do
		fn(g, phase)
	end
end

type ArmOpts = {
	campCFrame: CFrame?,
	exitPortal: BasePart?,
	lives: number,
	chrono: number,
	kits: number,
}

-- Arme l'expédition de la game (participants déjà ajoutés au lancement). Le CHRONO est fixé DÈS MAINTENANT
-- (sinon le résolveur verrait chronoLeft=0 pendant l'intro -> TIMEOUT immédiat) ; le DÉCOMPTE démarre après
-- l'intro (startChrono). Diffuse le camp et les kits aux membres.
function Games.arm(g: Game, opts: ArmOpts)
	g.active = true
	g.issue = nil
	g.campCFrame = opts.campCFrame
	if g.campCFrame then
		Games.fireToGame(g, "Camp", { cf = g.campCFrame })
	else
		warn(
			"[Camp][serveur] campCFrame NIL à l'armement — la carte n'a ni SpawnLocation ni couture de camp "
				.. "(SpawnPoint) : la boussole n'aura pas de camp."
		)
	end
	g.exitPortal = opts.exitPortal
	g.chronoLeft = opts.chrono
	g.chronoToken += 1
	g.kits = opts.kits
	for player in g.participants do
		g.lives[player] = opts.lives
	end
	Games.fireToGame(g, "Kits", { count = g.kits })
end

-- Démarre le DÉCOMPTE (après l'intro), à partir du chronoLeft déjà fixé par arm. Diffuse chaque seconde
-- aux membres de CETTE game (jamais à tout le serveur).
function Games.startChrono(g: Game)
	g.chronoToken += 1
	local myToken = g.chronoToken
	task.spawn(function()
		while g.active and g.chronoToken == myToken do
			Games.fireToGame(g, "Chrono", { seconds = g.chronoLeft })
			if g.chronoLeft <= 0 then
				return
			end
			task.wait(1)
			g.chronoLeft -= 1
		end
	end)
end

-- Ferme l'expédition (invalide le décompte). L'objet game survit jusqu'à destroy (retour Hub).
function Games.disarm(g: Game)
	g.active = false
	g.chronoToken += 1
end

-- Détruit la game (fin de partie) : retire ses joueurs de l'index et oublie l'enregistrement.
function Games.destroy(g: Game)
	for player, id in playerGame do
		if id == g.id then
			playerGame[player] = nil
		end
	end
	games[g.id] = nil
end

function Games.start()
	-- Un participant qui quitte sort de sa game (sinon il fausse les comptes de fin).
	Players.PlayerRemoving:Connect(function(player: Player)
		Games.removePlayer(player)
	end)
	-- Un arrivant n'est dans aucune game -> Hub (LOBBY) ; sinon il raterait la diffusion de phase.
	Players.PlayerAdded:Connect(function(player: Player)
		Games.sendPhaseTo(player, GamePhase.LOBBY)
	end)
end

return Games
