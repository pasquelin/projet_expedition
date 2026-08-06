--!strict
-- PROJET EXPEDITION — DangerVisual : rendu du Danger CÔTÉ CLIENT (option A de la refonte par-game). Le
-- serveur diffuse le palier de MA game (remote "Danger", ciblé) ; ce module applique localement l'ambiance
-- (Lighting : brouillard qui se referme, teinte) selon CE palier -> ambiance PAR-GAME même si le monde et le
-- service Lighting sont partagés côté serveur. Hors expédition (ou palier 0) : on restaure la Lighting
-- d'origine de la carte. Palette = données Config.Danger (source unique). Runtime : require par instance.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local UiTemplate = require(script.Parent.UiTemplate)

local DangerVisual = {}

local D = Config.Danger
local c3 = UiTemplate.color3 -- ⛔ source unique RGB->Color3 (zéro duplication)
local BASE_AMBIENT = c3(D.ambientBase)
local DANGER_AMBIENT = c3(D.ambientDanger)
local BASE_FOG = c3(D.fogBase)
local DANGER_FOG = c3(D.fogDanger)

-- Snapshot de la Lighting d'origine (carte/pack) pour la restaurer quand le Danger retombe / hors expédition.
local snapshot: { [string]: any } = {}
local currentLevel = 0
local inExpedition = false

local function takeSnapshot()
	snapshot = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		FogColor = Lighting.FogColor,
		FogStart = Lighting.FogStart,
		FogEnd = Lighting.FogEnd,
	}
end

local function restore()
	if not snapshot.Ambient then
		return
	end
	Lighting.Ambient = snapshot.Ambient
	Lighting.OutdoorAmbient = snapshot.OutdoorAmbient
	Lighting.FogColor = snapshot.FogColor
	Lighting.FogStart = snapshot.FogStart
	Lighting.FogEnd = snapshot.FogEnd
end

-- Effet observable par palier (identique à l'ancien rendu serveur ; t = level/MAX). Config = source unique.
local function applyEffects(level: number)
	local t = level / DangerCore.MAX_LEVEL
	Lighting.Ambient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.OutdoorAmbient = BASE_AMBIENT:Lerp(DANGER_AMBIENT, t)
	Lighting.FogColor = BASE_FOG:Lerp(DANGER_FOG, t)
	Lighting.FogEnd = D.fogEndClear - (D.fogEndClear - D.fogEndMax) * t -- le brouillard se referme
	Lighting.FogStart = 0
end

local function refresh()
	if inExpedition and currentLevel > 0 then
		applyEffects(currentLevel)
	else
		restore() -- Danger 0 / hors expédition : Lighting d'origine de la carte (R : « laisse la Lighting du pack »)
	end
end

function DangerVisual.init()
	takeSnapshot()

	Net.event("Danger").OnClientEvent:Connect(function(p: { level: number })
		currentLevel = p.level
		refresh()
	end)

	-- La phase pilote l'application : on ne teinte QU'en expédition (le Hub/prépa gardent leur ambiance).
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		local wasExpedition = inExpedition
		inExpedition = p.phase == GamePhase.EXPEDITION
		if not inExpedition then
			currentLevel = 0
		elseif not wasExpedition then
			takeSnapshot() -- (re)photographie l'ambiance de la carte à l'entrée en expédition, avant de teinter
		end
		refresh()
	end)
end

return DangerVisual
