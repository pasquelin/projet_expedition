--!strict
-- PROJET EXPEDITION — Keys : SOURCE UNIQUE des touches d'entrée manette (⛔ zéro KeyCode dispersé). Le
-- propriétaire y tient : **TRIANGLE (ButtonY) = INTERACT** (accéder aux menus / valider une interaction).
-- NB : Select/Options (ButtonSelect) sont réservés/absorbés par Roblox — d'où Triangle comme touche de façade.
-- Tout code qui lit une touche manette DOIT passer par ici (PrepHud, PartyHud modales, Inputs…).
local Keys = {}

Keys.INTERACT = Enum.KeyCode.ButtonY -- Triangle (PS) / Y (Xbox) : accéder / interagir / valider (action primaire)
Keys.BACK = Enum.KeyCode.ButtonB -- Rond (PS) / B (Xbox) : sortir / annuler / retour (action secondaire)
Keys.SPRINT = Enum.KeyCode.ButtonL3 -- L3 : sprint (clic stick gauche)
Keys.DROP = Enum.KeyCode.ButtonX -- X (PS) : lâcher l'objet porté

return Keys
