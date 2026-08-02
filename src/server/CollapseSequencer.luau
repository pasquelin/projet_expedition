--!strict
-- PROJET EXPEDITION — CollapseSequencer : palier 5 = COLLAPSE (doc §3.2, R-GD-23). Sur entrée en phase
-- COLLAPSE : alerte l'équipe, obscurcit fort, puis after collapseSeconds -> phase SCORING (fin de
-- partie). NB : la fermeture de passages « en arrière, jamais devant » (R-GD-23) exige une géométrie de
-- salles ; la carte greybox plate ne l'a pas encore -> ici collapse temporel + visuel (déféré, noté).
-- Autorité serveur. Runtime : require par instance.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DangerConfigP0 = require(ReplicatedStorage.Shared.Declarations.DangerConfigP0)
local GamePhaseP0 = require(ReplicatedStorage.Shared.Declarations.GamePhaseP0)
local MatchController = require(script.Parent.MatchController)

local CollapseSequencer = {}

local triggered = false

function CollapseSequencer.start()
	MatchController.onPhase(function(phase: string)
		if phase ~= GamePhaseP0.COLLAPSE or triggered then
			return
		end
		triggered = true

		Net.event("Notice")
			:FireAllClients({ text = "EFFONDREMENT ! Extrayez-vous — repli immédiat." })
		Lighting.Ambient = Color3.fromRGB(20, 8, 8)
		Lighting.FogColor = Color3.fromRGB(90, 20, 15)
		Lighting.FogEnd = 140

		task.delay(DangerConfigP0.collapseSeconds, function()
			MatchController.setPhase(GamePhaseP0.SCORING)
		end)
	end)
end

return CollapseSequencer
