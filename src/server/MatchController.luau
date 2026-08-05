--!strict
-- PROJET EXPEDITION — MatchController : machine de phases d'UNE carte (doc §3.2). Scaffold : les
-- fin de partie tranchée par MatchResolver (3 issues, CORE §1.4) -> setPhase(SCORING). Autorité serveur
-- (R-GD-19) ; diffuse la phase courante aux clients via Net. Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)

type Phase = string
type Listener = (phase: Phase) -> ()

local MatchController = {}

local currentPhase: Phase = GamePhase.LOBBY
local listeners: { Listener } = {}
local started = false

-- Transitions autorisées (CORE §1.3). Scripté, unidirectionnel : PREPARATION -> EXPEDITION -> SCORING.
-- (Plus de COLLAPSE : la fin passe par les 3 issues, MatchResolver -> setPhase(SCORING).)
local NEXT: { [Phase]: Phase } = {
	[GamePhase.PREPARATION] = GamePhase.EXPEDITION,
	[GamePhase.EXPEDITION] = GamePhase.SCORING,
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

-- Prépare la diffusion de phase ; reste en LOBBY. beginSession (Main) pilote LOADING -> PREPARATION
-- après le choix de mode (B-01). Aucun respawn de partie (R-GD-19).
function MatchController.start()
	if started then
		return
	end
	started = true

	-- Renvoie la phase courante à tout joueur qui rejoint (sinon il rate la diffusion faite au boot).
	Players.PlayerAdded:Connect(function(player)
		Net.event("MatchPhase"):FireClient(player, { phase = currentPhase })
	end)
end

return MatchController
