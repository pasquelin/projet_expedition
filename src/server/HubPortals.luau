--!strict
-- PROJET EXPEDITION — HubPortals : place les PORTAILS de navigation dans le Hub à partir d'UN prefab
-- unique (`Assets.Models.Portal`, couture R-RBX-15) — un portail par carte de `MapCatalog`. Chaque portail
-- est PARAMÉTRÉ : `Dest` (carte cible) + `Color` (teinte). Position : à l'emplacement du modèle-portail du
-- pack (réutilise son placement) quand il existe, sinon en rang près du spawn. Comportement : marcher sur
-- le `Ground` → effet de particules → téléport (PortalService). Le modèle-portail décoratif du pack (tous
-- différents) est REMPLACÉ par notre prefab consistant. Autorité serveur (R-GD-19). Runtime : require instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)
local PortalService = require(script.Parent.PortalService)

local HubPortals = {}

local RETRIGGER_COOLDOWN = 2 -- s : évite un re-déclenchement immédiat (arrivée / rebond)
local EFFECT_LEAD = 0.35 -- s : laisse l'effet démarrer avant le téléport

-- Teinte le portail (anneau) : les meshes `Portal_*` deviennent Neon coloré ; le `Ground` reste tel quel.
local function tint(portal: Model, color: Color3)
	for _, p in ipairs(portal:GetDescendants()) do
		if p:IsA("BasePart") and p.Name ~= "Ground" then
			p.Color = color
			p.Material = Enum.Material.Neon
		end
	end
end

-- Label flottant du thème au-dessus du portail.
local function addLabel(portal: Model, text: string)
	local anchor = portal.PrimaryPart or portal:FindFirstChild("Ground") :: BasePart?
	if not anchor then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PortalLabel"
	billboard.Size = UDim2.fromOffset(220, 52)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	billboard.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.35
	label.Text = text
	label.Parent = billboard
	billboard.Parent = anchor
end

-- Effet à l'arrivée sur le portail : bouffée de particules à la couleur du portail.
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

-- Touch du Ground → (cooldown) effet + téléport vers `dest`.
local function wireTouch(portal: Model, dest: string, color: Color3)
	local ground = portal:FindFirstChild("Ground")
	if not (ground and ground:IsA("BasePart")) then
		return
	end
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

-- Place et câble tous les portails. À appeler une fois, après le montage de Workspace.Maps.
function HubPortals.setup()
	local maps = Workspace:WaitForChild("Maps")
	local hub = maps:FindFirstChild("Hub")
	local prefab = ReplicatedStorage.Assets.Models:FindFirstChild("Portal")
	if not (hub and prefab and prefab:IsA("Model")) then
		warn("[HubPortals] Hub ou prefab Assets.Models.Portal introuvable.")
		return
	end
	local hubSpawn = hub:FindFirstChildWhichIsA("SpawnLocation", true)
	local injected = 0

	for _, entry in ipairs(MapCatalog) do
		-- Position : le Ground du portail du pack (aligne les sols), sinon son pivot, sinon rang près du spawn.
		local cf: CFrame? = nil
		local packModel = entry.hubModel and hub:FindFirstChild(entry.hubModel)
		if packModel then
			local packGround = packModel:FindFirstChild("Ground", true)
			cf = (packGround and packGround:IsA("BasePart") and packGround.CFrame)
				or (packModel:IsA("Model") and packModel:GetPivot())
				or nil
			packModel:Destroy() -- remplacé par notre prefab consistant (les portails du pack diffèrent tous)
		elseif hubSpawn then
			cf = hubSpawn.CFrame * CFrame.new((injected - 1.5) * 14, 0, -22)
			injected += 1
		end
		if not cf then
			continue
		end

		local color = Color3.fromRGB(entry.color[1], entry.color[2], entry.color[3])
		local portal = (prefab :: Model):Clone()
		portal.Name = "Portal_" .. entry.internal
		portal.Parent = hub
		portal:PivotTo(cf)
		portal:SetAttribute("Dest", entry.internal) -- paramètre : destination
		portal:SetAttribute("Color", color) -- paramètre : couleur (override éditable en Studio)
		tint(portal, color)
		addLabel(portal, entry.theme)
		wireTouch(portal, entry.internal, color)
	end
end

return HubPortals
