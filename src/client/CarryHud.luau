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

	-- Texte par type d'objet porté ; défaut = objet léger. Un seul point de bascule Visible.
	local CARRY_TEXT: { [string]: string } = {
		HEAVY = "🗿 Objet lourd porté (2 mains) — [G] / [X manette] pour lâcher",
		DOWNED = "🧑 Coéquipier porté — [G] / [X manette] pour lâcher",
	}
	local DEFAULT_TEXT = "📦 Objet porté — [G] / [X manette] pour lâcher"

	Net.event("Carry").OnClientEvent:Connect(function(payload: { carrying: boolean, kind: string? })
		if payload.carrying then
			label.Text = CARRY_TEXT[payload.kind or ""] or DEFAULT_TEXT
		end
		label.Visible = payload.carrying
	end)
end

return CarryHud
