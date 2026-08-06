--!strict
-- PROJET EXPEDITION — MapCatalog : SOURCE UNIQUE des cartes du monde et de leur navigation. Chaque entrée :
--   internal  = nom de la carte dans Workspace.Maps (nom de fichier .rbxm) ;
--   theme     = nom AFFICHÉ (label du portail) — découple le nom interne du thème du pack ;
--   hubModel  = nom du modèle-portail du pack DANS le Hub (sert de POSITION de placement), ou nil ;
--   color     = couleur par défaut du portail, {r,g,b} 0-255 (override possible via l'attribut `Color`
--               de l'instance). Tuple et non Color3 : zone pure (pas d'API Roblox).
-- Le Hub n'est pas une destination. Accès : `.list` (liste ORDONNÉE, ipairs) ou `.byInternal(nom)` (lookup
-- O(1), source unique — les appelants ne recopient plus le scan linéaire). Zone pure : données seules.
export type MapEntry = {
	internal: string,
	theme: string,
	hubModel: string?,
	color: { number },
}

local ENTRIES: { MapEntry } = {
	{
		internal = "Entrainement",
		theme = "Entraînement",
		hubModel = "Tiki Island",
		color = { 60, 200, 180 },
	},
	{
		internal = "Map01",
		theme = "Ancient Ruins",
		hubModel = "Ancient Ruins",
		color = { 210, 180, 100 },
	},
	{
		internal = "Map02",
		theme = "Corrupted Volcano",
		hubModel = "Corrupted Volcano",
		color = { 230, 90, 40 },
	},
	{ internal = "Map03", theme = "Cyber City", hubModel = "Cyber City", color = { 60, 200, 255 } },
	{
		internal = "Map04",
		theme = "Galactic Paradise",
		hubModel = "Galaxy",
		color = { 170, 90, 240 },
	},
	{ internal = "Map05", theme = "AlienTech", hubModel = "AlienTech", color = { 90, 240, 120 } },
	{ internal = "Map06", theme = "Heaven", hubModel = "Heaven", color = { 235, 235, 255 } },
	{ internal = "Map07", theme = "Magic", hubModel = "Magic", color = { 235, 90, 200 } },
	{
		internal = "Map08",
		theme = "Samurai Land",
		hubModel = "Samurai Land",
		color = { 220, 50, 60 },
	},
	{ internal = "Map09", theme = "Spooky", hubModel = "Spooky", color = { 150, 80, 210 } },
	{ internal = "Map10", theme = "Jungle", hubModel = "Jurassic", color = { 80, 190, 70 } },
	{ internal = "Map11", theme = "Island", hubModel = "Summer", color = { 240, 210, 90 } },
	{
		internal = "Map12",
		theme = "Secret World",
		hubModel = "SecretWorld",
		color = { 120, 70, 160 },
	},
}

local MapCatalog = { list = ENTRIES }

-- Index O(1) par nom interne, construit une fois au chargement (déterministe, ipairs sur liste ordonnée).
local byInternal: { [string]: MapEntry } = {}
for _, e in ipairs(ENTRIES) do
	byInternal[e.internal] = e
end

function MapCatalog.byInternal(internal: string): MapEntry?
	return byInternal[internal]
end

return MapCatalog
