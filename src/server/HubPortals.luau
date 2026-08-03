--!strict
-- PROJET EXPEDITION — HubPortals : rend les portails du Hub FONCTIONNELS, sans rien détruire (le VISUEL —
-- déco, couleurs, titre, sous-titre Rebirths masqué — est baké dans l'asset, R-RBX-15). Le paramètre vit
-- sur le Model du portail, en ATTRIBUT :
--   `Portal`      (string, OBLIGATOIRE) = carte de destination (ex. "Map08", "Entrainement") ;
--   `PortalColor` (Color3, optionnel)   = couleur de l'effet (défaut : couleur de la carte, MapCatalog).
-- Pour CHAQUE Model du Hub portant l'attribut `Portal`, on ajoute UNIQUEMENT le comportement : marcher sur
-- son `Ground` → effet de particules → téléport (PortalService). Ajouter un portail = poser l'attribut
-- `Portal` sur un Model (aucun code à toucher). Autorité serveur (R-GD-19). Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
local PortalService = require(script.Parent.PortalService)

local HubPortals = {}

local ATTR = "Portal" -- attribut de destination (le contrat de paramétrage)
local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)
local EFFECT_LEAD = 0.35 -- s : laisse l'effet démarrer avant le téléport

-- Couleur d'effet par défaut d'une carte (depuis MapCatalog), sinon blanc.
local function colorFor(dest: string): Color3
	for _, e in ipairs(MapCatalog) do
		if e.internal == dest then
			return Color3.fromRGB(e.color[1], e.color[2], e.color[3])
		end
	end
	return Color3.new(1, 1, 1)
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

-- Câble tout Model du Hub portant l'attribut `Portal`. À appeler après le montage de Workspace.Maps.
function HubPortals.setup()
	local maps = Workspace:WaitForChild("Maps")
	local hub = maps:FindFirstChild("Hub")
	if not hub then
		warn("[HubPortals] Carte 'Hub' introuvable dans Workspace.Maps.")
		return
	end
	local count = 0
	for _, model in ipairs(hub:GetChildren()) do
		if not model:IsA("Model") then
			continue
		end
		local dest = model:GetAttribute(ATTR)
		if typeof(dest) ~= "string" or dest == "" then
			continue
		end
		local ground = model:FindFirstChild("Ground", true)
		if not (ground and ground:IsA("BasePart")) then
			warn(
				"[HubPortals] portail '"
					.. model.Name
					.. "' (Portal="
					.. dest
					.. ") sans 'Ground' — ignoré."
			)
			continue
		end
		local color = model:GetAttribute("PortalColor")
		if typeof(color) ~= "Color3" then
			color = colorFor(dest)
		end
		wireTouch(ground, dest, color :: Color3)
		count += 1
	end
	print("[HubPortals] " .. count .. " portail(s) câblé(s) via l'attribut 'Portal'.")
end

return HubPortals
