--!strict
-- PROJET EXPEDITION — DangerDirector : déroule le Danger scripté 0->5 (doc §6, R-GD-22/24). Autorité
-- serveur : le palier (entier unique) est calculé serveur via DangerCore (monotone) et DIFFUSÉ. Timeline
-- temporelle + impulsion à la prise d'une relique (R-GD-22) ; le dépôt n'ajoute rien (R-GD-21). Les
-- EFFETS par palier (obscurcissement/brouillard qui se referme) rendent le passage 2->4 observable
-- (R-GD-75, Q3). Au palier max, le Danger RESTE au max (plus d'effondrement). N'avance qu'en EXPEDITION.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)

local DangerDirector = {}

local state = { level = 0, elapsed = 0 }
local lastBroadcast = -1

-- Palette/plage de brouillard = données (Config.Danger, source unique) ; on ne convertit qu'ici en Color3.
local D = Config.Danger
local function c3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end
local BASE_AMBIENT = c3(D.ambientBase)
local DANGER_AMBIENT = c3(D.ambientDanger)
local BASE_FOG = c3(D.fogBase)
local DANGER_FOG = c3(D.fogDanger)

-- Effet observable par palier (Q3 : le comportement change réellement de 2 à 4). t = level/MAX.
local function applyEffects(level: number)
	local t = level / DangerCore.MAX_LEVEL
	Lighting.Ambient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.OutdoorAmbient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.FogColor = BASE_FOG:Lerp(DANGER_FOG, t)
	Lighting.FogEnd = D.fogEndClear - (D.fogEndClear - D.fogEndMax) * t -- le brouillard se referme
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

-- Diffuse le palier courant. Au palier max, le Danger RESTE au max (agressivité maximale des pièges,
-- CORE §4) : plus d'effondrement/COLLAPSE — la fin passe par les 3 issues (MatchResolver).
local function publish()
	broadcast(state.level)
end

-- Monte le Danger d'une impulsion (relique).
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
		DangerDirector.impulse(Config.Danger.relicImpulse)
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
		state = DangerCore.advance(state, dt, Config.Danger)
		publish()
	end)
end

return DangerDirector
