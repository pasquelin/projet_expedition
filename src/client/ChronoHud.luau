--!strict
-- PROJET EXPEDITION — ChronoHud : chrono d'EXPÉDITION (CORE §8), construit EN CODE (autonome). Affiché
-- UNIQUEMENT en phase EXPEDITION (haut-centre) ; lit Net "Chrono" (serveur autoritaire). Cross-platform
-- (Scale, zone sûre). Lecture seule. Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local UiTemplate = require(script.Parent.UiTemplate)

local ChronoHud = {}
local UI = Config.Ui
local c3 = UiTemplate.color3

function ChronoHud.init()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "ChronoHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false -- respecte la barre système (zone sûre)
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.02)
	label.Size = UDim2.fromScale(0.18, 0.07)
	label.BackgroundColor3 = c3(UI.PANEL_BG)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = c3(UI.HIGHLIGHT)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local maxSize = Instance.new("UITextSizeConstraint")
	maxSize.MaxTextSize = 30
	maxSize.Parent = label

	local phase = GamePhase.LOBBY
	local function refresh()
		gui.Enabled = phase == GamePhase.EXPEDITION
	end

	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phase = p.phase
		refresh()
	end)
	Net.event("Chrono").OnClientEvent:Connect(function(p: { seconds: number })
		label.Text = "⏱ " .. UiTemplate.mmss(p.seconds)
		refresh()
	end)
end

return ChronoHud
