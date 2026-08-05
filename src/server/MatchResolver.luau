--!strict
-- PROJET EXPEDITION — MatchResolver : décide la FIN de partie (CORE §1.4) pendant l'EXPÉDITION. À chaque
-- changement d'état joueur ET à cadence fixe (présence au PORTAIL DE SORTIE + chrono), compte alive/downed/
-- aliveAtExit, lit le chrono de la game (Games), puis MatchEndCore.resolve (pur) tranche l'issue. Dès qu'une
-- issue tombe : g.issue + phase -> SCORING (ScoreService calcule). Boucle sur CHAQUE game active. Autorité serveur.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local Games = require(script.Parent.Games)
local PlayerStateService = require(script.Parent.PlayerStateService)

local MatchResolver = {}

-- Un point est-il dans la boîte (orientée) d'une part ? (zone du portail de sortie)
local function isInside(part: BasePart, pos: Vector3): boolean
	local lp = part.CFrame:PointToObjectSpace(pos)
	local h = part.Size / 2
	return math.abs(lp.X) <= h.X and math.abs(lp.Y) <= h.Y and math.abs(lp.Z) <= h.Z
end

local function hrpPosition(player: Player): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- Tranche l'issue d'UNE game (idempotent hors EXPÉDITION / après résolution).
local function resolveGame(g: Games.Game)
	if not g.active or g.phase ~= GamePhase.EXPEDITION then
		return
	end
	local exit = g.exitPortal
	local participants = Games.connectedParticipants(g)
	local alive, downed, aliveAtExit = 0, 0, 0
	for _, player in ipairs(participants) do
		local status = PlayerStateService.getStatus(player)
		if status == "ALIVE" then
			alive += 1
			if exit then
				local pos = hrpPosition(player)
				if pos and isInside(exit, pos) then
					aliveAtExit += 1
				end
			end
		elseif status == "DOWNED" then
			downed += 1
		end
	end

	local issue = MatchEndCore.resolve({
		players = #participants,
		alive = alive,
		downed = downed,
		aliveAtExit = aliveAtExit,
		chronoLeft = g.chronoLeft,
	})
	if issue then
		g.issue = issue
		Games.setPhase(g, GamePhase.SCORING)
	end
end

-- Compte l'instant + tranche pour CHAQUE game active (concurrentes indépendantes).
local function resolveNow()
	for _, g in ipairs(Games.all()) do
		resolveGame(g)
	end
end

function MatchResolver.start()
	-- Immédiat sur tout changement d'état (mort/relève/extraction) : wipe & « dernier vivant sorti » sans délai.
	PlayerStateService.onChanged(resolveNow)

	-- Cadence fixe : présence au portail (déplacement continu, pas un event) + chrono. Throttlée (perf).
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= Config.Expedition.RESOLVE_TICK then
			since = 0
			resolveNow()
		end
	end)
end

return MatchResolver
