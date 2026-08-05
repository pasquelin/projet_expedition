--!strict
-- PROJET EXPEDITION — ExpeditionStart : ENTRÉE EN EXPÉDITION (CORE §1.3, autorité serveur R-GD-19). Reçoit
-- l'équipe au lancement (PrepFlow) et : (1) ARME la session (MatchSession : camp, portail de sortie, budget
-- de vies, dest) ; place chaque joueur au CAMP + le GÈLE + déclenche la cinématique d'intro ; (2) après
-- l'intro (Config.Expedition.introSeconds), DÉGÈLE et DÉMARRE le chrono de la carte (via MatchSession).
-- La résolution de fin (3 issues) est portée par MatchResolver. Runtime : require par instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local PortalService = require(script.Parent.PortalService)
local MatchSession = require(script.Parent.MatchSession)

type Member = { player: Player, dest: string }

local ExpeditionStart = {}

local FEET_TO_HRP = 3 -- hauteur du centre du HumanoidRootPart au-dessus des pieds (pose le perso AU SOL)

local function destMap(dest: string): Instance?
	local maps = Workspace:FindFirstChild("Maps")
	return maps and maps:FindFirstChild(dest)
end

-- CFrame d'arrivée au CAMP (couture SpawnCamp) du monde `dest`, ou nil si absent (repli au placement).
local function campCFrameOf(dest: string): CFrame?
	local map = destMap(dest)
	local camp = map and map:FindFirstChild(Config.Expedition.CAMP_SEAM, true)
	if camp and camp:IsA("BasePart") then
		-- Poser le perso SUR la surface du camp (pas 5 studs en l'air) : sommet de la part + demi-hauteur perso.
		return CFrame.new(camp.Position + Vector3.new(0, camp.Size.Y / 2 + FEET_TO_HRP, 0))
	end
	return nil
end

-- Zone du PORTAIL DE SORTIE (couture ExitPortal) du monde `dest`, ou nil (extraction impossible tant qu'absent).
local function exitPortalOf(dest: string): BasePart?
	local map = destMap(dest)
	local exit = map and map:FindFirstChild(Config.Expedition.EXIT_SEAM, true)
	return if exit and exit:IsA("BasePart") then exit else nil
end

-- Chrono de la carte (attribut Chrono, secondes), défaut sûr (CORE §8, config par map).
local function chronoOf(dest: string): number
	local map = destMap(dest)
	local v = map and map:GetAttribute(Config.Expedition.CHRONO_ATTR)
	if typeof(v) == "number" and v > 0 then
		return math.floor(v)
	end
	return Config.Expedition.CHRONO_DEFAULT
end

-- Budget de vies de la carte (attribut Vies), défaut sûr (CORE §2.2/§8).
local function livesOf(dest: string): number
	local map = destMap(dest)
	local v = map and map:GetAttribute(Config.Lives.ATTR)
	if typeof(v) == "number" and v >= 0 then
		return math.floor(v)
	end
	return Config.Lives.DEFAULT
end

-- Place un joueur au camp (CFrame partagé), sinon repli sur l'arrivée générique de la carte.
local function placeAtCamp(player: Player, campCFrame: CFrame?, dest: string)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return
	end
	if campCFrame then
		(root :: BasePart).CFrame = campCFrame
	else
		PortalService.teleport(player, dest)
	end
end

-- Gèle/dégèle un joueur pendant l'intro (ancrage du HumanoidRootPart). Setter idempotent.
local function setFrozen(player: Player, frozen: boolean)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = frozen
	end
end

-- Lance l'expédition pour l'équipe (photo prise par PrepFlow ; la phase est déjà EXPEDITION).
function ExpeditionStart.begin(team: { Member })
	if #team == 0 then
		return
	end
	local dest = team[1].dest
	local campCFrame = campCFrameOf(dest)

	-- (0) Armer la session : camp, portail de sortie, budget de vies, CHRONO (fixé tout de suite) — AVANT
	-- tout respawn/résolution.
	MatchSession.arm({
		team = team,
		dest = dest,
		campCFrame = campCFrame,
		exitPortal = exitPortalOf(dest),
		lives = livesOf(dest),
		chrono = chronoOf(dest),
	})

	-- (1) Placer + geler + déclencher l'intro client, pour chacun.
	for _, member in ipairs(team) do
		placeAtCamp(member.player, campCFrame, dest)
		setFrozen(member.player, true)
		Net.event("ExpeditionIntro"):FireClient(member.player, {})
	end

	-- (2) Séquence de match UNIQUE : attendre la fin de l'intro, dégeler, démarrer le chrono (session).
	task.spawn(function()
		task.wait(Config.Expedition.introSeconds())
		for _, member in ipairs(team) do
			setFrozen(member.player, false)
		end
		MatchSession.startChrono() -- démarre le décompte (chronoLeft déjà fixé par arm)
	end)
end

return ExpeditionStart
