--!strict
-- PROJET EXPEDITION — Carte greybox P0 (Spec 2 §54.1), construite par code (blockout jouable).
-- Laide et fonctionnelle, assumée (§54.1). Dalle plate -> marche garantie, murs de périmètre.
-- Couture S2-03 : le runtime lie des INSTANCES NOMMÉES (prompts + attributs data-driven), jamais des
-- positions brutes. Les prompts portent des noms stables ("CarryPrompt", "PickupPrompt"...) ; les
-- objets portent leurs données de LootTableP0 en attributs (class/weight/value). Code RUNTIME.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local LootTableP0 = require(ReplicatedStorage.Shared.Declarations.LootTableP0)
local CarryConfigP0 = require(ReplicatedStorage.Shared.Declarations.CarryConfigP0)

local SLATE = Enum.Material.Slate

local P0Map = {}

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
		Material = SLATE,
	})
	p.Parent = model
	return p
end

local function wall(model: Instance, pos: Vector3, size: Vector3)
	plate(model, "Wall", pos, size, Color3.fromRGB(90, 90, 100))
end

-- Seam d'interaction : un ProximityPrompt nommé (le runtime dispatche par Name). Clavier + manette natifs.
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

-- Stampe les données data-driven de LootTableP0 sur une part (la logique lit ces attributs, R-GD-07/14).
local function stampLoot(part: BasePart, id: string)
	local entry = LootTableP0[id]
	part:SetAttribute("LootId", id)
	part:SetAttribute("LootClass", entry.class)
	part:SetAttribute("LootWeight", entry.weight)
	part:SetAttribute("LootValue", entry.value)
end

-- Butin léger ramassable (sac). Petit cube coloré + PickupPrompt + attributs.
local function loot(model: Instance, id: string, pos: Vector3, color: Color3)
	local part = Build.part({
		Name = "Loot_" .. id,
		Size = Vector3.new(1.5, 1.5, 1.5),
		CFrame = CFrame.new(pos),
		Color = color,
		Material = Enum.Material.Metal,
	})
	part.CanCollide = false -- décor ramassable, ne bloque pas (R-EN-46)
	stampLoot(part, id)
	addPrompt(part, "PickupPrompt", "Ramasser", id)
	part.Parent = model
end

function P0Map.build(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "P0Map"

	-- Grande dalle de base : de z=+20 (camp) à z=-220 (sanctuaire). Marche garantie, aucun trou.
	plate(
		model,
		"Floor",
		Vector3.new(0, -0.5, -100),
		Vector3.new(140, 1, 260),
		Color3.fromRGB(70, 70, 78)
	)

	-- Murs de périmètre (empêchent de tomber).
	wall(model, Vector3.new(0, 5, 30), Vector3.new(140, 10, 1))
	wall(model, Vector3.new(0, 5, -230), Vector3.new(140, 10, 1))
	wall(model, Vector3.new(70, 5, -100), Vector3.new(1, 10, 260))
	wall(model, Vector3.new(-70, 5, -100), Vector3.new(1, 10, 260))

	-- Zones (plaques colorées) — repères visuels du §54.1.
	plate(
		model,
		"CampZone",
		Vector3.new(0, 0.15, 0),
		Vector3.new(40, 0.3, 36),
		Color3.fromRGB(90, 180, 90)
	)
	plate(
		model,
		"HubZone",
		Vector3.new(0, 0.15, -55),
		Vector3.new(34, 0.3, 30),
		Color3.fromRGB(80, 120, 200)
	)
	plate(
		model,
		"WaterZone",
		Vector3.new(-42, 0.15, -95),
		Vector3.new(34, 0.3, 30),
		Color3.fromRGB(60, 160, 200)
	)
	plate(
		model,
		"ElevatorZone",
		Vector3.new(0, 0.15, -95),
		Vector3.new(30, 0.3, 30),
		Color3.fromRGB(140, 140, 150)
	)
	plate(
		model,
		"TreasureZone",
		Vector3.new(42, 0.15, -95),
		Vector3.new(34, 0.3, 30),
		Color3.fromRGB(200, 170, 110)
	)
	plate(
		model,
		"SanctuaryZone",
		Vector3.new(0, 0.15, -170),
		Vector3.new(40, 0.3, 34),
		Color3.fromRGB(150, 100, 190)
	)

	-- Pad de dépôt (camp) — jaune (R-GD-40). Seam : DepositPrompt.
	local depositPad = plate(
		model,
		"DepositPad",
		Vector3.new(14, 0.4, 0),
		Vector3.new(6, 0.8, 6),
		Color3.fromRGB(240, 220, 80)
	)
	addPrompt(depositPad, "DepositPrompt", "Déposer (sécuriser)", "Camp")

	-- Borne d'extraction (camp) — verte (R-GD-45). Seam : ExtractPrompt.
	local extractPad = plate(
		model,
		"ExtractPad",
		Vector3.new(-14, 0.4, 0),
		Vector3.new(6, 0.8, 6),
		Color3.fromRGB(80, 220, 120)
	)
	addPrompt(extractPad, "ExtractPrompt", "S'extraire", "Sortie")

	-- Objet HEAVY : la statue (mécanique signature §57, R-GD-73). Seam : CarryPrompt + attributs.
	local statue = Build.part({
		Name = "Statue",
		Size = Vector3.new(4, 8, 4),
		CFrame = CFrame.new(42, 4, -95),
		Color = Color3.fromRGB(210, 190, 150),
		Material = Enum.Material.Sand,
	})
	stampLoot(statue, "statue")
	addPrompt(statue, "CarryPrompt", "Porter la statue", "Statue HEAVY")
	statue.Parent = model

	-- Relique (sanctuaire) — la décision « repartir la chercher ? ». Seam : PickupPrompt + attributs.
	local relic = Build.part({
		Name = "Relic",
		Size = Vector3.new(2, 3, 2),
		CFrame = CFrame.new(0, 2.5, -170),
		Color = Color3.fromRGB(240, 200, 60),
		Material = Enum.Material.Neon,
	})
	stampLoot(relic, "relic")
	addPrompt(relic, "PickupPrompt", "Prendre la relique", "Relique")
	relic.Parent = model

	-- Butin léger disséminé (charge + logistique du retour, Q2). Poids -> paliers de charge.
	loot(model, "coin", Vector3.new(-8, 1.5, -55), Color3.fromRGB(230, 200, 90))
	loot(model, "coin", Vector3.new(8, 1.5, -55), Color3.fromRGB(230, 200, 90))
	loot(model, "gem", Vector3.new(0, 1.5, -95), Color3.fromRGB(120, 230, 200))
	loot(model, "vase", Vector3.new(48, 1.5, -100), Color3.fromRGB(200, 130, 90))
	loot(model, "gem", Vector3.new(-48, 1.5, -95), Color3.fromRGB(120, 230, 200))

	-- Point de spawn dans le camp.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CampSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(0, 1, 8)
	spawn.Color = Color3.fromRGB(90, 180, 90)
	spawn.Parent = model

	model.Parent = parent
	return model
end

return P0Map
