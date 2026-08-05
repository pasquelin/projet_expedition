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
local Compass = require(script.Parent.Compass)
local DangerVisual = require(script.Parent.DangerVisual)
local PartyHud = require(script.Parent.PartyHud)
local PartyClient = require(script.Parent.PartyClient)
local Popup = require(script.Parent.Popup)
-- MapVisibility DÉSACTIVÉ : le monde acheté est un espace COHÉRENT (zones réparties, StreamingEnabled gère
-- la distance). Le masquage par carte (conçu pour des maps séparées) cacherait le monde. À réactiver si on
-- veut isoler visuellement chaque zone au téléport.
-- local MapVisibility = require(script.Parent.MapVisibility)

LoadingScreen.init() -- voile plein écran d'emblée -> évite l'attente « dans le ciel », retiré quand tout est prêt

Inputs.init() -- sprint (Maj/L3) + lâcher statue (G/X)
SpectatorController.init() -- spectateur minimal (si une carte l'active plus tard)
Popup.start() -- composant modal réutilisable (kit) : construit une fois, réutilisé partout
PartyClient.start() -- logique d'invite UNIQUE (partagée Hub + prépa)
PartyHud.init() -- barre d'équipe (brique 3) : Invite + Change role + roster + Quitter/Rejoindre + popups ;
-- ⚠️ AVANT PrepHud : PrepHud pilote le bouton « Change role » qui vit dans PartyHud
PrepHud.init() -- salle de préparation : 4 cartes de rôle + bandeau (CORE §1.3/§2.3), cross-platform
OverheadTags.init() -- rôle + vie au-dessus des AUTRES joueurs (event-driven)
ExpeditionIntro.init() -- caméra : spectateur-attente (prêt) + intro d'expédition (descente camp + 3-2-1)

Hud.init() -- HUD de jeu code-only (responsive) ; visibilité pilotée par la phase (masqué au Hub / en prépa)
Compass.init() -- boussole (camp + coéquipiers), visible en EXPÉDITION (CORE §7)
DangerVisual.init() -- ambiance Danger PAR-GAME (Lighting appliqué côté client selon le palier de SA game)

-- CarryHud dépend encore de l'asset UI éditable : si absent, on ne bloque PAS le reste (portails, déplacement).
local ok, err = pcall(function()
	CarryHud.init()
	CarryHud.setVisible(true)
end)
if not ok then
	warn(
		"[CarryHud] asset UI non chargé — importe ReplicatedStorage.Assets.UI dans ta place. Détail : "
			.. tostring(err)
	)
end
