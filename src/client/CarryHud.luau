--!strict
-- PROJET EXPEDITION — CarryHud : retour visuel du portage (T-10, R-GD-74 : état long/lisible/visible).
-- Le VISUEL vient de l'asset éditable ReplicatedStorage.Assets.UI.CarryHud (R-RBX-15) ; ce module le
-- clone et le PILOTE par nom (CarryLabel) selon la diffusion serveur "Carry". Le client ne fait pas
-- autorité. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local CarryKind = require(ReplicatedStorage.Shared.Declarations.CarryKind)
local UiTemplate = require(script.Parent.UiTemplate)

local CarryHud = {}

local screenGui: ScreenGui? = nil

function CarryHud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

function CarryHud.init()
	local gui = UiTemplate.clone("CarryHud")
	screenGui = gui
	local label = UiTemplate.find(gui, "CarryLabel") :: TextLabel

	-- Texte par type d'objet porté ; défaut = objet léger. Un seul point de bascule Visible. Clés = valeurs
	-- CarryKind (source unique, évite une faute de frappe silencieuse).
	local CARRY_TEXT: { [string]: string } = {
		[CarryKind.HEAVY] = "🗿 Objet lourd porté (2 mains) — [G] / [X manette] pour lâcher",
		[CarryKind.DOWNED] = "🧑 Coéquipier porté — [G] / [X manette] pour lâcher",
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
