--!strict
-- PROJET EXPEDITION — ExpeditionIntro (client) : possède la CAMÉRA pour deux moments autour du lancement.
--   (1) SPECTATEUR-ATTENTE : quand je suis PRÊT en Préparation (PrepState.meReady), la caméra survole
--       lentement la salle pendant que j'attends l'équipe / le chrono.
--   (2) INTRO D'EXPÉDITION : sur Net "ExpeditionIntro", caméra HAUTE au-dessus de la map -> DESCENTE vers le
--       camp (où le serveur m'a placé) pendant l'overlay 3-2-1, puis la main revient au joueur.
-- Durées = Config.Expedition (source unique, synchro avec le gel serveur). Lecture seule. Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)
local Theme = require(script.Parent.Theme)

local ExpeditionIntro = {}

local player = Players.LocalPlayer
local overviewConn: RBXScriptConnection? = nil
local waiting = false
local introRunning = false
local overlay: ScreenGui
local countLabel: TextLabel
local countdownSound: Sound? = nil -- son « 3-2-1 » joué au début du décompte (ambiance)

-- Émis avec `true` au DÉBUT de l'intro (cinématique + décompte) et `false` à la FIN (après le « GO »). Le HUD
-- s'y abonne pour n'apparaître qu'APRÈS le GO (pas pendant l'intro).
local runningEvent = Instance.new("BindableEvent")
ExpeditionIntro.runningChanged = runningEvent.Event

local function setRunning(v: boolean)
	introRunning = v
	runningEvent:Fire(v)
end

local function camera(): Camera?
	return Workspace.CurrentCamera
end

-- Rend la caméra au joueur (vue Roblox native centrée sur son Humanoid).
local function restoreCamera()
	local cam = camera()
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Custom
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		cam.CameraSubject = humanoid
	end
end

local function stopOverview()
	if overviewConn then
		overviewConn:Disconnect()
		overviewConn = nil
	end
	waiting = false
end

-- Survol lent de la salle de préparation (orbite douce autour de son centre).
local function startOverview()
	if waiting or introRunning then
		return
	end
	local cam = camera()
	if not cam then
		return
	end
	local maps = Workspace:FindFirstChild("Maps")
	local prep = maps and maps:FindFirstChild(Config.Prep.MAP)
	local center = if prep and prep:IsA("Model") then prep:GetPivot().Position else Vector3.zero
	waiting = true
	cam.CameraType = Enum.CameraType.Scriptable
	local angle = 0
	overviewConn = RunService.RenderStepped:Connect(function(dt: number)
		angle += dt * 0.15
		local pos = center + Vector3.new(math.cos(angle) * 70, 45, math.sin(angle) * 70)
		cam.CFrame = CFrame.lookAt(pos, center)
	end)
end

