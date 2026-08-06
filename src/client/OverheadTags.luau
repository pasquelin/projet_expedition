--!strict
-- PROJET EXPEDITION — OverheadTags : étiquette de tête des AUTRES joueurs (CORE §2.3) — NOM + RÔLE choisi +
-- BARRE DE VIE, REGROUPÉS dans UN SEUL billboard au-dessus d'eux, JAMAIS au-dessus du mien (ne pas gêner ma
-- vue). Le nametag NATIF est désactivé (DisplayDistanceType=None) pour éviter un 2ᵉ billboard qui « dérive »
-- de nous selon la caméra. Rôle = Net "PlayerRole" ; Vie = Net "Health" (Vie LOGIQUE diffusée par DamageService
-- — la Vie moteur reste pleine). 100 % event-driven, aucun polling. Couleurs = Config. Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)

local OverheadTags = {}

local UI = Config.Ui
local c3 = UiTemplate.color3
local MAX_HP = Config.Health.maxHealth
local HEALTH_HIGH = c3(UI.HEALTH_HIGH)
local HEALTH_LOW = c3(UI.HEALTH_LOW)

local localPlayer = Players.LocalPlayer
local roleOf: { [number]: string } = {} -- userId -> rôle ("" = aucun)
local healthOf: { [number]: number } = {} -- userId -> Vie logique (dernière diffusée)
local roleLabelOf: { [Player]: TextLabel } = {}
local healthFillOf: { [Player]: Frame } = {}
local healthBarOf: { [Player]: Frame } = {} -- fond de la barre de vie -> togglé par la phase
-- La BARRE DE VIE est une info de JEU : visible en EXPEDITION seulement (jamais dans le hub ni en prépa,
-- où seul le RÔLE compte). Phase courante suivie via le remote MatchPhase.
local phase = GamePhase.LOBBY

local function roleText(role: string): string
	local label = Config.Roles.LABEL[role]
	return if role ~= "" and label then Loc.get(label) else ""
end

local function applyHealth(fill: Frame, hp: number)
	local ratio = math.clamp(hp / MAX_HP, 0, 1)
	fill.Size = UDim2.fromScale(ratio, 1)
	fill.BackgroundColor3 = HEALTH_LOW:Lerp(HEALTH_HIGH, ratio)
	fill.Visible = ratio > 0
end

-- Construit l'étiquette d'un AUTRE joueur (rôle + vie). Yield (WaitForChild) -> lancé en task.spawn.
local function build(player: Player, character: Model)
	task.spawn(function()
		local head = character:WaitForChild("Head", 5)
		if not (head and head:IsA("BasePart")) then
			return
		end

		-- ⛔ Masque le nametag NATIF (nom + vie moteur) : sinon il flotte dans un billboard SÉPARÉ du nôtre et
		-- « dérive » selon la caméra. On regroupe TOUT (nom + rôle + vie) dans NOTRE seul BillboardGui (local à
		-- ce client). Idempotent : re-posé à chaque (re)spawn via build().
		local humanoid = character:FindFirstChildWhichIsA("Humanoid")
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end

		local bb = Instance.new("BillboardGui")
		bb.Name = "OverheadTag"
		bb.Adornee = head
		bb.AlwaysOnTop = true
		bb.Size = UDim2.fromOffset(200, 66) -- NOM + RÔLE + barre de vie empilés dans UN SEUL billboard (groupés)
		bb.StudsOffset = Vector3.new(0, 2.9, 0)
		bb.MaxDistance = 120 -- se masque au loin (perf + lisibilité)
		bb.Parent = head

		-- NOM du joueur (remplace le nametag natif désactivé) : en HAUT, regroupé avec le rôle.
		local nameLabel = Theme.label({ text = player.DisplayName, maxSize = 18 })
		nameLabel.Name = "PlayerName"
		nameLabel.AnchorPoint = Vector2.new(0.5, 0)
		nameLabel.Position = UDim2.fromScale(0.5, 0)
		nameLabel.Size = UDim2.fromScale(1, 0.34)
		nameLabel.TextStrokeTransparency = 0.4
		nameLabel.Parent = bb

		-- RÔLE sous le nom (clé dynamique : rôle + couleur changent ensemble, rôle vide possible). Boilerplate via
		-- Theme.label ; la mise à jour reste gérée par le handler PlayerRole (pas de suivi de clé auto ici).
		local roleLabel = Theme.label({
			text = roleText(roleOf[player.UserId] or ""),
			color = UiTemplate.roleColor(roleOf[player.UserId] or ""),
			maxSize = 20,
		})
		roleLabel.Name = "Role"
		roleLabel.AnchorPoint = Vector2.new(0.5, 0)
		roleLabel.Position = UDim2.fromScale(0.5, 0.34)
		roleLabel.Size = UDim2.fromScale(1, 0.34)
		roleLabel.TextStrokeTransparency = 0.4
		roleLabel.Parent = bb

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
		barBg.Visible = phase == GamePhase.EXPEDITION -- vie affichée en EXPEDITION seulement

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

		applyHealth(fill, healthOf[player.UserId] or MAX_HP)
		roleLabelOf[player] = roleLabel
		healthFillOf[player] = fill
		healthBarOf[player] = barBg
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
			healthFillOf[player] = nil
			healthBarOf[player] = nil
		end)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(function(player: Player)
		roleOf[player.UserId] = nil
		healthOf[player.UserId] = nil
		roleLabelOf[player] = nil
		healthFillOf[player] = nil
		healthBarOf[player] = nil
	end)

	Net.event("PlayerRole").OnClientEvent:Connect(function(p: { userId: number, role: string })
		roleOf[p.userId] = p.role
		for player, label in roleLabelOf do
			if player.UserId == p.userId then
				label.Text = roleText(p.role)
				label.TextColor3 = UiTemplate.roleColor(p.role)
			end
		end
	end)

	-- Vie LOGIQUE diffusée : mémoriser + rafraîchir la barre du joueur concerné (jamais la mienne — pas de tag).
	Net.event("Health").OnClientEvent:Connect(function(p: { userId: number, hp: number })
		healthOf[p.userId] = p.hp
		for player, fill in healthFillOf do
			if player.UserId == p.userId then
				applyHealth(fill, p.hp)
			end
		end
	end)

	-- Phase : la barre de vie n'apparaît qu'en EXPEDITION (pas dans le hub ni en préparation).
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		local inExpedition = p.phase == GamePhase.EXPEDITION
		for _, barBg in healthBarOf do
			barBg.Visible = inExpedition
		end
	end)
end

return OverheadTags
