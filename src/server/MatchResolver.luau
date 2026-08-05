--!strict
-- PROJET EXPEDITION — MatchResolver : décide la FIN de partie (CORE §1.4) pendant l'EXPÉDITION. À chaque
-- changement d'état joueur ET à cadence fixe (présence au PORTAIL DE SORTIE + chrono), compte alive/downed/
-- aliveAtExit, lit le chrono de MatchSession, puis MatchEndCore.resolve (pur) tranche l'issue. Dès qu'une
-- issue tombe : MatchSession.setIssue + phase -> SCORING (ScoreService calcule). Autorité serveur. Require instance.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local MatchController = require(script.Parent.MatchController)
local MatchSession = require(script.Parent.MatchSession)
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

-- Compte l'instant + tranche. Ne fait rien hors EXPÉDITION (idempotent après résolution).
local function resolveNow()
	if not MatchSession.isActive() or MatchController.getPhase() ~= GamePhase.EXPEDITION then
		return
	end
	local exit = MatchSession.getExitPortal()
	local participants = MatchSession.connectedParticipants()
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
		chronoLeft = MatchSession.getChronoLeft(),
	})
	if issue then
		MatchSession.setIssue(issue)
		MatchController.setPhase(GamePhase.SCORING)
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
