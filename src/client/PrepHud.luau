--!strict
-- PROJET EXPEDITION — PrepHud : affichage AUTONOME du sas de préparation (destination + compte à rebours),
-- construit ENTIÈREMENT en code (comme l'écran de fin) → indépendant de l'asset UI éditable, donc le chrono
-- s'affiche même si ReplicatedStorage.Assets.UI n'est pas monté. Écoute Net "PrepCountdown" (P-03). Le client
-- ne fait jamais autorité : lecture seule. Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MapCatalog = require(ReplicatedStorage.Shared.Declarations.MapCatalog)

local PrepHud = {}

-- Nom interne (Map08) -> thème lisible (Samurai Land), via la source unique MapCatalog.
local function themeOf(internal: string): string
	for _, e in ipairs(MapCatalog) do
		if e.internal == internal then
			return e.theme
		end
	end
	return internal
end

function PrepHud.init()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "PrepHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local label = Instance.new("TextLabel")
	label.Name = "Countdown"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, 0.05)
	label.Size = UDim2.fromScale(0.7, 0.08)
	label.BackgroundColor3 = Color3.fromRGB(15, 15, 22)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.fromRGB(255, 235, 150)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.Parent = label

	Net.event("PrepCountdown").OnClientEvent:Connect(function(p: { dest: string, seconds: number })
		if p.seconds and p.seconds > 0 then
			label.Text = "Destination : "
				.. themeOf(p.dest)
				.. "   —   départ dans "
				.. p.seconds
				.. " s    (entre dans le portail pour partir maintenant)"
			gui.Enabled = true
		else
			gui.Enabled = false
		end
	end)
end

return PrepHud
