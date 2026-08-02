--!strict
-- PROJET EXPEDITION — Point d'entrée client UNIQUE : construit les HUD (masqués) puis le menu, qui
-- révèle/masque le HUD via callbacks (soit menu, soit jeu). Caméra Roblox par défaut. Le client ne fait
-- jamais autorité.
local Hud = require(script.Parent.Hud)
local CarryHud = require(script.Parent.CarryHud)
local StartMenu = require(script.Parent.StartMenu)
local Inputs = require(script.Parent.Inputs)
local SpectatorController = require(script.Parent.SpectatorController)

Hud.init()
CarryHud.init()
Inputs.init() -- sprint (Maj/L3) + lâcher statue (G/X)
SpectatorController.init() -- spectateur minimal (mode Jouer, R-GD-58)

StartMenu.init({
	onPlay = function()
		Hud.setVisible(true)
		CarryHud.setVisible(true)
	end,
	onMenu = function()
		Hud.setVisible(false)
		CarryHud.setVisible(false)
	end,
})
