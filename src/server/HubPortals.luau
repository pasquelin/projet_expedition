--!strict
-- PROJET EXPEDITION — HubPortals : rend fonctionnels les PORTAILS DU PACK dans le Hub, SANS rien détruire
-- (leur déco et leurs couleurs thématiques restent intactes — R-RBX-15 : le visuel reste dans l'asset).
-- Pour chaque carte de `MapCatalog` ayant un `hubModel`, on trouve le modèle-portail correspondant dans le
-- Hub et on ajoute UNIQUEMENT du comportement : marcher sur son `Ground` → effet de particules → téléport
-- (PortalService) ; un label de thème au-dessus ; et on masque le texte « Rebirths » du pack (hors-thème).
-- Les cartes sans `hubModel` (pas de portail dans le pack) sont signalées, à traiter plus tard.
-- Autorité serveur (R-GD-19). Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
local PortalService = require(script.Parent.PortalService)

local HubPortals = {}

local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)
local EFFECT_LEAD = 0.35 -- s : laisse l'effet démarrer avant le téléport

-- Masque le texte « Rebirths » du pack (hors-thème) sans supprimer la géométrie.
local function hidePackText(model: Instance)
	local text = model:FindFirstChild("Text", true)
	if not text then
		return
	end
	for _, g in ipairs(text:GetDescendants()) do
		if g:IsA("BillboardGui") or g:IsA("SurfaceGui") then
			g.Enabled = false
		end
	end
end

-- Label flottant du thème au-dessus du portail (ancré sur le Ground, haut).
local function addLabel(ground: BasePart, text: string)
	if ground:FindFirstChild("PortalThemeLabel") then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PortalThemeLabel"
	billboard.Size = UDim2.fromOffset(240, 56)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 16, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = text
	label.Parent = billboard
	billboard.Parent = ground
end

-- Bouffée de particules à la couleur de la zone, sur le Ground.
local function playEffect(ground: BasePart, color: Color3)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(9, 16)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(1.6)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = ground
	emitter:Emit(55)
	Debris:AddItem(emitter, 2)
end

-- Marcher sur le Ground → (cooldown) effet + téléport vers `dest`.
local function wireTouch(ground: BasePart, dest: string, color: Color3)
	local cooling: { [Player]: boolean } = {}
	ground.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or cooling[player] then
			return
		end
		cooling[player] = true
		task.delay(RETRIGGER_COOLDOWN, function()
			cooling[player] = nil
		end)
		playEffect(ground, color)
		task.wait(EFFECT_LEAD)
		PortalService.teleport(player, dest)
	end)
end

-- Câble les portails du pack pour chaque carte du catalogue qui en a un. À appeler après le montage.
function HubPortals.setup()
	local maps = Workspace:WaitForChild("Maps")
	local hub = maps:FindFirstChild("Hub")
	if not hub then
		warn("[HubPortals] Carte 'Hub' introuvable dans Workspace.Maps.")
		return
	end
	for _, entry in ipairs(MapCatalog) do
		if not entry.hubModel then
			warn(
				"[HubPortals] "
					.. entry.internal
					.. " ("
					.. entry.theme
					.. ") : pas de portail dans le Hub — à ajouter."
			)
			continue
		end
		local model = hub:FindFirstChild(entry.hubModel)
		local ground = model and model:FindFirstChild("Ground", true)
		if model and ground and ground:IsA("BasePart") then
			local color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
			hidePackText(model)
			addLabel(ground, entry.theme)
			wireTouch(ground, entry.internal, color)
		else
			warn(
				"[HubPortals] portail '"
					.. entry.hubModel
					.. "' (ou son Ground) introuvable pour "
					.. entry.internal
			)
		end
	end
end

return HubPortals
