--!strict
-- PROJET EXPEDITION — ScoreService : autorité du score (R-GD-08), calculé en phase SCORING d'UNE game. Règle
-- CORE §1.4 (amende R-GD-46) : le butin du dépôt NE COMPTE QUE si l'équipe s'EXTRAIT ; anéantissement ou
-- chrono = 0. L'issue est tranchée par MatchResolver (g.issue). Diffuse le récap aux MEMBRES de la game
-- (écran de fin), jamais à tout le serveur. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchIssue = require(ReplicatedStorage.Shared.Declarations.MatchIssue)
local Games = require(script.Parent.Games)

local ScoreService = {}

local function computeAndBroadcast(g: Games.Game)
	if g.scoreComputed then
		return
	end
	g.scoreComputed = true

	local issue = g.issue or ""
	local securedValue = g.secured
	local deaths = g.deaths
	-- Seule l'extraction fait compter le butin (CORE §1.4) ; sinon total 0 quel que soit le dépôt.
	local total = if MatchIssue.countsScore(issue) then securedValue else 0

	Games.fireToGame(g, "Score", {
		issue = issue,
		securedValue = securedValue,
		resultBonus = 0,
		deathPenalty = deaths, -- info (nombre de morts) ; pas de malus sur le total en v2
		total = total,
	})
end

function ScoreService.start()
	Games.onPhase(function(g: Games.Game, phase: string)
		if phase == GamePhase.SCORING then
			computeAndBroadcast(g)
		end
	end)
end

return ScoreService
