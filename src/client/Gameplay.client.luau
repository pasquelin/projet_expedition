--!strict
-- PROJET EXPEDITION — Point d'entrée client UNIQUE. Pas de menu custom au départ : le launcher Roblox
-- (« Jouer ») EST l'entrée ; on spawn directement dans le jeu, HUD affiché, caméra Roblox native. Le
-- client ne fait jamais autorité. (Un menu de sélection de mode viendra quand le jeu réel existera.)
local Hud = require(script.Parent.Hud)
local CarryHud = require(script.Parent.CarryHud)
local Inputs = require(script.Parent.Inputs)

Hud.init()
Hud.setVisible(true)
CarryHud.init()
CarryHud.setVisible(true)
Inputs.init() -- sprint (Maj/L3) + lâcher objet (G/X)
