--!strict
-- PROJET EXPEDITION — HubPortals : rend les portails du Hub FONCTIONNELS, sans rien détruire (le VISUEL —
-- déco, couleurs, titre, sous-titre Rebirths masqué — est baké dans l'asset, R-RBX-15). Le paramètre vit
-- sur le Model nommé `Portal` (le prefab `Assets.Models.Portal`), en ATTRIBUT :
--   `Destination` (string, OBLIGATOIRE) = carte où il emmène (ex. "Map08", "Entrainement") ;
--   `PortalColor` (Color3, optionnel)   = couleur de l'effet (défaut : couleur de la carte, MapCatalog).
-- Pour CHAQUE Model `Portal` du Hub portant l'attribut `Destination`, on ajoute UNIQUEMENT le comportement :
-- marcher sur son `Ground` → effet de particules → ENTRÉE DANS LE SAS de préparation (PrepFlow, P-01), qui
-- retient la destination et emmène le joueur d'abord dans la map `Preparation`. Ajouter un portail = déposer
-- le prefab `Portal` + poser `Destination` (aucun code à toucher). Autorité serveur (R-GD-19). Require instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
local StepTrigger = require(script.Parent.StepTrigger)
local PortalScan = require(script.Parent.PortalScan)
local HubGateway = require(script.Parent.HubGateway)

local HubPortals = {}

local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)
local EFFECT_LEAD = 0.35 -- s : laisse l'effet démarrer avant l'entrée dans le sas

-- Couleur d'effet par défaut d'une carte (depuis MapCatalog), sinon blanc.
local function colorFor(dest: string): Color3
	local e = MapCatalog.byInternal(dest)
	if e then
		return Color3.fromRGB(e.color[1], e.color[2], e.color[3])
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

-- Marcher sur le Ground → (cooldown, StepTrigger) effet + ENTRÉE DANS LE SAS vers `dest` (PrepFlow).
local function wireTouch(ground: BasePart, dest: string, color: Color3)
	StepTrigger.on(ground, RETRIGGER_COOLDOWN, function(player: Player)
		playEffect(ground, color)
		task.wait(EFFECT_LEAD)
		-- Brique 3 : la porte d'entrée décide (solo/référent/rejoindre/popup). En LOCAL, revient à PrepFlow.enter.
		HubGateway.enterPortal(player, dest)
	end)
end

-- Câble tout Model du Hub portant l'attribut `Portal`. À appeler après le montage de Workspace.Maps.
function HubPortals.setup()
	local maps = Workspace:WaitForChild("Maps")
	local hub = maps:FindFirstChild(Config.Hub.MAP)
	if not hub then
		warn("[HubPortals] Carte '" .. Config.Hub.MAP .. "' introuvable dans Workspace.Maps.")
		return
	end
	local count = PortalScan.each(hub, function(ground: BasePart, dest: string, model: Instance)
		local color = model:GetAttribute("PortalColor")
		if typeof(color) ~= "Color3" then
			color = colorFor(dest)
		end
		wireTouch(ground, dest, color :: Color3)
	end)
	print("[HubPortals] " .. count .. " Model 'Portal' câblé(s) via l'attribut 'Destination'.")
end

return HubPortals
