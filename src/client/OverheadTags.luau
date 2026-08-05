--!strict
-- PROJET EXPEDITION — OverheadTags : étiquette de tête des AUTRES joueurs (CORE §2.3) — RÔLE choisi + BARRE
-- DE VIE, au-dessus de leur personnage, JAMAIS au-dessus du mien (ne pas gêner ma vue). Le rôle vient de la
-- diffusion Net "PlayerRole" ; la vie se lit sur Humanoid.Health (RÉPLIQUÉ à tous les clients -> ZÉRO trafic
-- réseau) via l'event HealthChanged. 100 % event-driven, aucun polling par frame (perf). Couleurs = Config.
-- Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)

local OverheadTags = {}

local UI = Config.Ui
local c3 = UiTemplate.color3
local localPlayer = Players.LocalPlayer
local roleOf: { [number]: string } = {} -- userId -> rôle ("" = aucun)
local roleLabelOf: { [Player]: TextLabel } = {} -- rafraîchi quand le rôle change (PlayerRole)

local function accentFor(role: string): Color3
	local rgb = Config.Roles.RGB[role]
	return if rgb then c3(rgb) else c3(UI.TEXT_NEUTRAL)
end

local function roleText(role: string): string
	local label = Config.Roles.LABEL[role]
	return if role ~= "" and label then label else ""
end

-- Construit l'étiquette de tête d'un AUTRE joueur (rôle + vie). Yield (WaitForChild) -> lancé en task.spawn.
local function build(player: Player, character: Model)
	task.spawn(function()
		local head = character:WaitForChild("Head", 5)
		local humanoid = character:WaitForChild("Humanoid", 5)
		if not (head and head:IsA("BasePart") and humanoid and humanoid:IsA("Humanoid")) then
			return
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "OverheadTag"
		bb.Adornee = head
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(190, 52)
		bb.StudsOffset = Vector3.new(0, 2.6, 0)
		bb.MaxDistance = 120 -- se masque au loin (perf + lisibilité)
		bb.Parent = head

		local roleLabel = Instance.new("TextLabel")
		roleLabel.Name = "Role"
		roleLabel.BackgroundTransparency = 1
		roleLabel.Size = UDim2.fromScale(1, 0.55)
		roleLabel.Text = roleText(roleOf[player.UserId] or "")
		roleLabel.TextColor3 = accentFor(roleOf[player.UserId] or "")
		roleLabel.TextScaled = true
		roleLabel.Font = Enum.Font.GothamBold
		roleLabel.TextStrokeTransparency = 0.4
		roleLabel.Parent = bb
		local rMax = Instance.new("UITextSizeConstraint")
		rMax.MaxTextSize = 20
		rMax.Parent = roleLabel

		local barBg = Instance.new("Frame")
		barBg.Name = "HealthBg"
		barBg.AnchorPoint = Vector2.new(0.5, 1)
		barBg.Position = UDim2.fromScale(0.5, 1)
		barBg.Size = UDim2.fromScale(0.8, 0.28)
		barBg.BackgroundColor3 = c3(UI.BAR_BG)
		barBg.BackgroundTransparency = 0.25
		barBg.BorderSizePixel = 0
		barBg.Parent = bb
		local bgCorner = Instance.new("UICorner")
		bgCorner.CornerRadius = UDim.new(1, 0)
		bgCorner.Parent = barBg

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.AnchorPoint = Vector2.new(0, 0.5)
		fill.Position = UDim2.fromScale(0, 0.5)
		fill.Size = UDim2.fromScale(1, 1)
		fill.BorderSizePixel = 0
		fill.Parent = barBg
		local fillCorner = Instance.new("UICorner")
		fillCorner.CornerRadius = UDim.new(1, 0)
		fillCorner.Parent = fill

		local healthLow, healthHigh = c3(UI.HEALTH_LOW), c3(UI.HEALTH_HIGH)
		local function refreshHealth()
			local max = humanoid.MaxHealth
			local ratio = if max > 0 then math.clamp(humanoid.Health / max, 0, 1) else 0
			fill.Size = UDim2.fromScale(ratio, 1)
			fill.BackgroundColor3 = healthLow:Lerp(healthHigh, ratio)
			fill.Visible = ratio > 0
		end
		refreshHealth()
		humanoid.HealthChanged:Connect(refreshHealth)

		roleLabelOf[player] = roleLabel
	end)
end

function OverheadTags.init()
	local function hook(player: Player)
		if player == localPlayer then
			return -- jamais au-dessus de MOI
		end
		player.CharacterAdded:Connect(function(char)
			build(player, char)
		end)
		if player.Character then
			build(player, player.Character)
		end
		player.CharacterRemoving:Connect(function()
			roleLabelOf[player] = nil -- le BillboardGui meurt avec le personnage (parenté à Head)
		end)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(player: Player)
		roleOf[player.UserId] = nil
		roleLabelOf[player] = nil
	end)

	Net.event("PlayerRole").OnClientEvent:Connect(function(p: { userId: number, role: string })
		roleOf[p.userId] = p.role
		for player, label in roleLabelOf do
			if player.UserId == p.userId then
				label.Text = roleText(p.role)
				label.TextColor3 = accentFor(p.role)
			end
		end
	end)
end

return OverheadTags
