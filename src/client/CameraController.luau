--!strict
-- PROJET EXPEDITION — Caméra custom du jeu (TOUJOURS active en jeu) : base de tous les réglages
-- caméra. Reproduit Roblox : molette / R3 -> 3e pers -> semi (épaule) -> 1ère pers, perso masqué en
-- vue subjective. Entrées SOURIS + MANETTE (stick droit = regard, R3 = changer la distance).
-- Lit Settings en direct (invert Y accessibilité, sensibilité). À TESTER/TUNER en Studio. Client.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Settings = require(script.Parent.Settings)

local player = Players.LocalPlayer

local MIN_DIST = 0.5 -- <= seuil FIRST_PERSON -> 1ère personne
local MAX_DIST = 20
local FIRST_PERSON = 1.0
local DIST_PRESETS = { 12, 6, 0.5 } -- R3 cycle : 3e -> semi -> 1ère
local GAMEPAD_LOOK = 2.6 -- rad/s à sensibilité 0.4 (mis à l'échelle par le réglage)
local DEADZONE = 0.18
local BOUND = "ExpeditionCam"

local CameraController = {}
local enabled = false
local yaw, pitch = 0, 0.2
local distance = DIST_PRESETS[1]
local presetIndex = 1
local rightStick = Vector2.zero
local conns: { RBXScriptConnection } = {}
local lastFirstPerson: boolean? = nil
local lastCharacter: Model? = nil

local function setCharacterHidden(character: Model, hidden: boolean)
	local value = if hidden then 1 else 0
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = value
		end
	end
end

local function applyDeadzone(v: number): number
	return if math.abs(v) < DEADZONE then 0 else v
end

local function update(dt: number)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if camera == nil or character == nil or root == nil then
		return
	end

	local sens = Settings.get("sensitivity") or 0.4
	local invert = Settings.get("invertY") == true

	-- Souris (delta par frame, déjà influencé par la sensibilité système).
	local m = UserInputService:GetMouseDelta()
	local dYawMouse = m.X * sens * 0.01
	local dPitchMouse = m.Y * sens * 0.01

	-- Manette (stick droit : position continue -> vitesse angulaire, indépendante du framerate).
	local gx = applyDeadzone(rightStick.X)
	local gy = applyDeadzone(rightStick.Y)
	local look = GAMEPAD_LOOK * (sens / 0.4) * dt
	local dYawPad = gx * look
	local dPitchPad = -gy * look -- stick vers le haut = regarder vers le haut

	yaw -= dYawMouse + dYawPad
	local dPitch = dPitchMouse - dPitchPad
	pitch = math.clamp(pitch + (if invert then dPitch else -dPitch), -1.4, 1.4)

	local head = character:FindFirstChild("Head") :: BasePart?
	local focus = if head then head.Position else root.Position + Vector3.new(0, 1.5, 0)
	local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local camPos = focus - rot.LookVector * distance
	camera.CFrame = CFrame.lookAt(camPos, camPos + rot.LookVector)
	camera.Focus = CFrame.new(focus)

	local firstPerson = distance <= FIRST_PERSON
	if firstPerson ~= lastFirstPerson or character ~= lastCharacter then
		setCharacterHidden(character, firstPerson)
		lastFirstPerson = firstPerson
		lastCharacter = character
	end
end

local function onInputChanged(input: InputObject)
	if input.KeyCode == Enum.KeyCode.Thumbstick2 then
		rightStick = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseWheel then
		distance = math.clamp(distance - input.Position.Z * 2, MIN_DIST, MAX_DIST)
	end
end

local function onInputBegan(input: InputObject)
	if input.KeyCode == Enum.KeyCode.ButtonR3 then
		presetIndex = (presetIndex % #DIST_PRESETS) + 1
		distance = DIST_PRESETS[presetIndex]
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
	table.insert(conns, UserInputService.InputChanged:Connect(onInputChanged))
	table.insert(conns, UserInputService.InputBegan:Connect(onInputBegan))
	RunService:BindToRenderStep(BOUND, Enum.RenderPriority.Camera.Value, update)
end

function CameraController.disable()
	if not enabled then
		return
	end
	enabled = false
	RunService:UnbindFromRenderStep(BOUND)
	for _, c in conns do
		c:Disconnect()
	end
	table.clear(conns)
	rightStick = Vector2.zero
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
