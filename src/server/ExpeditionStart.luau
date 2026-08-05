--!strict
-- PROJET EXPEDITION — ExpeditionStart : ENTRÉE EN EXPÉDITION (CORE §1.3, autorité serveur R-GD-19). Reçoit
-- l'équipe au lancement (PrepFlow) et : (1) place chaque joueur au CAMP du monde choisi + le GÈLE, déclenche
-- la cinématique d'intro côté client (caméra haute -> camp, décompte 3-2-1) ; (2) après l'intro (durée =
-- Config.Expedition.introSeconds, source unique), DÉGÈLE tout le monde et DÉMARRE le chrono de la carte.
-- NOTE : la résolution de fin (3 issues, CORE §1.4) est un increment séparé — ici on amorce le chrono.
-- Runtime : require par instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local PortalService = require(script.Parent.PortalService)

type Member = { player: Player, dest: string }

local ExpeditionStart = {}

local CAMP_LIFT = Vector3.new(0, 5, 0) -- arriver un peu au-dessus du camp pour ne pas s'encastrer
local chronoToken = 0 -- invalide un chrono en vol si une nouvelle expédition démarre

-- Place au CAMP (couture SpawnCamp) du monde `dest`, sinon repli sur l'arrivée générique de la carte.
local function placeAtCamp(player: Player, dest: string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	local maps = Workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(dest)
	local camp = map and map:FindFirstChild(Config.Expedition.CAMP_SEAM, true)
	if camp and camp:IsA("BasePart") then
		(root :: BasePart).CFrame = camp.CFrame + CAMP_LIFT
	else
		PortalService.teleport(player, dest) -- repli : pas de SpawnCamp sur ce monde (à ajouter côté contenu)
	end
end

-- Gèle/dégèle un joueur pendant l'intro (ancrage du HumanoidRootPart, cf. ExtractionService — pas de
-- PlatformStand qui s'enfonce). Setter idempotent.
local function setFrozen(player: Player, frozen: boolean)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = frozen
	end
end

-- Chrono de la carte `dest` : attribut `Chrono` (secondes), défaut sûr si absent (CORE §8, config par map).
local function chronoOf(dest: string): number
	local maps = Workspace:FindFirstChild("Maps")
	local map = maps and maps:FindFirstChild(dest)
	local v = map and map:GetAttribute(Config.Expedition.CHRONO_ATTR)
	if typeof(v) == "number" and v > 0 then
		return math.floor(v)
	end
	return Config.Expedition.CHRONO_DEFAULT
end

-- Démarre le compte à rebours d'expédition (diffuse Chrono chaque seconde ; à 0 diffuse 0 et s'arrête).
local function startChrono(seconds: number)
	chronoToken += 1
	local myToken = chronoToken
	task.spawn(function()
		local remaining = seconds
		while remaining >= 0 do
			if chronoToken ~= myToken then
				return -- une nouvelle expédition a démarré : ce chrono est périmé
			end
			Net.event("Chrono"):FireAllClients({ seconds = remaining })
			if remaining == 0 then
				return
			end
			task.wait(1)
			remaining -= 1
		end
	end)
end

-- Lance l'expédition pour l'équipe (photo prise par PrepFlow ; la phase est déjà EXPEDITION).
function ExpeditionStart.begin(team: { Member })
	if #team == 0 then
		return
	end
	-- (1) Placer + geler + déclencher l'intro client, pour chacun.
	for _, member in ipairs(team) do
		placeAtCamp(member.player, member.dest)
		setFrozen(member.player, true)
		Net.event("ExpeditionIntro"):FireClient(member.player, {})
	end
	-- (2) Séquence de match UNIQUE : attendre la fin de l'intro, dégeler, démarrer le chrono.
	local dest = team[1].dest
	task.spawn(function()
		task.wait(Config.Expedition.introSeconds())
		for _, member in ipairs(team) do
			setFrozen(member.player, false)
		end
		startChrono(chronoOf(dest))
	end)
end

return ExpeditionStart
