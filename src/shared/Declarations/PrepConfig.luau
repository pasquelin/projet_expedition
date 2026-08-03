--!strict
-- PROJET EXPEDITION — PrepConfig : SOURCE UNIQUE du sas de préparation (P-01/P-03). `MAP` = nom de la carte
-- intermédiaire dans Workspace.Maps ; `COUNTDOWN` = durée du départ automatique (secondes), skippable par le
-- pad GO. Zone pure : données seules, aucune API Roblox (cf. spec 2026-08-03-sas-preparation-design §5).
local PrepConfig = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	HUB = "Hub", -- carte du hub (retour depuis le sas), dans Workspace.Maps
	COUNTDOWN = 60, -- [À CALIBRER] (P-03) : « une minute » avant le départ auto ; le portail lance plus tôt
	-- Noms des portails DANS la map Preparation (couture) : sortie vers la map choisie / retour au Hub.
	EXIT_PORTAL = "Portal",
	RETURN_PORTAL = "ReturnPortal",
	EXIT_LABEL = "GO to play",
	RETURN_LABEL = "Return to hub",
}

return PrepConfig
