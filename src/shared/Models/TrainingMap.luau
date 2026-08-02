--!strict
-- PROJET EXPEDITION — Carte ENTRAÎNEMENT (map autonome, accès menu « Entraînement »). PAS la map de la
-- phase PREPARATION du jeu réel : c'est un bac à sable pour tester les mécaniques. RELIEF réel
-- (rampes/plateformes étagées, amendement A9), pas une dalle plate. Couture S2-03 : instances NOMMÉES
-- + tags. Portage universel (R-GD-82) : tout objet a un "CarryPrompt" (touche maintenue). Consommables
-- au CONTACT (R-GD-84) : orbes taggées "ResourceOrb" (Vitesse/Endurance). Dépôt par ZONE (R-GD-85) :
-- pad taggé "DepositVolume". Code RUNTIME : require par instance. Tout Anchored (R-RBX-09).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local LootTable = require(ReplicatedStorage.Shared.Declarations.LootTable)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)
local ResourceKind = require(ReplicatedStorage.Shared.Declarations.ResourceKind)

local TrainingMap = {}

local SPEED_COLOR = Color3.fromRGB(90, 180, 240)
local END_COLOR = Color3.fromRGB(120, 210, 120)

local function plate(
	model: Instance,
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3
): Part
	local p = Build.part({
		Name = name,
		Size = size,
		CFrame = CFrame.new(pos),
		Color = color,
		Material = Enum.Material.Slate,
	})
	p.Parent = model
	return p
end

-- Mur de périmètre (semi-transparent) : empêche de sortir de la carte et de tomber dans le vide.
local function wall(model: Instance, name: string, pos: Vector3, size: Vector3)
	local p = Build.part({
		Name = name,
		Size = size,
		CFrame = CFrame.new(pos),
		Color = Color3.fromRGB(44, 46, 54),
		Transparency = 0.75,
		Material = Enum.Material.SmoothPlastic,
	})
	p.Parent = model
end

-- Échelle Truss (grimpable mains libres), depuis `base` (sol) sur `height` studs de haut.
local function truss(model: Instance, name: string, base: Vector3, height: number): TrussPart
	local t = Instance.new("TrussPart")
	t.Name = name
	t.Anchored = true
	t.Size = Vector3.new(2, height, 2)
	t.CFrame = CFrame.new(base.X, base.Y + height / 2, base.Z)
	t.Color = Color3.fromRGB(150, 130, 90)
	t.Parent = model
	return t
end

-- Rampe = planche inclinée reliant A (bas) à B (haut). Orientation déterministe (walkable dans les deux
-- sens, y compris en portant la statue) : slab de longueur |B-A| orienté le long de A->B.
local function ramp(model: Instance, from: Vector3, to: Vector3, width: number, color: Color3)
	local dist = (to - from).Magnitude
	local part = Build.part({
		Name = "Ramp",
		Size = Vector3.new(width, 1, dist),
		Color = color,
		Material = Enum.Material.Slate,
	})
	part.CFrame = CFrame.lookAt((from + to) / 2, to)
	part.Parent = model
end

local function addPrompt(part: BasePart, name: string, actionText: string, objectText: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = CarryConfig.promptHoldSeconds
	prompt.MaxActivationDistance = CarryConfig.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
end

local function sign(model: Instance, text: string, pos: Vector3, color: Color3)
	local anchor = Build.part({
		Name = "Sign",
		Size = Vector3.new(0.4, 0.4, 0.4),
		CFrame = CFrame.new(pos),
		Color = color,
		Transparency = 1,
		CanCollide = false,
	})
	anchor.Parent = model
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(260, 52)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 2.5, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.Parent = billboard
end

-- Objet de butin PORTABLE (R-GD-82) : taille/couleur par classe, CarryPrompt (touche maintenue), attributs.
local function loot(model: Instance, id: string, pos: Vector3, color: Color3)
	local entry = LootTable[id]
	local size = if entry.class == "HEAVY"
		then Vector3.new(3, 5, 3)
		elseif entry.class == "MEDIUM" or entry.class == "RELIC" then Vector3.new(2, 3, 2)
		else Vector3.new(1.6, 1.6, 1.6)
	local part = Build.part({
		Name = "Loot_" .. id,
		Size = size,
		CFrame = CFrame.new(pos),
		Color = color,
		Material = if entry.class == "RELIC" then Enum.Material.Neon else Enum.Material.Metal,
	})
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
	addPrompt(part, "CarryPrompt", "Porter (maintenir)", id)
	part.Parent = model
end

-- Orbe de ressource ramassée au CONTACT (R-GD-84). kind = "SPEED" | "ENDURANCE".
local function orb(model: Instance, kind: string, pos: Vector3)
	local part = Build.part({
		Name = "Orb_" .. kind,
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.4, 1.4, 1.4),
		CFrame = CFrame.new(pos),
		Color = if kind == ResourceKind.SPEED then SPEED_COLOR else END_COLOR,
		Material = Enum.Material.Neon,
	})
	part.CanCollide = false
	part:SetAttribute("ResourceType", kind)
	part:SetAttribute("Active", true)
	CollectionService:AddTag(part, "ResourceOrb")
	part.Parent = model
