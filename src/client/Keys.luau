--!strict
-- PROJET EXPEDITION — Keys : SOURCE UNIQUE des touches d'entrée manette (⛔ zéro KeyCode dispersé). Le
-- propriétaire fixe la CONVENTION du projet (3 boutons de façade) :
--   • TRIANGLE (ButtonY) = INTERACT : ENTRER dans un menu (focus UI) / interagir dans le monde.
--   • CROIX    (ButtonA) = CONFIRM  : VALIDER le bouton sélectionné. Roblox l'active NATIVEMENT sur le
--                                     GuiObject qui a le focus (SelectedObject) -> on n'a pas à le lier.
--   • ROND     (ButtonB) = BACK     : ANNULER / SORTIR / fermer une popup.
-- NB : Select/Options (ButtonSelect) sont réservés/absorbés par Roblox — d'où Triangle comme touche de façade.
-- Tout code qui lit une touche manette DOIT passer par ici (PrepHud, PartyHud, Popup, Inputs…).
local Keys = {}

Keys.INTERACT = Enum.KeyCode.ButtonY -- Triangle (PS) / Y (Xbox) : entrer dans un menu / interagir
Keys.CONFIRM = Enum.KeyCode.ButtonA -- Croix (PS) / A (Xbox) : valider (Roblox l'active nativement sur le focus)
Keys.BACK = Enum.KeyCode.ButtonB -- Rond (PS) / B (Xbox) : annuler / sortir / retour
Keys.SPRINT = Enum.KeyCode.ButtonL3 -- L3 : sprint (clic stick gauche)
Keys.DROP = Enum.KeyCode.ButtonX -- X (PS) : lâcher l'objet porté

return Keys