-- Cinématique d'entrée : haute sur la map -> descente vers le camp + décompte 3-2-1, puis rend la main.
local function runIntro()
	if introRunning then
		return
	end
	setRunning(true)
	stopOverview()
	local cam = camera()
	if not cam then
		setRunning(false)
		return
	end
	local char = player.Character or player.CharacterAdded:Wait()
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not (root and root:IsA("BasePart")) then
		restoreCamera() -- pas de racine : pas de cinématique, on rend la caméra directement
		setRunning(false)
		return
	end
	local rootPart = root :: BasePart

	cam.CameraType = Enum.CameraType.Scriptable
	-- Départ : plongée HAUTE au-dessus de la position actuelle.
	local startCF = CFrame.lookAt(rootPart.Position + Vector3.new(0, 130, 0.1), rootPart.Position)
	cam.CFrame = startCF

	-- ⛔ Cible de fin recalculée EN DIRECT chaque frame : pendant le décompte, la GRAVITÉ repose le perso au sol
	-- (sa position de départ n'est plus valable). On vise donc TOUJOURS la position ACTUELLE, DERRIÈRE lui, à la
	-- distance/hauteur de la vue Roblox par défaut (~12.5 studs) -> au GO la caméra scriptée est quasi collée à la
	-- caméra Custom du joueur : plus de saccade.
	local function liveEndCF(): CFrame
		local cf = rootPart.CFrame
		local eye = cf.Position - cf.LookVector * 12.5 + Vector3.new(0, 4, 0)
		return CFrame.lookAt(eye, cf.Position + Vector3.new(0, 1.5, 0))
	end

	local duration = Config.Expedition.introSeconds()
	local elapsed = 0
	local descentConn: RBXScriptConnection
	descentConn = RunService.RenderStepped:Connect(function(dt: number)
		if not rootPart:IsDescendantOf(Workspace) then
			return -- perso retiré (mort/despawn) : on gèle, restoreCamera s'en chargera
		end
		elapsed = math.min(elapsed + dt, duration)
		local alpha = if duration > 0 then elapsed / duration else 1
		local eased =
			TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
		cam.CFrame = startCF:Lerp(liveEndCF(), eased) -- interpole vers la cible VIVANTE (suit le perso qui se pose)
	end)

	overlay.Enabled = true
	if countdownSound then
		countdownSound.TimePosition = 0
		countdownSound:Play() -- ambiance « 3-2-1 » synchronisée avec le décompte visuel
	end
	for n = Config.Expedition.COUNTDOWN_FROM, 1, -1 do
		countLabel.Text = tostring(n)
		task.wait(1)
	end
	countLabel.Text = Loc.get("intro_go")
	runningEvent:Fire(false) -- le HUD apparaît DÈS le « GO » (en même temps, pas après) ; il gère son propre fondu
	task.wait(0.1) -- une ou deux frames : la caméra est déjà pile sur la cible vivante
	descentConn:Disconnect() -- on relâche le pilotage scripté EXACTEMENT sur la position finale...
	restoreCamera() -- ...puis on rend la caméra Custom (derrière le perso, même repère) -> transition douce
	task.wait(0.35)
	overlay.Enabled = false
	introRunning = false -- fin de l'intro (caméra) ; le signal HUD a déjà été émis au GO
end

function ExpeditionIntro.init()
	overlay = Instance.new("ScreenGui")
	overlay.Name = "ExpeditionIntro"
	overlay.ResetOnSpawn = false
	overlay.IgnoreGuiInset = true
	overlay.DisplayOrder = 20
	overlay.Enabled = false
	overlay.Parent = player:WaitForChild("PlayerGui")

	-- MÊME style que le chrono : couleur HIGHLIGHT (doré) + contour noir (UIStroke). Contour plus épais car le
	-- décompte est bien plus gros que le chrono.
	countLabel = Theme.label({
		font = Theme.FONT_TITLE,
		color = UiTemplate.color3(Config.Ui.HIGHLIGHT),
		maxSize = 200,
	})
	countLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	countLabel.Position = UDim2.fromScale(0.5, 0.42)
	countLabel.Size = UDim2.fromScale(0.4, 0.4)
	countLabel.Parent = overlay
	Theme.outline(countLabel, 6)

	-- Son du décompte (2D, joué au « 3-2-1 »). Repli silencieux si l'ID est vide.
	if Config.Sounds.COUNTDOWN ~= "" then
		local snd = Instance.new("Sound")
		snd.Name = "Countdown"
		snd.SoundId = Config.Sounds.COUNTDOWN
		snd.Parent = overlay
		countdownSound = snd
	end

	-- Respawn (retour Hub, respawn camp) : rendre la caméra au personnage (sauf pendant l'intro).
	player.CharacterAdded:Connect(function()
		if not introRunning then
			restoreCamera()
		end
	end)

	Net.event("ExpeditionIntro").OnClientEvent:Connect(function()
		task.spawn(runIntro)
	end)

	Net.event("PrepState").OnClientEvent:Connect(function(p: { meReady: boolean })
		if p.meReady == true then
			startOverview()
		elseif waiting then
			stopOverview()
			restoreCamera()
		end
	end)
end

return ExpeditionIntro
