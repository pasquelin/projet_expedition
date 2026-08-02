--!strict
-- PROJET EXPEDITION — Caméra custom du jeu (TOUJOURS active) : base de tous les réglages caméra.
-- Reproduit la mécanique Roblox : molette 3e personne -> semi (épaule) -> 1ère personne, avec le
-- personnage masqué en vue subjective. Lit Settings en direct (invert Y accessibilité, sensibilité).
-- À TESTER/TUNER en Studio. Client, std roblox.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer

local MIN_DIST = 0.5 -- <= seuil -> 1ère personne (comme Roblox)
local MAX_DIST = 20
local FIRST_PERSON = 1.0 -- distance sous laquelle on masque le personnage
local BOUND = "ExpeditionCam"

local CameraController = {}
local enabled = false
local yaw, pitch = 0, 0.2
local distance = 12 -- démarre en 3e personne
local scrollConn: RBXScriptConnection? = nil
local lastFirstPerson: boolean? = nil
local lastCharacter: Model? = nil

-- Masque/affiche le personnage local (LocalTransparencyModifier), en vue subjective.
local function setCharacterHidden(character: Model, hidden: boolean)
	local value = if hidden then 1 else 0
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = value
		end
	end
end

local function update()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if camera == nil or character == nil or root == nil then
		return
	end

	local delta = UserInputService:GetMouseDelta()
	local sens = (Settings.get("sensitivity") or 0.4) * 0.01
	local invert = Settings.get("invertY") == true

	yaw -= delta.X * sens
	local dy = delta.Y * sens
	pitch = math.clamp(pitch + (if invert then dy else -dy), -1.4, 1.4)

	local head = character:FindFirstChild("Head") :: BasePart?
	local focus = if head then head.Position else root.Position + Vector3.new(0, 1.5, 0)

	local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local camPos = focus - rot.LookVector * distance
	-- lookAt vers camPos + direction : valide à toute distance, y compris ~0 (1ère personne).
	camera.CFrame = CFrame.lookAt(camPos, camPos + rot.LookVector)
	camera.Focus = CFrame.new(focus)

	-- Transition 1ère personne : masquer le personnage sous le seuil (comme Roblox).
	local firstPerson = distance <= FIRST_PERSON
	if firstPerson ~= lastFirstPerson or character ~= lastCharacter then
		setCharacterHidden(character, firstPerson)
		lastFirstPerson = firstPerson
		lastCharacter = character
	end
end

function CameraController.enable()
	if enabled then
		return
	end
	enabled = true
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	scrollConn = UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			distance = math.clamp(distance - input.Position.Z * 2, MIN_DIST, MAX_DIST)
		end
	end)
	RunService:BindToRenderStep(BOUND, Enum.RenderPriority.Camera.Value, update)
end

function CameraController.disable()
	if not enabled then
		return
	end
	enabled = false
	RunService:UnbindFromRenderStep(BOUND)
	if scrollConn then
		scrollConn:Disconnect()
		scrollConn = nil
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local character = player.Character
	if character then
		setCharacterHidden(character, false)
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end

return CameraController
