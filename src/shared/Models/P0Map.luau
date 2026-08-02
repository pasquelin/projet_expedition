--!strict
-- PROJET EXPEDITION — Carte greybox P0 (Spec 2 §54.1), construite par code (blockout jouable).
-- Laide et fonctionnelle, assumée (§54.1). Une grande dalle -> marche garantie, murs de périmètre.
-- Code RUNTIME : require par instance. Les vraies salles/verticalité viendront ; ici, un blockout plat.
local Build = require(script.Parent.Build)

local SLATE = Enum.Material.Slate

local P0Map = {}

local function plate(model: Instance, name: string, pos: Vector3, size: Vector3, color: Color3)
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

	-- Pad de dépôt (camp) — jaune (R-GD-40).
	plate(
		model,
		"DepositPad",
		Vector3.new(14, 0.4, 0),
		Vector3.new(6, 0.8, 6),
		Color3.fromRGB(240, 220, 80)
	)

	-- Objet HEAVY : la statue (mécanique signature §57), bloc distinct dans la salle au trésor.
	local statue = Build.part({
		Name = "Statue",
		Size = Vector3.new(4, 8, 4),
		CFrame = CFrame.new(42, 4, -95),
		Color = Color3.fromRGB(210, 190, 150),
		Material = Enum.Material.Sand,
	})
	statue.Parent = model

	-- Relique (sanctuaire) — la décision « repartir la chercher ? ».
	local relic = Build.part({
		Name = "Relic",
		Size = Vector3.new(2, 3, 2),
		CFrame = CFrame.new(0, 2.5, -170),
		Color = Color3.fromRGB(240, 200, 60),
		Material = Enum.Material.Neon,
	})
	relic.Parent = model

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
