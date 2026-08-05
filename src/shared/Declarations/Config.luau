--!strict
-- PROJET EXPEDITION — Config : FICHIER UNIQUE DE TOUS LES PARAMÈTRES RÉGLABLES du jeu (source de vérité des
-- « [À CALIBRER] », timings, comptes, défauts et palettes). ⛔ ZÉRO littéral magique dispersé : un réglage a
-- UNE seule adresse, ici. Zone PURE : nombres / strings / TRIPLETS RGB (pas de Color3 — le client fabrique
-- Color3.fromRGB via UiTemplate.color3). Le CONTENU volumineux garde son module (les 12 mondes = MapCatalog,
-- le butin = LootTable) ; ICI vivent les RÉGLAGES. Requiert Role (enum) pour clef les tables par rôle.
local Role = require("@Shared/Declarations/Role")

local Config = {}

-- Préparation (salle d'équipe, CORE §1.3).
Config.Prep = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	COUNTDOWN = 60, -- [À CALIBRER] : secours si tous ne sont pas prêts (secondes)
	CHOSEN = "@CHOISI", -- sentinelle d'attribut `Destination` : « le monde choisi au Hub » = portail PRÊT
}

-- Entrée en expédition (intro + chrono, CORE §1.3/§8).
Config.Expedition = {
	CAMERA_DESCENT = 2.0, -- s : descente de la caméra vers le camp
	COUNTDOWN_FROM = 3, -- décompte affiché « 3 · 2 · 1 · GO »
	CHRONO_ATTR = "Chrono", -- attribut (secondes) posé sur le Model de la carte (config par map)
	CHRONO_DEFAULT = 600, -- [À CALIBRER] : 10 min si la carte ne porte pas l'attribut
	CAMP_SEAM = "SpawnCamp", -- couture du camp : arrivée en expédition + respawn
}

-- Durée totale de gel = descente caméra + un tick par palier de décompte (dérivé, jamais dupliqué).
function Config.Expedition.introSeconds(): number
	return Config.Expedition.CAMERA_DESCENT + Config.Expedition.COUNTDOWN_FROM
end

-- Budget de vies par map (CORE §2.2/§8) — attribut de map, ce défaut sert si absent.
Config.Lives = {
	DEFAULT = 3, -- [À CALIBRER]
}

-- Rôles : présentation réglable (identité). L'ENUM et l'ordre restent dans Role ; ICI la couleur/le libellé.
Config.Roles = {
	LABEL = {
		[Role.SCOUT] = "Scout",
		[Role.CARRIER] = "Carrier",
		[Role.TECHNICIAN] = "Technician",
		[Role.MEDIC] = "Medic",
	},
	TAGLINE = {
		[Role.SCOUT] = "Spots traps",
		[Role.CARRIER] = "Hauls the heavy",
		[Role.TECHNICIAN] = "Works mechanisms faster",
		[Role.MEDIC] = "Revives the downed",
	},
	-- Couleur d'identité (triplet RGB pur ; le client -> Color3.fromRGB).
	RGB = {
		[Role.SCOUT] = { 120, 200, 255 },
		[Role.CARRIER] = { 255, 180, 90 },
		[Role.TECHNICIAN] = { 150, 230, 160 },
		[Role.MEDIC] = { 255, 130, 140 },
	},
}

-- Palette d'UI (triplets RGB). Réglages de couleur partagés par les écrans (⛔ zéro couleur en dur).
Config.Ui = {
	TEXT = { 245, 245, 250 }, -- texte principal
	TEXT_DIM = { 170, 176, 190 }, -- texte secondaire
	TEXT_NEUTRAL = { 210, 214, 224 }, -- rôle « aucun »
	HIGHLIGHT = { 255, 235, 150 }, -- accent jaune (bandeau)
	COUNTDOWN = { 255, 240, 180 }, -- décompte 3-2-1
	CARD_BG = { 24, 26, 34 }, -- fond d'une carte de rôle au repos
	CARD_STROKE = { 60, 64, 78 }, -- bordure d'une carte non sélectionnée
	PANEL_BG = { 15, 15, 22 }, -- fond des panneaux/bandeaux
	BAR_BG = { 20, 20, 26 }, -- fond d'une barre (vie)
	INVITE_BG = { 70, 120, 210 }, -- bouton Invite
	HEALTH_HIGH = { 120, 220, 130 }, -- barre de vie pleine
	HEALTH_LOW = { 230, 70, 60 }, -- barre de vie vide
	CARD_LIFT = -14, -- décalage vertical (offset px) d'une carte survolée/sélectionnée
	CARD_TWEEN = 0.12, -- s : durée du tween de « soulèvement »
}

return Config
