--!strict
-- PROJET EXPEDITION — DangerDirector : déroule le Danger scripté 0->5 (doc §6, R-GD-22/24) PAR GAME.
-- Autorité serveur : le palier (entier) de CHAQUE game est calculé via DangerCore (monotone) et DIFFUSÉ à
-- SES membres (fireToGame). Timeline temporelle + impulsion à la prise d'une relique (R-GD-22) ; le dépôt
-- n'ajoute rien (R-GD-21). Au palier max, le Danger RESTE au max (plus d'effondrement).
--
-- ⚠️ VISUEL (Lighting) : le monde est PARTAGÉ (un seul service Lighting) -> en phase 1 on applique l'ambiance
-- du palier MAX parmi les games actives. Le rendu par-game (option A : client applique SON Lighting) est la
-- phase 2. N'avance qu'en EXPEDITION. Runtime : require par instance.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local CarryService = require(script.Parent.CarryService)
local Games = require(script.Parent.Games)

local DangerDirector = {}

-- Palette/plage de brouillard = données (Config.Danger, source unique) ; on ne convertit qu'ici en Color3.
local D = Config.Danger
local function c3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end
local BASE_AMBIENT = c3(D.ambientBase)
local DANGER_AMBIENT = c3(D.ambientDanger)
local BASE_FOG = c3(D.fogBase)
local DANGER_FOG = c3(D.fogDanger)

local lastAppliedLevel = -1

-- Effet observable par palier (Q3 : le comportement change réellement de 2 à 4). t = level/MAX.
local function applyEffects(level: number)
	local t = level / DangerCore.MAX_LEVEL
	Lighting.Ambient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.OutdoorAmbient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.FogColor = BASE_FOG:Lerp(DANGER_FOG, t)
	Lighting.FogEnd = D.fogEndClear - (D.fogEndClear - D.fogEndMax) * t -- le brouillard se referme
	Lighting.FogStart = 0
end

-- Lighting GLOBAL = palier MAX parmi les games actives (phase 1 ; par-game côté client en phase 2).
local function applyLightingMax()
	local maxLevel = 0
	for _, g in ipairs(Games.all()) do
		if g.phase == GamePhase.EXPEDITION and g.danger.level > maxLevel then
			maxLevel = g.danger.level
		end
	end
	if maxLevel ~= lastAppliedLevel then
		lastAppliedLevel = maxLevel
		applyEffects(maxLevel) -- 0 = ambiance « claire » (fin de toutes les expéditions)
	end
end

-- Diffuse le palier d'une game à ses membres (dirty-check).
local function broadcastGame(g: Games.Game)
	if g.danger.level ~= g.dangerLastBroadcast then
		g.dangerLastBroadcast = g.danger.level
		Games.fireToGame(g, "Danger", { level = g.danger.level })
	end
end

-- Monte le Danger de la game du joueur d'une impulsion (relique / bouton d'entraînement).
function DangerDirector.impulse(player: Player, amount: number)
	local g = Games.ofPlayer(player)
	if not g then
		return
	end
	g.danger = DangerCore.impulse(g.danger, amount)
	broadcastGame(g)
	applyLightingMax()
end

function DangerDirector.start()
	-- Prendre une relique (portage universel R-GD-82) réveille le Danger de SA game (R-GD-22).
	CarryService.onRelicGrabbed(function(player: Player)
		local g = Games.ofPlayer(player)
		if g then
			Games.fireToGame(g, "Notice", { text = "La relique s'éveille — le Danger monte !" })
		end
		DangerDirector.impulse(player, Config.Danger.relicImpulse)
	end)

	-- Station d'entraînement : le bouton Danger monte le palier de la game d'un cran (tester l'ambiance 2->4).
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name == "DangerButtonPrompt" then
			DangerDirector.impulse(player, 1)
		end
	end)

	RunService.Heartbeat:Connect(function(dt: number)
		for _, g in ipairs(Games.all()) do
			if g.phase == GamePhase.EXPEDITION and g.active then
				g.danger = DangerCore.advance(g.danger, dt, Config.Danger)
				broadcastGame(g)
			end
		end
		applyLightingMax()
	end)
end

return DangerDirector
