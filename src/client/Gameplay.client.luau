--!strict
-- PROJET EXPEDITION — Point d'entrée client UNIQUE. Modèle HALL + PORTAILS : plus de menu 2D, on spawne
-- sur le hall et le HUD est visible d'emblée. Caméra Roblox par défaut. Le client ne fait jamais autorité.
local LoadingScreen = require(script.Parent.LoadingScreen)
local Hud = require(script.Parent.Hud)
local CarryHud = require(script.Parent.CarryHud)
local Inputs = require(script.Parent.Inputs)
local SpectatorController = require(script.Parent.SpectatorController)
local PrepHud = require(script.Parent.PrepHud)
local OverheadTags = require(script.Parent.OverheadTags)
local ExpeditionIntro = require(script.Parent.ExpeditionIntro)
local ChronoHud = require(script.Parent.ChronoHud)
-- MapVisibility DÉSACTIVÉ : le monde acheté est un espace COHÉRENT (zones réparties, StreamingEnabled gère
-- la distance). Le masquage par carte (conçu pour des maps séparées) cacherait le monde. À réactiver si on
-- veut isoler visuellement chaque zone au téléport.
-- local MapVisibility = require(script.Parent.MapVisibility)

LoadingScreen.init() -- voile plein écran d'emblée -> évite l'attente « dans le ciel », retiré quand tout est prêt

Inputs.init() -- sprint (Maj/L3) + lâcher statue (G/X)
SpectatorController.init() -- spectateur minimal (si une carte l'active plus tard)
PrepHud.init() -- salle de préparation : 4 cartes de rôle + invite + bandeau (CORE §1.3/§2.3), cross-platform
OverheadTags.init() -- rôle + vie au-dessus des AUTRES joueurs (event-driven)
ExpeditionIntro.init() -- caméra : spectateur-attente (prêt) + intro d'expédition (descente camp + 3-2-1)
ChronoHud.init() -- chrono d'expédition (haut-centre, phase EXPEDITION)

-- Le HUD dépend des assets UI (ReplicatedStorage.Assets.UI). En code-only, si l'UI n'est pas encore dans
-- ta place, on ne bloque PAS le reste (déplacement, portails) — on prévient juste dans l'Output.
local ok, err = pcall(function()
	Hud.init()
	CarryHud.init()
	Hud.setVisible(true)
	CarryHud.setVisible(true)
end)
if not ok then
	warn(
		"[HUD] UI non chargée — importe ReplicatedStorage.Assets.UI dans ta place. Détail : "
			.. tostring(err)
	)
end
