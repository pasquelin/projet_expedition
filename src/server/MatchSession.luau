--!strict
-- PROJET EXPEDITION — MatchSession : ÉTAT de la partie EN COURS (autorité serveur R-GD-19). Un seul match
-- par serveur (brique 2). Contient : participants (photo d'équipe), monde, camp (respawn), portail de sortie,
-- budget de VIES par joueur, CHRONO (tick + broadcast), et l'ISSUE de fin (§1.4). Écrit par ExpeditionStart
-- (armement) + PlayerStateService (vies) + MatchResolver (issue) ; lu par tous. Runtime : require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local MatchSession = {}

local active = false
local dest = ""
local campCFrame: CFrame? = nil
local exitPortal: BasePart? = nil
local participants: { [Player]: boolean } = {}
local lives: { [Player]: number } = {}
local chronoLeft = 0
local chronoToken = 0
local issue: string? = nil

function MatchSession.isActive(): boolean
	return active
end
function MatchSession.getDest(): string
	return dest
end
function MatchSession.getCampCFrame(): CFrame?
	return campCFrame
end
function MatchSession.getExitPortal(): BasePart?
	return exitPortal
end
function MatchSession.getChronoLeft(): number
	return chronoLeft
end
function MatchSession.getIssue(): string?
	return issue
end
function MatchSession.setIssue(i: string)
	issue = i
end
function MatchSession.isParticipant(player: Player): boolean
	return participants[player] == true
end
function MatchSession.livesOf(player: Player): number
	return lives[player] or 0
end
function MatchSession.setLives(player: Player, n: number)
	lives[player] = n
end

-- Participants encore connectés (l'équipe photographiée au lancement, moins les partis).
function MatchSession.connectedParticipants(): { Player }
	local out: { Player } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if participants[player] then
			out[#out + 1] = player
		end
	end
	return out
end

type ArmOpts = {
	team: { { player: Player, dest: string } },
	dest: string,
	campCFrame: CFrame?,
	exitPortal: BasePart?,
	lives: number,
}

-- Ouvre une session (état seul — le CHRONO démarre après l'intro via startChrono). Photo de l'équipe + vies.
function MatchSession.arm(opts: ArmOpts)
	active = true
	issue = nil
	dest = opts.dest
	campCFrame = opts.campCFrame
	exitPortal = opts.exitPortal
	participants = {}
	lives = {}
	for _, member in ipairs(opts.team) do
		participants[member.player] = true
		lives[member.player] = opts.lives
	end
end

-- Démarre le chrono (après l'intro). Diffuse chaque seconde ; à 0 diffuse 0 et laisse le résolveur trancher.
function MatchSession.startChrono(seconds: number)
	chronoToken += 1
	local myToken = chronoToken
	chronoLeft = seconds
	task.spawn(function()
		while active and chronoToken == myToken do
			Net.event("Chrono"):FireAllClients({ seconds = chronoLeft })
			if chronoLeft <= 0 then
				return
			end
			task.wait(1)
			chronoLeft -= 1
		end
	end)
end

-- Ferme la session (retour Hub / nouvelle partie) : invalide le chrono et oublie l'état.
function MatchSession.disarm()
	active = false
	issue = nil
	chronoToken += 1
	participants = {}
	lives = {}
	campCFrame = nil
	exitPortal = nil
	dest = ""
end

function MatchSession.start()
	-- Un participant qui quitte sort de la photo (sinon il fausse les comptes de fin).
	Players.PlayerRemoving:Connect(function(player: Player)
		participants[player] = nil
		lives[player] = nil
	end)
end

return MatchSession
