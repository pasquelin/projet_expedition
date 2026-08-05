--!strict
-- PROJET EXPEDITION — ScoreService : autorité du score (R-GD-08), calculé en phase SCORING. Règle CORE §1.4
-- (amende R-GD-46) : le butin du dépôt NE COMPTE QUE si l'équipe s'EXTRAIT ; anéantissement ou chrono = 0.
-- L'issue est tranchée par MatchResolver (MatchSession.getIssue). Diffuse le récap à l'équipe (écran de fin).
-- Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchIssue = require(ReplicatedStorage.Shared.Declarations.MatchIssue)
local MatchController = require(script.Parent.MatchController)
local MatchSession = require(script.Parent.MatchSession)
local SecuredStore = require(script.Parent.SecuredStore)
local PlayerStateService = require(script.Parent.PlayerStateService)

local ScoreService = {}

local computed = false

local function computeAndBroadcast()
	if computed then
		return
	end
	computed = true

	local issue = MatchSession.getIssue() or ""
	local securedValue = SecuredStore.get()
	local deaths = PlayerStateService.deaths()
	-- Seule l'extraction fait compter le butin (CORE §1.4) ; sinon total 0 quel que soit le dépôt.
	local total = if MatchIssue.countsScore(issue) then securedValue else 0

	Net.event("Score"):FireAllClients({
		issue = issue,
		securedValue = securedValue,
		resultBonus = 0,
		deathPenalty = deaths, -- info (nombre de morts) ; pas de malus sur le total en v2
		total = total,
	})
end

function ScoreService.start()
	-- S'abonne APRÈS PlayerStateService : `deaths` est déjà figé quand on calcule (ordre du Main).
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.SCORING then
			computeAndBroadcast()
		else
			computed = false -- réarme pour la partie suivante (retour Hub -> LOBBY)
		end
	end)
end

return ScoreService
