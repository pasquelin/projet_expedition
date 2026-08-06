--!strict
-- PROJET EXPEDITION — LoadingScreen (client) : couvre l'attente « dans le ciel » au démarrage. Le serveur
-- retient l'apparition du personnage (CharacterAutoLoads=false) le temps de câbler cartes + services, puis
-- fait `LoadCharacter` EN DERNIER (Main.server) : la présence du personnage EST donc le signal « tout est
-- prêt ». On affiche un voile plein écran DÈS le chargement du script (avant tout personnage), puis on le
-- retire en fondu quand le personnage jouable arrive. Purement visuel/local — aucune autorité.
-- ⚠️ Exception assumée à R-RBX-15 (visuel en asset) : ce voile doit s'afficher AVANT tout, y compris si
-- `ReplicatedStorage.Assets.UI` n'est pas encore importé/streamé — donc construit en code (comme EndScreen,
-- mais pour robustesse, pas pour dynamisme). Runtime : require par instance.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)

local player = Players.LocalPlayer

local LoadingScreen = {}

-- États du sous-titre précalculés (aucune allocation en boucle). Base localisée (Loc) + « … » animés.
local LOADING = Loc.get("loading_dots")
local DOT_FRAMES = { LOADING, LOADING .. ".", LOADING .. "..", LOADING .. "..." }
local DOT_PERIOD = 0.4 -- cadence des « … »
local FADE_TIME = 0.6
local MAX_WAIT = 12 -- filet de sécurité : on retire le voile au plus tard après ce délai, même si le
-- signal « personnage prêt » n'arrive pas (spawn lent, désync) — mieux vaut révéler le jeu que rester bloqué

-- Construit l'overlay (voile plein écran + titre + sous-titre) et le parente dans PlayerGui.
-- ResetOnSpawn=false : survit au spawn.
local function build(): (ScreenGui, Frame, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingScreen"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1000 -- au-dessus du HUD
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local veil = Instance.new("Frame")
	veil.Name = "Veil"
	veil.Size = UDim2.fromScale(1, 1)
	veil.BackgroundColor3 = Color3.fromRGB(10, 12, 16)
	veil.BorderSizePixel = 0
	veil.Parent = gui

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.46)
	title.Size = UDim2.fromScale(0.8, 0.14)
	title.BackgroundTransparency = 1
	title.Font = Theme.FONT_TITLE
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(240, 240, 245)
	title.Text = Loc.get("loading_title")
	title.Parent = veil

	local sub = Instance.new("TextLabel")
	sub.Name = "Subtitle"
	sub.AnchorPoint = Vector2.new(0.5, 0.5)
	sub.Position = UDim2.fromScale(0.5, 0.58)
	sub.Size = UDim2.fromScale(0.5, 0.06)
	sub.BackgroundTransparency = 1
	sub.Font = Theme.FONT_BODY
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(150, 160, 175)
	sub.Text = DOT_FRAMES[1]
	sub.Parent = veil

	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, veil, sub
end

-- Retire l'overlay en fondu (voile + tous ses labels), puis le détruit.
local function fadeOut(gui: ScreenGui, veil: Frame)
	local fade = TweenService:Create(
		veil,
		TweenInfo.new(FADE_TIME, Enum.EasingStyle.Quad),
		{ BackgroundTransparency = 1 }
	)
	for _, lbl in ipairs(veil:GetChildren()) do
		if lbl:IsA("TextLabel") then
			TweenService:Create(lbl, TweenInfo.new(FADE_TIME), { TextTransparency = 1 }):Play()
		end
	end
	fade.Completed:Connect(function()
		gui:Destroy()
	end)
	fade:Play()
end

function LoadingScreen.init()
	local gui, veil, sub = build()

	-- Retrait unique : que le déclencheur soit « personnage prêt » ou le timeout, on ne fond qu'une fois.
	local dismissed = false
	local function dismiss()
		if dismissed then
			return
		end
		dismissed = true
		fadeOut(gui, veil)
	end

	-- « … » animés tant que le voile est présent.
	task.spawn(function()
		local i = 1
		while not dismissed do
			task.wait(DOT_PERIOD)
			i = (i % #DOT_FRAMES) + 1
			sub.Text = DOT_FRAMES[i]
		end
	end)

	-- Signal principal : le personnage RÉELLEMENT jouable. On lit l'état observable en DIRECT à chaque tour
	-- (`player.Character` relu, pas capturé) et on teste `Humanoid.RootPart` — la vraie racine, quel que soit
	-- son nom — au lieu d'attendre un enfant nommé « HumanoidRootPart » qui pouvait yielder à l'infini.
	local function playable(): boolean
		local char = player.Character
		local humanoid = char and char:FindFirstChildWhichIsA("Humanoid")
		return humanoid ~= nil and humanoid.RootPart ~= nil
	end

	task.spawn(function()
		local deadline = os.clock() + MAX_WAIT
		while not playable() and os.clock() < deadline do
			task.wait(0.05)
		end
		dismiss()
	end)
end

return LoadingScreen
