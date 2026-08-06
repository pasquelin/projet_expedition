--!strict
-- PROJET EXPEDITION — Point d'entrée client UNIQUE. Modèle HALL + PORTAILS : plus de menu 2D, on spawne
-- sur le hall et le HUD est visible d'emblée. Caméra Roblox par défaut. Le client ne fait jamais autorité.
-- ⚠️ RÉSILIENCE : chaque module s'initialise dans son PROPRE pcall (`safe`). Une erreur d'UN module ne doit
-- JAMAIS annuler les autres (sinon une seule faute -> plus de prep, plus de HUD, plus de menu). L'erreur est
-- loggée (warn) pour diagnostic, mais le reste du jeu se charge.
local LoadingScreen = require(script.Parent.LoadingScreen)
local Hud = require(script.Parent.Hud)
local CarryHud = require(script.Parent.CarryHud)
local Inputs = require(script.Parent.Inputs)
local SpectatorController = require(script.Parent.SpectatorController)
local PrepHud = require(script.Parent.PrepHud)
local OverheadTags = require(script.Parent.OverheadTags)
local ExpeditionIntro = require(script.Parent.ExpeditionIntro)
local Compass = require(script.Parent.Compass)
local CampRef = require(script.Parent.CampRef)
local DangerVisual = require(script.Parent.DangerVisual)
local PartyHud = require(script.Parent.PartyHud)
local PartyClient = require(script.Parent.PartyClient)
local Popup = require(script.Parent.Popup)
local UiFocusLock = require(script.Parent.UiFocusLock)

-- Exécute `fn` en isolant ses erreurs : un module fautif ne casse pas les suivants (résilience UI).
local function safe(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[client] init « " .. name .. " » a échoué : " .. tostring(err))
	end
end

LoadingScreen.init() -- voile plein écran d'emblée -> évite l'attente « dans le ciel », retiré quand tout est prêt

safe("Inputs", Inputs.init) -- sprint (Maj/L3) + lâcher statue (G/X)
safe("CampRef", CampRef.init) -- camp de MA game (source unique : boussole + spectateur)
safe("SpectatorController", SpectatorController.init) -- spectateur minimal
safe("Popup", Popup.start) -- composant modal réutilisable (kit)
safe("PartyClient", PartyClient.start) -- logique d'invite UNIQUE (Hub + prépa)
safe("UiFocusLock", UiFocusLock.init) -- focus UI -> bloque déplacement/saut du perso (Croix ne fait plus sauter)
safe("PartyHud", PartyHud.init) -- barre d'équipe (roster + invite + popups)
safe("PrepHud", PrepHud.init) -- salle de préparation : 4 cartes de rôle + bandeau
safe("OverheadTags", OverheadTags.init) -- rôle + vie au-dessus des AUTRES joueurs
safe("ExpeditionIntro", ExpeditionIntro.init) -- caméra : spectateur-attente + intro (camp + 3-2-1)
safe("Hud", Hud.init) -- HUD de jeu code-only (responsive) ; visibilité pilotée par la phase
safe("Compass", Compass.init) -- boussole (camp + coéquipiers), visible en EXPÉDITION
safe("DangerVisual", DangerVisual.init) -- ambiance Danger PAR-GAME (Lighting client selon le palier)

-- CarryHud dépend encore de l'asset UI éditable : si absent, on ne bloque PAS le reste.
safe("CarryHud", function()
	CarryHud.init()
	CarryHud.setVisible(true)
end)
