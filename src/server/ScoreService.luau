--!strict
-- PROJET EXPEDITION — ScoreService : autorité du score (R-GD-08), calculé en phase SCORING via ScoreCore
-- (pur, déterministe). SEUL le sécurisé compte (R-GD-07) ; la défaite conserve le déposé (R-GD-46).
-- Diffuse le récapitulatif à toute l'équipe (écran de fin). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local ScoreCore = require(ReplicatedStorage.Shared.P0Core.ScoreCore)
local GamePhaseP0 = require(ReplicatedStorage.Shared.Declarations.GamePhaseP0)
local MatchController = require(script.Parent.MatchController)
local SecuredStore = require(script.Parent.SecuredStore)
local PlayerStateService = require(script.Parent.PlayerStateService)

local ScoreService = {}

local computed = false

local function computeAndBroadcast()
	if computed then
		return
	end
	computed = true

	local securedValue = SecuredStore.get()
	local deaths = PlayerStateService.deaths()
	local result: string
	if securedValue <= 0 then
		result = "DEFEAT"
	elseif deaths == 0 then
		result = "PERFECT"
	else
		result = "NORMAL"
	end

	local breakdown = ScoreCore.compute({
		securedValue = securedValue,
		relicBonus = 0, -- la valeur de la relique est déjà dans le sécurisé au dépôt
		deaths = deaths,
		result = result :: any,
	})
	Net.event("Score"):FireAllClients(breakdown)
end

function ScoreService.start()
	-- S'abonne APRÈS PlayerStateService : `deaths` est déjà figé quand on calcule (ordre du Bootstrap).
	MatchController.onPhase(function(phase: string)
		if phase == GamePhaseP0.SCORING then
			computeAndBroadcast()
		end
	end)
end

return ScoreService
