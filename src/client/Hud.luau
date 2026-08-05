--!strict
-- PROJET EXPEDITION — Hud : lecture seule de l'état diffusé par le serveur (le client ne fait pas
-- autorité). Le VISUEL vient de l'asset éditable ReplicatedStorage.Assets.UI.Hud (R-RBX-15) ; ce module le
-- clone et le PILOTE par nom : 3 barres (Vie/Vitesse/Endurance, chacune un Fill, R-GD-83), lignes
-- Sécurisé/Danger/Kits/Phase, Toast (Notice + état). L'écran de fin (Score) reste construit ICI en code —
-- il n'existe qu'en fin de partie (R-GD-60/77). R-GD-12/74. Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)

local Hud = {}

local screenGui: ScreenGui? = nil

-- Masque/révèle le HUD (piloté par le menu : masqué tant qu'on n'a pas cliqué « Jouer »).
function Hud.setVisible(visible: boolean)
	if screenGui then
		screenGui.Enabled = visible
	end
end

function Hud.init()
	local player = Players.LocalPlayer
	local gui = UiTemplate.clone("Hud")
	screenGui = gui

	-- Le remplissage d'une barre est sous un track anonyme : recherche récursive par nom.
	local function fill(barName: string): Frame
		return UiTemplate.find(UiTemplate.find(gui, barName), "Fill") :: Frame
	end
	local function line(name: string): TextLabel
		return UiTemplate.find(gui, name) :: TextLabel
	end

	local vieFill = fill("BarVie")
	local speedFill = fill("BarVitesse")
	local enduranceFill = fill("BarEndurance")
	local securedLine = line("SecuredLine")
	local dangerLine = line("DangerLine")
	local kitsLine = line("KitsLine")
	local phaseLine = line("PhaseLine")
	local toast = line("Toast")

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

	-- Vie utile (§4.4) : diffusée à tous ; le HUD local ne garde QUE la sienne (filtre par userId).
	Net.event("Health").OnClientEvent:Connect(function(p: { userId: number, hp: number })
		if p.userId ~= player.UserId then
			return
		end
		vieFill.Size = UDim2.fromScale(math.clamp(p.hp / Config.Health.maxHealth, 0, 1), 1)
	end)
	-- État local (BLESSÉ / MORT) : le serveur diffuse PlayerState pour tous ; on ne réagit qu'au local.
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		if p.userId ~= player.UserId then
			return
		end
		if p.status == "DOWNED" then
			showToast("🩸 BLESSÉ — tu rampes (relève avant l'hémorragie)")
		elseif p.status == "DEAD" then
			showToast("☠ MORT")
		end
	end)
	Net.event("Stats").OnClientEvent:Connect(function(p: { speed: number, endurance: number })
		speedFill.Size = UDim2.fromScale(math.clamp(p.speed / Config.Stats.maxSpeed, 0, 1), 1)
		enduranceFill.Size =
			UDim2.fromScale(math.clamp(p.endurance / Config.Stats.maxEndurance, 0, 1), 1)
	end)
	Net.event("Secured").OnClientEvent:Connect(function(p: { total: number })
		securedLine.Text = "Sécurisé : " .. p.total
	end)
	Net.event("Danger").OnClientEvent:Connect(function(p: { level: number })
		dangerLine.Text = "Danger : " .. p.level .. " / 5"
	end)
	Net.event("Kits").OnClientEvent:Connect(function(p: { count: number })
		kitsLine.Text = "Kits : " .. p.count
	end)
	Net.event("MatchPhase").OnClientEvent:Connect(function(p: { phase: string })
		phaseLine.Text = "Phase : " .. p.phase
		-- Le HUD de jeu (barres/Danger/Kits/Sécurisé) ne sert qu'en EXPEDITION (et SCORING pour l'écran de
		-- fin) : masqué au Hub/en PRÉPARATION -> plus de chevauchement avec les cartes de rôle.
		Hud.setVisible(p.phase == "EXPEDITION" or p.phase == "SCORING")
		if p.phase ~= "SCORING" then
			local old = gui:FindFirstChild("EndScreen")
			if old then
				old:Destroy() -- l'écran de fin ne vit qu'en SCORING (retour Hub -> on le retire)
			end
		end
	end)
	Net.event("Notice").OnClientEvent:Connect(function(p: { text: string })
		showToast(p.text)
	end)

	-- Écran de fin : construit ICI (n'existe qu'en fin de partie). Valeur SÉCURISÉE d'abord, en grand.
	-- Titre lisible de l'issue de fin (CORE §1.4).
	local ISSUE_TITLE: { [string]: string } = {
		EXTRACTION = "EXTRACTED — LOOT SECURED",
		WIPE = "TEAM WIPED — 0",
		TIMEOUT = "OUT OF TIME — 0",
	}

	Net.event("Score").OnClientEvent:Connect(function(p: {
		issue: string?,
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

		local issue = p.issue or ""
		bigLine(ISSUE_TITLE[issue] or "MATCH OVER", 30, Color3.fromRGB(255, 210, 120), 0)
		bigLine("BUTIN SÉCURISÉ", 24, Color3.fromRGB(200, 195, 170), 1)
		bigLine(tostring(p.securedValue), 72, Color3.fromRGB(255, 225, 120), 2)
		bigLine("Morts : " .. p.deathPenalty, 22, Color3.fromRGB(210, 205, 190), 3)
		bigLine("SCORE : " .. p.total, 40, Color3.fromRGB(240, 240, 245), 4)
	end)
end

return Hud
