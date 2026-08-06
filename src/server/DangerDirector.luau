--!strict
-- PROJET EXPEDITION — DangerDirector : déroule le Danger scripté 0->5 (doc §6, R-GD-22/24) PAR GAME.
-- Autorité serveur : le palier (entier) de CHAQUE game est calculé via DangerCore (monotone) et DIFFUSÉ à
-- SES membres (fireToGame). Timeline temporelle + impulsion à la prise d'une relique (R-GD-22) ; le dépôt
-- n'ajoute rien (R-GD-21). Au palier max, le Danger RESTE au max (plus d'effondrement).
--
-- ⚠️ VISUEL : le rendu (Lighting/brouillard) est fait CÔTÉ CLIENT (DangerVisual) selon le palier de SA game
-- -> ambiance PAR-GAME même si le monde/Lighting serveur est partagé. Le serveur ne touche PLUS au Lighting.
-- N'avance qu'en EXPEDITION. Runtime : require par instance.
local RunService = game:GetService("RunService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DangerCore = require(ReplicatedStorage.Shared.Core.DangerCore)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local CarryService = require(script.Parent.CarryService)
local Games = require(script.Parent.Games)

local DangerDirector = {}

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
	if not g or g.phase ~= GamePhase.EXPEDITION then
		return -- invariant : le Danger n'avance qu'en EXPEDITION (relique/bouton ignorés hors phase)
	end
	g.danger = DangerCore.impulse(g.danger, amount)
	broadcastGame(g)
end

function DangerDirector.start()
	-- Prendre une relique (portage universel R-GD-82) réveille le Danger de SA game (R-GD-22).
	CarryService.onRelicGrabbed(function(player: Player)
		local g = Games.ofPlayer(player)
		if g then
			Games.fireToGame(g, "Notice", { key = "notice_danger" })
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
	end)
end

return DangerDirector
