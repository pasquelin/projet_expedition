--!strict
-- PROJET EXPEDITION — MatchResolver : décide la FIN de partie (§1.4 amendé) pendant l'EXPÉDITION. La sortie
-- est INDIVIDUELLE (ExitService : marcher dans le portail) et la partie s'arrête quand la carte est VIDE —
-- le dernier sorti la termine. À chaque changement d'état joueur ET à cadence fixe (le chrono, lui, avance
-- tout seul), compte qui est encore DANS la carte et qui en est SORTI vivant, puis MatchEndCore (pur)
-- tranche. Dès qu'une issue tombe : g.issue + phase -> SCORING (ScoreService calcule). Boucle sur CHAQUE
-- game active. Autorité serveur.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local Games = require(script.Parent.Games)
local PlayerStateService = require(script.Parent.PlayerStateService)

local MatchResolver = {}

-- Tranche l'issue d'UNE game (idempotent hors EXPÉDITION / après résolution).
local function resolveGame(g: Games.Game)
	if not g.active or g.phase ~= GamePhase.EXPEDITION then
		return
	end
	local participants = Games.connectedParticipants(g)
	local inMap, exitedAlive = 0, 0
	for _, player in ipairs(participants) do
		if g.exited[player] then
			exitedAlive += 1
		else
			-- « encore dans la carte » = joueur ACTIF : MatchEndCore.isResolved est la source unique de
			-- cette partition (⛔ ne jamais retester ALIVE/DOWNED à la main).
			if not MatchEndCore.isResolved(PlayerStateService.getStatus(player)) then
				inMap += 1 -- la partie continue (et le chrono peut le condamner)
			end
		end
	end

	local issue = MatchEndCore.resolve({
		players = #participants,
		inMap = inMap,
		exitedAlive = exitedAlive,
		chronoLeft = g.chronoLeft,
	})
	if issue then
		g.issue = issue
		Games.setPhase(g, GamePhase.SCORING)
	end
end

-- Compte l'instant + tranche pour CHAQUE game active (concurrentes indépendantes).
local function resolveNow()
	for _, g in ipairs(Games.all()) do
		resolveGame(g)
	end
end

function MatchResolver.start()
	-- Immédiat sur tout changement d'état (mort / relève / sortie) : fin sans délai.
	PlayerStateService.onChanged(resolveNow)

	-- Cadence fixe : le CHRONO tombe tout seul (aucun event ne le signale). Throttlée (perf).
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= Config.Expedition.RESOLVE_TICK then
			since = 0
			resolveNow()
		end
	end)
end

return MatchResolver
