--!strict
-- PROJET EXPEDITION — CarryHud : retour visuel du portage (T-10, R-GD-74 : état long/lisible/visible).
-- Écoute la diffusion serveur "Carry" et affiche ce que le joueur porte. Le client ne fait pas autorité.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local CarryHud = {}

local screenGui: ScreenGui? = nil

function CarryHud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

function CarryHud.init()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "CarryHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	screenGui = gui

	local label = Instance.new("TextLabel")
	label.Name = "CarryLabel"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -24)
	label.Size = UDim2.fromOffset(360, 40)
	label.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	label.BackgroundTransparency = 0.25
	label.TextColor3 = Color3.fromRGB(240, 230, 200)
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.Visible = false
	label.Text = ""
	label.Parent = gui

	Net.event("Carry").OnClientEvent:Connect(function(payload: { carrying: boolean, kind: string? })
		if payload.carrying and payload.kind == "HEAVY" then
			label.Text = "🗿 Objet lourd porté (2 mains) — [G] / [X manette] pour lâcher"
			label.Visible = true
		elseif payload.carrying and payload.kind == "DOWNED" then
			label.Text = "🧑 Coéquipier porté — [G] / [X manette] pour lâcher"
			label.Visible = true
		elseif payload.carrying then
			label.Text = "📦 Objet porté — [G] / [X manette] pour lâcher"
			label.Visible = true
		else
			label.Visible = false
		end
	end)
end

return CarryHud