end

function TrainingMap.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Training"

	-- Sol du camp (niveau 0) + périmètre.
	plate(
		model,
		"Floor",
		Vector3.new(0, -0.5, -30),
		Vector3.new(220, 1, 260),
		Color3.fromRGB(64, 66, 74)
	)
	plate(
		model,
		"CampZone",
		Vector3.new(0, 0.1, 12),
		Vector3.new(60, 0.2, 44),
		Color3.fromRGB(86, 150, 96)
	)

	-- Murs de périmètre (bords du Floor : x ±110, z -160..100) — hauteur 50, on ne tombe plus dans le vide.
	wall(model, "WallXPos", Vector3.new(110, 24, -30), Vector3.new(2, 50, 262))
	wall(model, "WallXNeg", Vector3.new(-110, 24, -30), Vector3.new(2, 50, 262))
	wall(model, "WallZPos", Vector3.new(0, 24, 100), Vector3.new(222, 50, 2))
	wall(model, "WallZNeg", Vector3.new(0, 24, -160), Vector3.new(222, 50, 2))

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CampSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 1, 20)
	spawn.Color = Color3.fromRGB(96, 180, 104)
	spawn.Parent = model

	-- Dépôt PAR ZONE (marche dessus) + extraction (maintenir).
	local depositPad = plate(
		model,
		"DepositPad",
		Vector3.new(16, 0.5, 14),
		Vector3.new(8, 1, 8),
		Color3.fromRGB(240, 220, 80)
	)
	CollectionService:AddTag(depositPad, "DepositVolume")
	sign(model, "DÉPÔT (marche dessus)", Vector3.new(16, 2, 14), Color3.fromRGB(240, 220, 80))

	local extractPad = plate(
		model,
		"ExtractPad",
		Vector3.new(-16, 0.5, 14),
		Vector3.new(8, 1, 8),
		Color3.fromRGB(80, 220, 120)
	)
	addPrompt(extractPad, "ExtractPrompt", "S'extraire (maintenir)", "Sortie")
	sign(model, "EXTRACTION (maintenir)", Vector3.new(-16, 2, 14), Color3.fromRGB(80, 220, 120))

	-- RELIEF : rampe du camp (niveau 0) vers une plateforme surélevée (niveau +8) où trône la statue.
	ramp(model, Vector3.new(0, 0.5, 2), Vector3.new(0, 8, -18), 16, Color3.fromRGB(96, 96, 108))
	plate(
		model,
		"MidPlatform",
		Vector3.new(0, 8, -30),
		Vector3.new(40, 1, 28),
		Color3.fromRGB(104, 104, 116)
	)
	sign(
		model,
		"PORTAGE — descends la statue au dépôt",
		Vector3.new(0, 11, -30),
		Color3.fromRGB(220, 200, 150)
	)
	loot(model, "statue", Vector3.new(0, 11, -34), Color3.fromRGB(210, 190, 150))

	-- Butin léger (à porter un par un jusqu'au dépôt) sur le relief.
	loot(model, "coin", Vector3.new(-10, 9.3, -30), Color3.fromRGB(230, 200, 90))
	loot(model, "gem", Vector3.new(10, 9.3, -30), Color3.fromRGB(120, 230, 200))
	loot(model, "vase", Vector3.new(-24, 1.3, -6), Color3.fromRGB(200, 130, 90))

	-- Station ESCALADE : échelle Truss vers une plateforme haute (niveau +16) portant la relique.
	plate(
		model,
		"ClimbBase",
		Vector3.new(40, 0.2, -4),
		Vector3.new(16, 0.4, 16),
		Color3.fromRGB(110, 110, 120)
	)
	truss(model, "ClimbLadder", Vector3.new(40, 0, 2), 16)
	plate(
		model,
		"ClimbTop",
		Vector3.new(40, 16, -6),
		Vector3.new(18, 1, 14),
		Color3.fromRGB(120, 120, 132)
	)
	sign(model, "ESCALADE (mains libres)", Vector3.new(40, 19, -6), Color3.fromRGB(160, 200, 160))
	loot(model, "relic", Vector3.new(40, 18, -10), Color3.fromRGB(240, 200, 60))

	-- Station SPRINT : couloir jalonné d'ORBES DE VITESSE (ramassées au passage) — plus de barres.
	for i = 0, 6 do
		orb(model, ResourceKind.SPEED, Vector3.new(-40, 2, -2 - i * 8))
	end
	sign(
		model,
		"SPRINT (Maj / L3) — attrape les orbes bleues",
		Vector3.new(-40, 3.5, -2),
		SPEED_COLOR
	)

	-- Orbes d'ENDURANCE près de la rampe (tu en auras besoin pour porter en montée/descente).
	orb(model, ResourceKind.ENDURANCE, Vector3.new(-6, 1.4, 6))
	orb(model, ResourceKind.ENDURANCE, Vector3.new(6, 1.4, 6))
	orb(model, ResourceKind.ENDURANCE, Vector3.new(0, 9.4, -22))

	-- Station ASCENSEUR : plateforme ancrée qui monte/descend (T-03).
	plate(
		model,
		"ElevatorBase",
		Vector3.new(-40, 0.2, -44),
		Vector3.new(14, 0.4, 14),
		Color3.fromRGB(100, 100, 112)
	)
	local car = plate(
		model,
		"ElevatorCar",
		Vector3.new(-40, 1, -44),
		Vector3.new(10, 1, 10),
		Color3.fromRGB(160, 160, 175)
	)
	car:SetAttribute("LowY", 1)
	car:SetAttribute("HighY", 16)
	addPrompt(car, "ElevatorPrompt", "Appeler / envoyer l'ascenseur", "Ascenseur")
	plate(
		model,
		"ElevatorTop",
		Vector3.new(-40, 16, -54),
		Vector3.new(14, 1, 12),
		Color3.fromRGB(120, 120, 132)
	)
	sign(model, "ASCENSEUR", Vector3.new(-40, 3, -44), Color3.fromRGB(170, 190, 210))

	-- Station CHUTE (R-GD-57) : DEUX tours indépendantes, chacune avec SA propre échelle vers SA
	-- plateforme (comme la station Escalade — pas de palier au milieu d'une échelle, injoignable). Les
	-- autres points hauts (16) sont sous le seuil létal ; il faut ~40 pour vider la Vie (safeFallStuds 12).

	-- Tour MODÉRÉE (Y22) : sauter -> ~50 dégâts (test du seuil).
	plate(
		model,
		"FallBaseMid",
		Vector3.new(55, 0.2, -30),
		Vector3.new(12, 0.4, 12),
		Color3.fromRGB(112, 104, 100)
	)
	truss(model, "FallLadderMid", Vector3.new(55, 0, -24), 24) -- dépasse ~1.5 la plateforme (remontage facile)
	plate(
		model,
		"FallTopMid",
		Vector3.new(55, 22, -30),
		Vector3.new(12, 1, 12),
		Color3.fromRGB(122, 112, 108)
	)
	sign(
		model,
		"CHUTE MODÉRÉE — saute (~50 dégâts)",
		Vector3.new(55, 25, -30),
		Color3.fromRGB(235, 185, 120)
	)

	-- Tour BLESSÉ (Y40) : sauter -> Vie vidée -> BLESSÉ.
	plate(
		model,
		"FallBaseTop",
		Vector3.new(85, 0.2, -30),
		Vector3.new(16, 0.4, 16),
		Color3.fromRGB(112, 100, 100)
	)
	truss(model, "FallLadderTop", Vector3.new(85, 0, -24), 42) -- dépasse ~1.5 la plateforme (remontage facile)
	plate(
		model,
		"FallTop",
		Vector3.new(85, 40, -30),
		Vector3.new(14, 1, 14),
		Color3.fromRGB(132, 108, 108)
	)
	sign(model, "SAUTE ICI → BLESSÉ", Vector3.new(85, 43, -30), Color3.fromRGB(240, 120, 120))

	sign(
		model,
		"ENTRAÎNEMENT — teste chaque mécanique",
		Vector3.new(0, 4, 20),
		Color3.fromRGB(235, 220, 170)
	)

	model.Parent = parent
	return model
end

return TrainingMap
