--!strict
-- PROJET EXPEDITION — SpectatorController : spectateur MINIMAL du mode Jouer (R-GD-58, version pauvre —
-- l'enrichissement caméra-libre/boussole est la tranche 4). Quand le joueur local est SPECTATING /
-- SPECTATING / DEAD (mode PLAY uniquement, appris via le remote Mode), bascule la caméra en vue
-- d'ensemble fixe sur le camp. Le HUD (sécurisé/Danger) reste affiché par Hud. Lecture seule (le client
-- ne fait pas autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)

local SpectatorController = {}

local player = Players.LocalPlayer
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
	-- Cible : le camp (SpawnCamp de la carte chargée), sinon l'origine. On cherche SpawnCamp directement
	-- (il n'existe que sur la carte Jouer) plutôt que via le nom du Model racine — pas de littéral couplé.
	local spawn = Workspace:FindFirstChild("SpawnCamp", true)
	local target = (spawn and spawn:IsA("BasePart") and spawn.Position) or Vector3.new(0, 0, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(target + Vector3.new(0, 55, 55), target) -- vue plongeante sur le camp
end

function SpectatorController.init()
	-- Nouveau personnage (respawn camp / retour Hub) : on n'est plus spectateur (ré-arme le basculement).
	player.CharacterAdded:Connect(function()
		spectating = false
	end)

	-- Le joueur local « sorti » (SPECTATING/DEAD) -> vue d'ensemble sur le camp. Indépendant du mode
	-- (le budget de vies décide qui devient spectateur, PlayerStateService).
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		if p.userId ~= player.UserId then
			return
		end
		if MatchEndCore.isResolved(p.status) then
			overviewCamp()
		end
	end)
end

return SpectatorController
