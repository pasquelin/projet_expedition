--!strict
-- PROJET EXPEDITION — Carte PREPARATION (phase de départ, doc §3.1 : camp/équipement/briefing). Sert
-- aussi de terrain d'entraînement (esprit manoir Tomb Raider) : des STATIONS pour tester chaque
-- mécanique. Couture S2-03 : le runtime lie des instances NOMMÉES (prompts + attributs), jamais des
-- positions. Verticalité réelle (échelle Truss native + ascenseur) pour tester escalade/ascenseur.
-- Code RUNTIME : require par instance. Tout Anchored (R-RBX-09).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local LootTableP0 = require(ReplicatedStorage.Shared.Declarations.LootTableP0)
local CarryConfigP0 = require(ReplicatedStorage.Shared.Declarations.CarryConfigP0)

local PreparationMap = {}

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

local function addPrompt(
	part: BasePart,
	name: string,
	actionText: string,
	objectText: string
): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = name
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = CarryConfigP0.promptHoldSeconds
	prompt.MaxActivationDistance = CarryConfigP0.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

-- Panneau flottant lisible (BillboardGui, fait toujours face à la caméra) qui nomme une station.
local function sign(model: Instance, text: string, pos: Vector3, color: Color3)
	local anchor = Build.part({
		Name = "Sign",
		Size = Vector3.new(0.6, 0.6, 0.6),
		CFrame = CFrame.new(pos),
		Color = color,
		Transparency = 1,
		CanCollide = false, -- ancre invisible : ne bloque jamais le joueur
	})
	anchor.Parent = model
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(240, 56)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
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

local function stampLoot(part: BasePart, id: string)
	local entry = LootTableP0[id]
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
end

local function loot(model: Instance, id: string, pos: Vector3, color: Color3)
	local part = Build.part({
		Name = "Loot_" .. id,
		Size = Vector3.new(1.6, 1.6, 1.6),
		CFrame = CFrame.new(pos),
		Color = color,
		Material = Enum.Material.Metal,
	})
	part.CanCollide = false
	stampLoot(part, id)
	addPrompt(part, "PickupPrompt", "Ramasser", id)
	part.Parent = model
end

