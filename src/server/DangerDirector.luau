--!strict
-- PROJET EXPEDITION — DangerDirector : déroule le Danger scripté 0->5 (doc §6, R-GD-22/24). Autorité
-- serveur : le palier (entier unique) est calculé serveur via DangerCore (monotone) et DIFFUSÉ. Timeline
-- temporelle + impulsion à la prise d'une relique (R-GD-22) ; le dépôt n'ajoute rien (R-GD-21). Les
-- EFFETS par palier (obscurcissement/brouillard qui se referme) rendent le passage 2->4 observable
-- (R-GD-75, Q3). Palier 5 -> COLLAPSE (via MatchController). N'avance qu'en phase EXPEDITION.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local DangerConfig = require(ReplicatedStorage.Shared.Declarations.DangerConfig)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)

local DangerDirector = {}

local state = { level = 0, elapsed = 0 }
local lastBroadcast = -1

local BASE_AMBIENT = Color3.fromRGB(70, 70, 78)
local DANGER_AMBIENT = Color3.fromRGB(25, 12, 12)
local BASE_FOG = Color3.fromRGB(120, 125, 140)
local DANGER_FOG = Color3.fromRGB(120, 30, 20)

-- Effet observable par palier (Q3 : le comportement change réellement de 2 à 4). t = level/5.
local function applyEffects(level: number)
	local t = level / DangerCore.MAX_LEVEL
	Lighting.Ambient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.OutdoorAmbient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.FogColor = BASE_FOG:Lerp(DANGER_FOG, t)
	Lighting.FogEnd = 1200 - (1200 - 180) * t -- le brouillard se referme avec le Danger
	Lighting.FogStart = 0
end

local function broadcast(level: number)
	if level ~= lastBroadcast then
		lastBroadcast = level
		Net.event("Danger"):FireAllClients({ level = level })
		-- Danger 0 = nominal (hub / hors expédition) : on LAISSE la Lighting de la carte (celle du pack).
		-- La teinte de Danger ne s'applique qu'à partir du palier 1.
		if level > 0 then
			applyEffects(level)
		end
	end
end

-- Diffuse le palier courant et bascule en COLLAPSE dès le palier max (source unique de cette paire).
local function publish()
	broadcast(state.level)
	if state.level >= DangerCore.MAX_LEVEL then
		MatchController.setPhase(GamePhase.COLLAPSE)
	end
end

-- Monte le Danger d'une impulsion (relique). Peut déclencher le COLLAPSE.
function DangerDirector.impulse(amount: number)
	state = DangerCore.impulse(state, amount)
	publish()
end

function DangerDirector.getLevel(): number
	return state.level
end

function DangerDirector.start()
	broadcast(0)

	-- Prendre une relique (portage universel R-GD-82) réveille le Danger (R-GD-22).
	CarryService.onRelicGrabbed(function()
		Net.event("Notice"):FireAllClients({ text = "La relique s'éveille — le Danger monte !" })
		DangerDirector.impulse(DangerConfig.relicImpulse)
	end)

	-- Station d'entraînement : le bouton Danger monte le palier d'un cran (tester l'ambiance 2->4, Q3).
	ProximityPromptService.PromptTriggered:Connect(
		function(prompt: ProximityPrompt, _player: Player)
			if prompt.Name == "DangerButtonPrompt" then
				DangerDirector.impulse(1)
			end
		end
	)

	RunService.Heartbeat:Connect(function(dt: number)
		if MatchController.getPhase() ~= GamePhase.EXPEDITION then
			return
		end
		state = DangerCore.advance(state, dt, DangerConfig)
		publish()
	end)
end

return DangerDirector
