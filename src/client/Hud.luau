--!strict
-- PROJET EXPEDITION — Hud : lecture seule de l'état diffusé par le serveur (le client ne fait pas
-- autorité). Affiche le palier de CHARGE en clair (R-GD-12), le butin SÉCURISÉ, le DANGER (0-5) et la
-- phase ; toasts "Notice" ; écran de fin (Score) mettant la valeur sécurisée en avant (R-GD-60/77).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Hud = {}

local screenGui: ScreenGui? = nil

-- Masque/révèle le HUD (piloté par le menu : masqué tant qu'on n'a pas cliqué « Jouer »).
function Hud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

local function makeLine(parent: Instance, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.LayoutOrder = order
	label.Size = UDim2.fromOffset(300, 28)
	label.BackgroundTransparency = 1
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextColor3 = Color3.fromRGB(240, 235, 220)
	label.TextSize = 20
	label.Font = Enum.Font.GothamMedium
	label.Text = ""
	label.Parent = parent
	return label
end

function Hud.init()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.Enabled = false -- masqué jusqu'à « Jouer » (le menu le révèle)
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	-- Panneau haut-gauche.
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(16, 16)
	panel.Size = UDim2.fromOffset(320, 128)
	panel.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
	panel.BackgroundTransparency = 0.3
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingTop = UDim.new(0, 8)
	pad.Parent = panel

	local chargeLine = makeLine(panel, 1)
	local securedLine = makeLine(panel, 2)
	local dangerLine = makeLine(panel, 3)
	local phaseLine = makeLine(panel, 4)
	chargeLine.Text = "Charge : palier 0 (0 %)"
	securedLine.Text = "Sécurisé : 0"
	dangerLine.Text = "Danger : 0 / 5"
	phaseLine.Text = "Phase : —"

	-- Toast (Notice) haut-centre.
	local toast = Instance.new("TextLabel")
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Position = UDim2.new(0.5, 0, 0, 16)
	toast.Size = UDim2.fromOffset(420, 36)
	toast.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
	toast.BackgroundTransparency = 0.15
	toast.TextColor3 = Color3.fromRGB(255, 240, 200)
	toast.TextScaled = true
	toast.Font = Enum.Font.GothamBold
	toast.Visible = false
	toast.Text = ""
	toast.Parent = gui

	local toastToken = 0
	local function showToast(text: string)
		toast.Text = text
		toast.Visible = true
		toastToken += 1
		local myToken = toastToken
		task.delay(3, function()
			if toastToken == myToken then
				toast.Visible = false
			end
		end)
	end

	Net.event("Charge").OnClientEvent:Connect(function(p: { tier: number, ratio: number })
		chargeLine.Text =
			string.format("Charge : palier %d (%d %%)", p.tier, math.floor(p.ratio * 100))
	end)
	Net.event("Secured").OnClientEvent:Connect(function(p: { total: number })
		securedLine.Text = "Sécurisé : " .. p.total
	end)
	Net.event("Danger").OnClientEvent:Connect(function(p: { level: number })
		dangerLine.Text = "Danger : " .. p.level .. " / 5"
	end)
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phaseLine.Text = "Phase : " .. p.phase
	end)
	Net.event("Notice").OnClientEvent:Connect(function(p: { text: string })
		showToast(p.text)
	end)

	-- Écran de fin : la valeur SÉCURISÉE d'abord, en grand (R-GD-60/77 ; nourrit Q4 « envie de relancer »).
	Net.event("Score").OnClientEvent:Connect(function(p: {
		securedValue: number,
		resultBonus: number,
		deathPenalty: number,
		total: number,
	})
		local screen = Instance.new("Frame")
		screen.Name = "EndScreen"
		screen.Size = UDim2.fromScale(1, 1)
		screen.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
		screen.BackgroundTransparency = 0.15
		screen.ZIndex = 10
		screen.Parent = gui
		local col = Instance.new("UIListLayout")
		col.HorizontalAlignment = Enum.HorizontalAlignment.Center
		col.VerticalAlignment = Enum.VerticalAlignment.Center
		col.Padding = UDim.new(0, 8)
		col.Parent = screen

		local function bigLine(text: string, size: number, color: Color3, order: number)
			local l = Instance.new("TextLabel")
			l.LayoutOrder = order
			l.Size = UDim2.fromOffset(680, size + 12)
			l.BackgroundTransparency = 1
			l.TextColor3 = color
			l.TextSize = size
			l.Font = Enum.Font.GothamBold
			l.Text = text
			l.ZIndex = 11
			l.Parent = screen
		end

		bigLine("BUTIN SÉCURISÉ", 28, Color3.fromRGB(200, 195, 170), 1)
		bigLine(tostring(p.securedValue), 84, Color3.fromRGB(255, 225, 120), 2)
		bigLine(
			"Bonus " .. p.resultBonus .. "   ·   Malus morts −" .. p.deathPenalty,
			22,
			Color3.fromRGB(210, 205, 190),
			3
		)
		bigLine("SCORE : " .. p.total, 40, Color3.fromRGB(240, 240, 245), 4)
	end)
end

return Hud
