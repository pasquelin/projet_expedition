--!strict
-- PROJET EXPEDITION — SpectatorController : SPECTATEUR (§1.4 amendé, R-GD-58). Dès que le joueur local est
-- « sorti » — il a franchi le portail de sortie, ou il a épuisé ses vies (MatchEndCore.isResolved) — la
-- caméra se détache et SUIT LES JOUEURS ENCORE DANS LA CARTE : on regarde son équipe finir la partie. La
-- cible est choisie parmi les joueurs encore actifs (ALIVE/DOWNED, appris via le remote `PlayerState`
-- diffusé à tous) et change toute seule quand elle sort à son tour ou disparaît. Plus personne d'actif :
-- repli sur le camp (CampRef). Lecture seule (le client ne fait jamais autorité). Require par instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local CampRef = require(script.Parent.CampRef)

local SpectatorController = {}

local player = Players.LocalPlayer
local spectating = false
local statuses: { [number]: string } = {} -- userId -> statut (diffusé par le serveur)
local target: Player? = nil
local connection: RBXScriptConnection? = nil

local BEHIND = Vector3.new(0, 12, 22) -- recul de la caméra derrière l'épaule de la cible
local OVERVIEW = Vector3.new(0, 55, 55) -- vue plongeante de repli (le camp)

-- Un joueur encore DANS la carte : statut actif ET personnage présent.
local function isWatchable(other: Player): boolean
	if other == player then
		return false
	end
	local character = other.Character
	if not (character and character:FindFirstChild("HumanoidRootPart")) then
		return false
	end
	local status = statuses[other.UserId]
	return status ~= nil and not MatchEndCore.isResolved(status)
end

-- Choisit une cible à regarder (la première encore active). nil = plus personne dans la carte.
local function pickTarget(): Player?
	if target and isWatchable(target :: Player) then
		return target
	end
	for _, other in ipairs(Players:GetPlayers()) do
		if isWatchable(other) then
			return other
		end
	end
	return nil
end

-- Une frame de caméra spectateur : derrière la cible, sinon vue plongeante sur le camp.
local function frame()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	target = pickTarget()
	local watched = target and (target :: Player).Character
	local root = watched and watched:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local pos = root.Position
		camera.CFrame = CFrame.lookAt(pos + BEHIND, pos)
		return
	end
	local camp = CampRef.get()
	local base = (camp and camp.Position) or Vector3.new(0, 0, 0)
	camera.CFrame = CFrame.lookAt(base + OVERVIEW, base)
end

local function stopSpectating()
	spectating = false
	target = nil
	if connection then
		connection:Disconnect()
		connection = nil
	end
end

local function startSpectating()
	if spectating then
		return
	end
	spectating = true
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	frame()
	connection = RunService.RenderStepped:Connect(frame)
end

function SpectatorController.init()
	-- Nouveau personnage (respawn camp / retour Hub) : on n'est plus spectateur (ré-arme le basculement).
	player.CharacterAdded:Connect(stopSpectating)

	-- Statuts de TOUT LE MONDE : sert à choisir qui regarder, et à basculer quand c'est MON tour de sortir.
	Net.event("PlayerState").OnClientEvent:Connect(function(p: { userId: number, status: string })
		statuses[p.userId] = p.status
		if p.userId == player.UserId and MatchEndCore.isResolved(p.status) then
			startSpectating()
		end
	end)

	Players.PlayerRemoving:Connect(function(other: Player)
		statuses[other.UserId] = nil
	end)
end

return SpectatorController
