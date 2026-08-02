--!strict
-- PROJET EXPEDITION — MatchController : machine de phases d'UNE carte P0 (doc §3.2). Scaffold : les
-- transitions finales (COLLAPSE -> SCORING) sont étendues par les Tasks 16/17. Autorité serveur
-- (R-GD-19) ; diffuse la phase courante aux clients via Net. Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GamePhaseP0 = require(ReplicatedStorage.Shared.Declarations.GamePhaseP0)

type Phase = string
type Listener = (phase: Phase) -> ()

local MatchController = {}

local currentPhase: Phase = GamePhaseP0.LOBBY
local listeners: { Listener } = {}
local started = false

-- Transitions autorisées (§3.1). Scripté, unidirectionnel : aucune boucle, aucun respawn de partie.
local NEXT: { [Phase]: Phase } = {
	[GamePhaseP0.PREPARATION] = GamePhaseP0.EXPEDITION,
	[GamePhaseP0.EXPEDITION] = GamePhaseP0.COLLAPSE,
	[GamePhaseP0.COLLAPSE] = GamePhaseP0.SCORING,
}

function MatchController.getPhase(): Phase
	return currentPhase
end

-- S'abonner aux changements de phase (DangerDirector, ScoreService...). Appelé aussi immédiatement
-- avec la phase courante pour que l'abonné se synchronise sans course.
function MatchController.onPhase(fn: Listener)
	table.insert(listeners, fn)
	fn(currentPhase)
end

function MatchController.setPhase(phase: Phase)
	if phase == currentPhase then
		return
	end
	currentPhase = phase
	Net.event("MatchPhase"):FireAllClients({ phase = phase })
	for _, fn in listeners do
		fn(phase)
	end
end

-- Avance vers la phase suivante de la timeline scriptée (no-op en SCORING, phase terminale).
function MatchController.advance()
	local nxt = NEXT[currentPhase]
	if nxt then
		MatchController.setPhase(nxt)
	end
end

-- Démarre en PREPARATION (camp) : le joueur prépare/s'entraîne, puis lance l'expédition (§3.1).
function MatchController.start()
	if started then
		return
	end
	started = true

	-- Renvoie la phase courante à tout joueur qui rejoint (sinon il rate la diffusion faite au boot).
	Players.PlayerAdded:Connect(function(player)
		Net.event("MatchPhase"):FireClient(player, { phase = currentPhase })
	end)

	MatchController.setPhase(GamePhaseP0.PREPARATION)
end

return MatchController