function PreparationMap.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "Preparation"

	-- Sol du camp + périmètre.
	plate(
		model,
		"Floor",
		Vector3.new(0, -0.5, -10),
		Vector3.new(200, 1, 220),
		Color3.fromRGB(64, 66, 74)
	)
	plate(
		model,
		"CampZone",
		Vector3.new(0, 0.1, 6),
		Vector3.new(48, 0.2, 40),
		Color3.fromRGB(86, 150, 96)
	)

	-- Point de spawn (camp).
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CampSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.new(0, 1, 12)
	spawn.Color = Color3.fromRGB(96, 180, 104)
	spawn.Parent = model

	-- Dépôt + extraction (camp).
	local depositPad = plate(
		model,
		"DepositPad",
		Vector3.new(14, 0.4, 8),
		Vector3.new(6, 0.8, 6),
		Color3.fromRGB(240, 220, 80)
	)
	addPrompt(depositPad, "DepositPrompt", "Déposer (sécuriser)", "Dépôt")
	sign(model, "DÉPÔT", Vector3.new(14, 2, 8), Color3.fromRGB(240, 220, 80))

	local extractPad = plate(
		model,
		"ExtractPad",
		Vector3.new(-14, 0.4, 8),
		Vector3.new(6, 0.8, 6),
		Color3.fromRGB(80, 220, 120)
	)
	addPrompt(extractPad, "ExtractPrompt", "S'extraire", "Sortie")
	sign(model, "EXTRACTION", Vector3.new(-14, 2, 8), Color3.fromRGB(80, 220, 120))

	-- Bouton Danger (station de test : monte le Danger d'un cran sans attendre).
	local dangerBtn = plate(
		model,
		"DangerButton",
		Vector3.new(0, 0.6, 22),
		Vector3.new(4, 1.2, 4),
		Color3.fromRGB(200, 70, 60)
	)
	addPrompt(dangerBtn, "DangerButtonPrompt", "Monter le Danger +1", "Danger")
	sign(model, "DANGER (test)", Vector3.new(0, 2, 22), Color3.fromRGB(220, 90, 80))

	-- Station PORTAGE : la statue HEAVY (mécanique signature). Ramène-la au pad de dépôt.
	local statue = Build.part({
		Name = "Statue",
		Size = Vector3.new(3, 5, 3),
		CFrame = CFrame.new(0, 2.5, -26),
		Color = Color3.fromRGB(210, 190, 150),
		Material = Enum.Material.Sand,
	})
	stampLoot(statue, "statue")
	addPrompt(statue, "CarryPrompt", "Porter la statue", "Statue HEAVY")
	statue.Parent = model
	sign(model, "PORTAGE", Vector3.new(0, 5.5, -26), Color3.fromRGB(220, 200, 150))

	-- Station CHARGE : cubes de poids croissant (sentir les paliers de charge).
	loot(model, "coin", Vector3.new(-30, 1.5, -14), Color3.fromRGB(230, 200, 90))
	loot(model, "gem", Vector3.new(-30, 1.5, -18), Color3.fromRGB(120, 230, 200))
	loot(model, "vase", Vector3.new(-30, 1.5, -22), Color3.fromRGB(200, 130, 90))
	sign(model, "CHARGE", Vector3.new(-30, 3, -18), Color3.fromRGB(200, 210, 220))

	-- Station ESCALADE : échelle Truss native (montée/descente fiables) + plateforme haute.
	plate(
		model,
		"ClimbBase",
		Vector3.new(30, 0.2, -14),
		Vector3.new(16, 0.4, 16),
		Color3.fromRGB(110, 110, 120)
	)
	local ladder = Instance.new("TrussPart")
	ladder.Name = "ClimbLadder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, 22, 2)
	ladder.CFrame = CFrame.new(30, 11, -8)
	ladder.Color = Color3.fromRGB(150, 130, 90)
	ladder.Parent = model
	plate(
		model,
		"ClimbTop",
		Vector3.new(30, 22, -14),
		Vector3.new(16, 1, 12),
		Color3.fromRGB(120, 120, 130)
	)
	sign(model, "ESCALADE", Vector3.new(30, 24, -14), Color3.fromRGB(160, 200, 160))

	-- Station SPRINT : couloir long avec repères (sentir la vitesse ; Maj / L3).
	for i = 0, 5 do
		plate(
			model,
			"SprintMark",
			Vector3.new(-6, 0.25, 24 + i * 8),
			Vector3.new(10, 0.2, 1),
			Color3.fromRGB(180, 180, 60)
		)
	end
	sign(model, "SPRINT (Maj / L3)", Vector3.new(-6, 2.5, 24), Color3.fromRGB(220, 220, 120))

	-- Station ASCENSEUR : plateforme ancrée qui monte/descend (T-03), appelée par prompt.
	plate(
		model,
		"ElevatorBase",
		Vector3.new(-30, 0.2, -34),
		Vector3.new(14, 0.4, 14),
		Color3.fromRGB(100, 100, 112)
	)
	local car = plate(
		model,
		"ElevatorCar",
		Vector3.new(-30, 1, -34),
		Vector3.new(10, 1, 10),
		Color3.fromRGB(160, 160, 175)
	)
	car:SetAttribute("LowY", 1)
	car:SetAttribute("HighY", 22)
	addPrompt(car, "ElevatorPrompt", "Appeler / envoyer l'ascenseur", "Ascenseur")
	plate(
		model,
		"ElevatorTop",
		Vector3.new(-30, 22, -44),
		Vector3.new(14, 1, 12),
		Color3.fromRGB(120, 120, 132)
	)
	sign(model, "ASCENSEUR", Vector3.new(-30, 3, -34), Color3.fromRGB(170, 190, 210))

	-- Panneau de bienvenue.
	sign(
		model,
		"PREPARATION — entraîne-toi, puis lance l'expédition",
		Vector3.new(0, 4, 12),
		Color3.fromRGB(235, 220, 170)
	)

	model.Parent = parent
	return model
end

return PreparationMap
