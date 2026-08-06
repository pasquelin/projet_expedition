--!strict
-- PROJET EXPEDITION — ExpeditionStart : ENTRÉE EN EXPÉDITION (CORE §1.3, autorité serveur R-GD-19). Reçoit
-- l'équipe au lancement (PrepFlow) et : (1) ARME la game (Games : camp, portail de sortie, budget de vies,
-- kits, chrono) ; place chaque joueur au CAMP + le GÈLE + déclenche la cinématique d'intro ; (2) après
-- l'intro (Config.Expedition.introSeconds), DÉGÈLE et DÉMARRE le chrono de la game (via Games).
-- La résolution de fin (3 issues) est portée par MatchResolver. Runtime : require par instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local ReviveCore = require(ReplicatedStorage.Shared.Core.ReviveCore)
local PortalService = require(script.Parent.PortalService)
local PortalScan = require(script.Parent.PortalScan)
local MovementAuthority = require(script.Parent.MovementAuthority)
local Games = require(script.Parent.Games)

type Member = { player: Player, dest: string }

local ExpeditionStart = {}

local FEET_TO_HRP = 3 -- hauteur du centre du HumanoidRootPart au-dessus des pieds (pose le perso AU SOL)

local function destMap(dest: string): Instance?
	local maps = Workspace:FindFirstChild("Maps")
	return maps and maps:FindFirstChild(dest)
end

-- Points d'apparition au CAMP du monde `dest` : on PRÉFÈRE les SpawnLocation de la carte (déjà bien
-- positionnées à la bonne hauteur par l'auteur), sinon repli sur la couture de camp (Config.CAMP_SEAM).
-- Le perso est posé au SOMMET du pad + demi-hauteur (pieds au sol, pas en l'air) et TOURNÉ VERS LE CENTRE
-- de la carte (PortalService.facing — jamais le nez au mur). Liste ordonnée -> répartition de l'équipe.
local function campSpawns(map: Instance?): { CFrame }
	local out: { CFrame } = {}
	if not map then
		return out
	end
	for _, inst in ipairs(map:GetDescendants()) do
		if inst:IsA("SpawnLocation") then
			local cf = inst.CFrame + Vector3.new(0, inst.Size.Y / 2 + FEET_TO_HRP, 0)
			out[#out + 1] = PortalService.facing(map, cf)
		end
	end
	if #out == 0 then
		local camp = map:FindFirstChild(Config.Expedition.CAMP_SEAM, true)
		if camp and camp:IsA("BasePart") then
			local cf = CFrame.new(camp.Position + Vector3.new(0, camp.Size.Y / 2 + FEET_TO_HRP, 0))
			out[1] = PortalService.facing(map, cf)
		end
	end
	return out
end

-- Zone de SORTIE de la carte : le Model de couture (EXIT_SEAM, visuel = coffre) et son `Ground` — même
-- contrat qu'un `Portal`, même lecteur (PortalScan). nil = extraction impossible sur cette carte.
local function exitPortalOf(map: Instance?): BasePart?
	local chest = map and map:FindFirstChild(Config.Expedition.EXIT_SEAM, true)
	return if chest then PortalScan.groundOf(chest) else nil
end

-- Chrono de la carte (attribut Chrono, secondes), défaut sûr (CORE §8, config par map).
local function chronoOf(map: Instance?): number
	local v = map and map:GetAttribute(Config.Expedition.CHRONO_ATTR)
	if typeof(v) == "number" and v > 0 then
		return math.floor(v)
	end
	return Config.Expedition.CHRONO_DEFAULT
end

-- Budget de vies de la carte (attribut Vies), défaut sûr (CORE §2.2/§8).
local function livesOf(map: Instance?): number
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

-- Gèle/dégèle un joueur pendant l'intro : bloque les contrôles (attribut Frozen lu par MovementAuthority)
-- SANS ancrer -> la gravité reste active, le perso se pose au sol (pas de pose de chute). Idempotent.
local function setFrozen(player: Player, frozen: boolean)
	local char = player.Character
	if not char then
		return
	end
	char:SetAttribute(Attr.Frozen, if frozen then true else nil)
	MovementAuthority.apply(char)
end

-- Lance l'expédition pour la game `g` (photo `team` prise par PrepFlow ; membres déjà ajoutés à g ; phase
-- déjà EXPEDITION). Tout l'état (camp, chrono, vies, kits) est porté PAR LA GAME (Games), jamais global.
function ExpeditionStart.begin(g: Games.Game, team: { Member })
	if #team == 0 then
		return
	end
	local dest = g.dest
	local map = destMap(dest) -- résolu UNE fois, partagé par tous les lecteurs de la carte
	local spawns = campSpawns(map)
	local campCFrame = spawns[1] -- point primaire (respawn au camp)

	-- (0) Armer la game : camp, portail de sortie, budget de vies, kits, CHRONO (fixé tout de suite) — AVANT
	-- tout respawn/résolution.
	Games.arm(g, {
		campCFrame = campCFrame,
		exitPortal = exitPortalOf(map),
		lives = livesOf(map),
		chrono = chronoOf(map),
		kits = ReviveCore.KIT_COUNT,
	})

	-- (1) Placer (réparti sur les spawns) + geler + déclencher l'intro client, pour chacun.
	for i, member in ipairs(team) do
		local cf = if #spawns > 0 then spawns[(i - 1) % #spawns + 1] else nil
		placeAtCamp(member.player, cf, dest)
		setFrozen(member.player, true)
		member.player:SetAttribute(Config.Expedition.IN_EXPEDITION_ATTR, true) -- HUD/boussole = participation réelle
		Net.event("ExpeditionIntro"):FireClient(member.player, {})
	end

	-- (2) Séquence de match : attendre la fin de l'intro, dégeler, démarrer le chrono de CETTE game.
	task.spawn(function()
		task.wait(Config.Expedition.introSeconds())
		for _, member in ipairs(team) do
			setFrozen(member.player, false)
		end
		Games.startChrono(g) -- démarre le décompte (chronoLeft déjà fixé par arm)
	end)
end

return ExpeditionStart
