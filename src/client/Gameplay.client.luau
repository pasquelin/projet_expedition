--!strict
-- PROJET EXPEDITION — Point d'entrée client gameplay : démarre les HUD/contrôleurs de jeu (distinct du
-- StartMenu). Un seul LocalScript pour ordonner le démarrage. Le client ne fait jamais autorité.
local CarryHud = require(script.Parent.CarryHud)

CarryHud.start()
