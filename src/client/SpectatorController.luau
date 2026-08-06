--!strict
-- PROJET EXPEDITION — SpectatorController : SPECTATEUR (§1.4 amendé, R-GD-58). Dès que le joueur local est
-- « sorti » — il a franchi le portail de sortie, ou il a épuisé ses vies (MatchEndCore.isResolved) — la
-- caméra se détache et SUIT LES JOUEURS ENCORE DANS LA CARTE : on regarde son équipe finir la partie. La
-- cible est choisie parmi les joueurs encore actifs (statuts appris via le remote `PlayerState`) et change
-- toute seule quand elle sort à son tour, meurt ou se déconnecte. Plus personne d'actif : repli sur le camp.
--
-- ⚠️ La cible est RECALCULÉE SUR ÉVÉNEMENT (statut, arrivée/départ, nouveau personnage), jamais par frame :
-- la boucle de rendu ne fait plus que lire une position déjà résolue. Lecture seule (le client ne fait
-- jamais autorité). Runtime : require par instance.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local CampRef = require(script.Parent.CampRef)

local SpectatorController = {}

local player = Players.LocalPlayer
local statuses: { [number]: string } = {} -- userId -> statut (diffusé par le serveur)
local targetRoot: BasePart? = nil -- position suivie, résolue sur événement
local connection: RBXScriptConnection? = nil
local charConnections: { [Player]: RBXScriptConnection } = {}

local BEHIND = Vector3.new(0, 12, 22) -- recul de la caméra derrière l'épaule de la cible
local OVERVIEW = Vector3.new(0, 55, 55) -- vue plongeante de repli (le camp)

-- Le HumanoidRootPart d'un joueur ENCORE DANS LA CARTE (statut actif), sinon nil.
local function activeRootOf(other: Player): BasePart?
	if other == player or MatchEndCore.isResolved(statuses[other.UserId] or "") then
		return nil
	end
	local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- (Re)choisit qui regarder. Garde la cible courante tant qu'elle tient ; sinon prend le premier actif.
local function refreshTarget()
	if targetRoot and targetRoot.Parent then
		local owner = Players:GetPlayerFromCharacter(targetRoot.Parent)
		if owner and activeRootOf(owner) then
			return
		end
	end
	targetRoot = nil
	for _, other in ipairs(Players:GetPlayers()) do
		local root = activeRootOf(other)
		if root then
			targetRoot = root
			return
		end
	end
end

-- Une frame de caméra : derrière la cible, sinon vue plongeante sur le camp (aucune recherche ici).
local function frame()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local root = targetRoot
	if root and root.Parent then
		camera.CFrame = CFrame.lookAt(root.Position + BEHIND, root.Position)
		return
	end
	if root then
		refreshTarget() -- la cible vient de disparaître (personnage détruit / streaming)
	end
	local camp = CampRef.get()
	local base = (camp and camp.Position) or Vector3.new(0, 0, 0)
	camera.CFrame = CFrame.lookAt(base + OVERVIEW, base)
end

local function stopSpectating()
	if not connection then
		return
	end
	connection:Disconnect()
	connection = nil
	targetRoot = nil
	-- Rendre la caméra au joueur : sans ça elle reste figée sur la dernière image du spectateur.
	local camera = Workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
end

local function startSpectating()
	if connection then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	refreshTarget()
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
		elseif connection then
			refreshTarget() -- quelqu'un vient de sortir/mourir : la cible a peut-être changé
		end
	end)

	-- Un coéquipier qui respawne au camp redevient regardable : sa nouvelle racine doit être reprise.
	local function watchCharacters(other: Player)
		charConnections[other] = other.CharacterAdded:Connect(function()
			if connection then
				refreshTarget()
			end
		end)
	end
	for _, other in ipairs(Players:GetPlayers()) do
		watchCharacters(other)
	end
	Players.PlayerAdded:Connect(watchCharacters)

	Players.PlayerRemoving:Connect(function(other: Player)
		statuses[other.UserId] = nil
		local conn = charConnections[other]
		if conn then
			conn:Disconnect()
			charConnections[other] = nil
		end
		if connection then
			refreshTarget()
		end
	end)
end

return SpectatorController
