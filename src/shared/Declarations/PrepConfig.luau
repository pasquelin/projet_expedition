--!strict
-- PROJET EXPEDITION — PrepConfig : SOURCE UNIQUE du sas de préparation (P-01/P-03). `MAP` = nom de la carte
-- intermédiaire dans Workspace.Maps ; `COUNTDOWN` = durée du départ automatique (secondes), skippable par le
-- pad GO. Zone pure : données seules, aucune API Roblox (cf. spec 2026-08-03-sas-preparation-design §5).
local PrepConfig = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	HUB = "Hub", -- carte du hub (retour depuis le sas), dans Workspace.Maps
	COUNTDOWN = 60, -- [À CALIBRER] (P-03) : « une minute » avant le départ auto ; le portail lance plus tôt
	-- HOMOGÈNE AVEC LE HUB : les portails de la prép sont des Model nommés `Portal` (nichables dans un parent
	-- déco), distingués par l'attribut `Destination` (même couture que HubPortals). Le code SCANNE les
	-- descendants. Valeur `CHOSEN` = sortie dynamique (map choisie au Hub, par joueur) ; toute autre valeur =
	-- téléport direct vers cette map (ex. `Hub` = retour).
	PORTAL_NAME = "Portal",
	DEST_ATTR = "Destination",
	CHOSEN = "@CHOISI", -- sentinelle : « la map que le joueur a choisie au Hub » (pending)
	-- Libellé (« GO to play » / « Return to hub ») + couleur : BAKÉS dans l'asset (Text + Color des portails),
	-- éditables à la souris — le code ne les gère plus (R-RBX-15).
}

return PrepConfig
