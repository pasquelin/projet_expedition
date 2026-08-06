--!strict
-- PROJET EXPEDITION — Config : FICHIER UNIQUE DE TOUS LES PARAMÈTRES RÉGLABLES du jeu (source de vérité des
-- « [À CALIBRER] », timings, comptes, défauts et palettes). ⛔ ZÉRO littéral magique dispersé : un réglage a
-- UNE seule adresse, ici. Zone PURE : nombres / strings / TRIPLETS RGB (pas de Color3 — le client fabrique
-- Color3.fromRGB via UiTemplate.color3). Le CONTENU volumineux garde son module (les 12 mondes = MapCatalog,
-- le butin = LootTable) ; ICI vivent les RÉGLAGES. Requiert Role (enum) pour clef les tables par rôle.
local Role = require("@Shared/Declarations/Role")

local Config = {}

-- Cartes : SOURCE UNIQUE des noms d'arbre partagés par tous les lecteurs (⛔ zéro littéral dispersé).
Config.Maps = {
	FOLDER = "Maps", -- Workspace.<FOLDER> : le dossier où vivent toutes les cartes
	GROUND = "Ground", -- enfant DÉCLENCHEUR d'un Model de couture (portail, coffre) : c'est lui la zone
}

-- Hub (hall central, CORE §1.3) : SOURCE UNIQUE du nom de la carte — lu par les portails (HubPortals) et
-- par la SORTIE (ExitService : un portail `Destination = MAP` posé dans une carte de match = « je m'en vais »).
Config.Hub = {
	MAP = "Hub", -- carte du hall (asset assets/maps/Hub.rbxm) ; porte le seul SpawnLocation actif
}

-- Préparation (salle d'équipe, CORE §1.3).
Config.Prep = {
	MAP = "Preparation", -- carte intermédiaire (asset assets/maps/Preparation.rbxm)
	COUNTDOWN = 60, -- [À CALIBRER] : secours si tous ne sont pas prêts (secondes)
	CHOSEN = "@CHOISI", -- sentinelle d'attribut `Destination` : « le monde choisi au Hub » = portail PRÊT
}

-- Entrée en expédition (intro + chrono, CORE §1.3/§8).
Config.Expedition = {
	COUNTDOWN_FROM = 3, -- décompte « 3 · 2 · 1 · GO » ; la caméra descend PENDANT ce décompte (= introSeconds)
	CHRONO_ATTR = "Chrono", -- attribut (secondes) posé sur le Model de la carte (config par map)
	CHRONO_DEFAULT = 600, -- [À CALIBRER] : 10 min si la carte ne porte pas l'attribut
	IN_EXPEDITION_ATTR = "InExpedition", -- attribut PAR JOUEUR (serveur) : ce joueur est-il DANS l'expédition
	CAMP_SEAM = "SpawnPoint", -- couture du CAMP (part invisible, POSÉE AU SOL) : arrivée par portail,
	-- arrivée en expédition, respawn, cible de la boussole, cadrage du spectateur. UN SEUL objet par carte
	-- (⛔ pas de doublon `SpawnCamp` : le point d'arrivée du pack EST le camp).
	CHEST_SEAM = "ExtractionChest", -- couture du COFFRE (CORE §5) : Model posé dans la carte (visuel = coffre,
	-- prefab Assets.Models.ExtractionChest) + enfant `Ground` = la zone de DÉPÔT (y entrer en portant un objet
	-- le sécurise). ⛔ ce n'est PAS la sortie : la sortie est le `Portal` vers Config.Hub.MAP.
	PORTAL_COOLDOWN = 2, -- s : anti-rebond d'un portail (arrivée / re-contact) — Hub, prépa, sortie
	RESOLVE_TICK = 0.4, -- s : cadence de la boucle de fin (le chrono tombe tout seul, aucun event ne le dit)
	SCORE_SECONDS = 8, -- s : durée d'affichage de l'écran de fin avant le retour au Hub
}

-- Durée de l'intro = celle du décompte : la caméra DESCEND PENDANT le 3-2-1 (simultané, pas l'un après
-- l'autre). Source unique, synchro avec le gel serveur.
function Config.Expedition.introSeconds(): number
	return Config.Expedition.COUNTDOWN_FROM
end

-- Équipes + isolation par serveurs réservés (brique 3). Le CAP d'équipe fait autorité dans PartyCore.MAX
-- (⛔ pas redupliqué ici). `liveIsolation` = INTERRUPTEUR de déploiement : tant que FALSE, comportement
-- brique 2 PARTOUT (même en jeu publié) — on l'active quand on est prêt à tester l'isolation en publié.
Config.Party = {
	liveIsolation = false, -- ⛔ OFF par défaut : n'active la vraie isolation (serveurs réservés) que si true ET publié
	memoryStoreName = "Parties", -- nom du HashMap MemoryStore du carnet cross-serveur (mode LIVE)
	recordTtlSeconds = 3600, -- TTL d'un enregistrement d'équipe (rafraîchi tant qu'un membre est en ligne)
}

-- Budget de vies par map (CORE §2.2/§8) — attribut `Vies` sur le Model de la carte ; ce défaut sert si absent.
Config.Lives = {
	ATTR = "Vies", -- attribut de map (config par map, CORE §8)
	DEFAULT = 3, -- [À CALIBRER]
}

-- Rôles : présentation réglable (identité). L'ENUM et l'ordre restent dans Role ; ICI la couleur/le libellé.
Config.Roles = {
	-- ⛔ CLÉS de localisation (Declarations/Strings), pas le texte : le client résout via Loc.get (langue du joueur).
	LABEL = {
		[Role.SCOUT] = "role_scout_label",
		[Role.CARRIER] = "role_carrier_label",
		[Role.TECHNICIAN] = "role_technician_label",
		[Role.MEDIC] = "role_medic_label",
	},
	TAGLINE = {
		[Role.SCOUT] = "role_scout_tag",
		[Role.CARRIER] = "role_carrier_tag",
		[Role.TECHNICIAN] = "role_technician_tag",
		[Role.MEDIC] = "role_medic_tag",
	},
	-- Couleur d'identité (triplet RGB pur ; le client -> Color3.fromRGB).
	RGB = {
		[Role.SCOUT] = { 120, 200, 255 },
		[Role.CARRIER] = { 255, 180, 90 },
		[Role.TECHNICIAN] = { 150, 230, 160 },
		[Role.MEDIC] = { 255, 130, 140 },
	},
}

-- Boussole (CORE §7) : bandeau horizontal bas-centre. Camp + coéquipiers, RIEN d'autre. Tout en Scale.
Config.Compass = {
	fovDegrees = 180, -- largeur angulaire totale du ruban (cible au bord = ±90°)
	band = {
		position = { x = 0.5, y = 0.97 }, -- ancre (0.5, 1) : centré en bas
		size = { x = 0.34, y = 0.045 }, -- ruban fin
	},
	markerScale = 0.8, -- diamètre d'un marqueur = 80 % de la hauteur du ruban
	-- (coéquipier sans rôle : réutilise Config.Ui.TEXT_NEUTRAL — pas de teinte dupliquée)
	cardinalColor = { 235, 232, 210 }, -- teinte des repères cardinaux N/E/S/O (CORE §7 amendé)
}

-- Palette d'UI (triplets RGB). Réglages de couleur partagés par les écrans (⛔ zéro couleur en dur).
Config.Ui = {
	TEXT = { 245, 245, 250 }, -- texte principal
	TEXT_DIM = { 170, 176, 190 }, -- texte secondaire
	TEXT_NEUTRAL = { 210, 214, 224 }, -- rôle « aucun »
	HIGHLIGHT = { 255, 235, 150 }, -- accent jaune (bandeau)
	DANGER_ACCENT = { 235, 110, 60 }, -- accent orange de la puce Danger (HUD)
	COUNTDOWN = { 255, 240, 180 }, -- décompte 3-2-1
	CARD_BG = { 24, 26, 34 }, -- fond d'une carte de rôle au repos
	CARD_STROKE = { 60, 64, 78 }, -- bordure d'une carte non sélectionnée
	PANEL_BG = { 15, 15, 22 }, -- fond des panneaux/bandeaux
	BAR_BG = { 20, 20, 26 }, -- fond d'une barre (vie)
	INVITE_BG = { 70, 120, 210 }, -- bouton primaire (confirmer / positif) ; aussi le bouton « Invite » (bleu)
	MENU_TEAM = { 95, 185, 150 }, -- bouton « Team » de la barre de droite (vert d'eau) — distinct d'Invite
	MENU_ROLE = { 225, 150, 70 }, -- bouton « Role » de la barre de droite (orange) — distinct d'Invite/Team
	DANGER_BG = { 200, 66, 66 }, -- bouton annuler / action destructive (rouge)
	HEALTH_HIGH = { 120, 220, 130 }, -- barre de vie pleine
	HEALTH_LOW = { 230, 70, 60 }, -- barre de vie vide
	BAR_VIE = { 230, 90, 90 }, -- barre Vie (HUD)
	BAR_VITESSE = { 110, 180, 255 }, -- barre Vitesse (HUD)
	BAR_ENDURANCE = { 120, 220, 130 }, -- barre Endurance (HUD)
	CARD_LIFT = -14, -- décalage vertical (offset px) d'une carte survolée/sélectionnée
	CARD_TWEEN = 0.12, -- s : durée du tween de « soulèvement »
}

-- Icônes du HUD : rbxassetid de la variante BLANCHE (teintée en jeu à la couleur de la barre). À REMPLIR
-- après import dans Studio (source : assets/icons/, prendre les PNG « White »). Tant que vide (""), l'UI
-- affiche une pastille de couleur en repli (rien ne casse). Format : "rbxassetid://<id>".
Config.Icons = {
	VIE = "rbxassetid://120693327525767", -- Main/Heart White
	ENDURANCE = "rbxassetid://82734421646256", -- Player/Arm White (force / portage)
	VITESSE = "rbxassetid://79384191722474", -- Main/Lighting White (éclair)
	DANGER = "rbxassetid://97423855631036", -- Player/Skull White
	KITS = "rbxassetid://87647487644668", -- Item/Potion White
	SECURED = "rbxassetid://102279668597223", -- Item/Chest White (butin)
	CHRONO = "", -- Item/Clock White (plus utilisé : le chrono est devenu du texte)
	CAMP = "", -- Main/Flag White (repère du camp sur la boussole) — repli pastille tant que vide
}

-- Sons (rbxassetid). SOURCE UNIQUE ; "" = pas de son (rien ne casse).
Config.Sounds = {
	COUNTDOWN = "rbxassetid://85526796161062", -- décompte d'intro « 3-2-1 » (joué au début du compte à rebours)
}

-- Portage HEAVY/DOWNED (CORE §2.1, R-GD-13/14/15/73/74). Offsets en composantes brutes (Vector3/CFrame
-- construits au runtime : ici, zone pure = pas de types Roblox). [À CALIBRER].
Config.Carry = {
	gripOffset = { x = 0, y = 1.0, z = -3.0 }, -- statue tenue devant/au-dessus (offset local au HRP)
	lightGripOffset = { y = 0.2, margin = 1.5 }, -- objet léger calé sur sa taille
	soloWalkMul = 0.45, -- malus de vitesse du portage HEAVY en solo (lent)
	duoWalkMul = 1.0, -- assisté (aura) : le poids n'a plus d'effet (R-GD-15, bonus jamais verrou)
	assistRadius = 12, -- rayon (studs) de l'aura du porteur
	assistTickSeconds = 0.2, -- cadence d'évaluation de l'aura (~5 Hz)
	downedWalkMul = 0.6,
	promptHoldSeconds = 0.35,
	promptDistance = 10,
}

-- Danger scripté (CORE §4, R-GD-22/24). Timeline temporelle + impulsions. [À CALIBRER].
Config.Danger = {
	timeToMax = 600, -- s pour atteindre le palier max par le temps seul
	relicImpulse = 2, -- montée instantanée à la prise d'une relique
	-- Ambiance par palier (triplets RGB, ⛔ zéro couleur en dur) : interpolés BASE -> DANGER selon level/MAX.
	ambientBase = { 70, 70, 78 },
	ambientDanger = { 25, 12, 12 },
	fogBase = { 120, 125, 140 },
	fogDanger = { 120, 30, 20 },
	fogEndClear = 1200, -- FogEnd au palier 0 (brouillard lointain)
	fogEndMax = 180, -- FogEnd au palier max (brouillard refermé)
}

-- Santé & dégâts (CORE §2.2, R-GD-16/57). Source de dégâts V1 = la CHUTE (télégraphiée par la hauteur). [À CALIBRER].
Config.Health = {
	maxHealth = 100,
	safeFallStuds = 12, -- chute en dessous : aucun dégât
	damagePerStud = 5, -- au-delà : dégâts par stud
	downedCrawlMul = 0.35, -- vitesse en BLESSÉ (rampe)
	downedSeconds = 15, -- [À CALIBRER] fenêtre BLESSÉ->MORT (CORE §2.2 : « long, lisible » ; court pour tester)
}

-- Base de mouvement (R-GD-32). Vitesse effective = base × walkMul (charge) × malus (portage). [À CALIBRER].
Config.Movement = {
	baseWalkSpeed = 16,
	sprintMul = 1.5, -- bonus de sprint (Maj / L3)
	baseJumpPower = 50,
	baseJumpHeight = 7.2,
}

-- Barres de ressources : Vitesse (sprint) + Endurance (portage), 0..100 (CORE §2.1). [À CALIBRER].
Config.Stats = {
	maxSpeed = 100,
	maxEndurance = 100,
	speedRegenPerSec = 12, -- Vitesse : remonte avec le temps
	sprintDrainPerSec = 28, -- se vide au sprint
	enduranceRegenPerSec = 10, -- Endurance : remonte au repos
	carryDrainPerSec = 9, -- se vide en portant (× poids / poids de référence)
	carryRefWeight = 30, -- objet « moyen » : facteur 1
	speedItemAmount = 40, -- orbes ramassées au contact
	enduranceItemAmount = 40,
	orbRespawnSeconds = 6,
	broadcastSeconds = 0.12, -- cadence de diffusion des barres (~8 Hz)
}

return Config
