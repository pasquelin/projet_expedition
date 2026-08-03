--!strict
-- PROJET EXPEDITION — PrepConfig : SOURCE UNIQUE du sas de préparation (P-01/P-03). `MAP` = nom de la carte
-- intermédiaire dans Workspace.Maps ; `COUNTDOWN` = durée du départ automatique (secondes), skippable par le
-- pad GO. Zone pure : données seules, aucune API Roblox (cf. spec 2026-08-03-sas-preparation-design §5).
local PrepConfig = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	COUNTDOWN = 60, -- [À CALIBRER] (P-03) : « une minute » avant le départ auto ; le pad GO lance plus tôt
}

return PrepConfig
