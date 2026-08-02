--!strict
-- PROJET EXPEDITION — SpectatorController : spectateur MINIMAL du mode Jouer (R-GD-58, version pauvre —
-- l'enrichissement caméra-libre/boussole est la tranche 4). Quand le joueur local est EXTRACTED /
-- SPECTATING / DEAD (mode PLAY uniquement, appris via le remote Mode), bascule la caméra en vue
-- d'ensemble fixe sur le camp. Le HUD (sécurisé/Danger) reste affiché par Hud. Lecture seule (le client
-- ne fait pas autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)

local SpectatorController = {}

local player = Players.LocalPlayer
local isPlay = false
local spectating = false

local function overviewCamp()
	if spectating then
		return
	end
	spectating = true
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	-- Cible : le camp de la carte Jouer (SpawnCamp), sinon l'origine.
	local map = Workspace:FindFirstChild("Play")
	local spawn = map and map:FindFirstChild("SpawnCamp", true)
	local target = (spawn and spawn:IsA("BasePart") and spawn.Position) or Vector3.new(0, 0, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(target + Vector3.new(0, 55, 55), target) -- vue plongeante sur le camp
end

function SpectatorController.init()
	Net.event("Mode").OnClientEvent:Connect(function(p: { mode: string })
		isPlay = p.mode == GameMode.PLAY
	end)
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		if p.userId ~= player.UserId or not isPlay then
			return
		end
		if p.status == "EXTRACTED" or p.status == "SPECTATING" or p.status == "DEAD" then
			overviewCamp()
		end
	end)
end

return SpectatorController
