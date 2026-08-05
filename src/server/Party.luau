--!strict
-- PROJET EXPEDITION — Party (brique 3, design §4) : le CARNET d'équipe. Deux implémentations DERRIÈRE LA MÊME
-- interface (Env, ⛔ zéro IsStudio dispersé) :
--   LOCAL  (Studio / flag off) : en mémoire, un seul serveur -> team + UI testables en dev live.
--   LIVE   (publié + flag on)  : MemoryStore HashMap cross-serveur (record par partyId + index user->party).
-- Le regroupement est en PULL (« Rejoindre mon équipe » lit le carnet et se téléporte) : pas de
-- MessagingService. La logique pure de membership (cap 4, invariants) vit dans PartyCore (source unique).
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local PartyCore = require(ReplicatedStorage.Shared.Core.PartyCore)
local Env = require(script.Parent.Env)

local Party = {}

export type Game = { accessCode: string, privateServerId: string, dest: string, phase: string }
export type Record = {
	partyId: string,
	members: { number },
	currentGame: Game?,
	hubJob: string?, -- jobId d'une instance Hub où un membre est présent (cible du regroupement Hub, best-effort)
}

-- ===== Mode LOCAL (mémoire, un serveur) =====
local localParties: { [string]: Record } = {}
local localUserParty: { [number]: string } = {}

-- ===== Mode LIVE (MemoryStore) =====
local mapRef: MemoryStoreHashMap? = nil
local function hashMap(): MemoryStoreHashMap
	if not mapRef then
		mapRef = MemoryStoreService:GetHashMap(Config.Party.memoryStoreName)
	end
	return mapRef :: MemoryStoreHashMap
end
local TTL = Config.Party.recordTtlSeconds
local function pkey(partyId: string): string
	return "p:" .. partyId
end
local function ukey(userId: number): string
	return "u:" .. userId
end

local function newId(): string
	return HttpService:GenerateGUID(false)
end

-- --- Lecture : la party d'un joueur (nil si aucune) ---
function Party.of(userId: number): Record?
	if Env.isLive() then
		local ok, partyId = pcall(function()
			return hashMap():GetAsync(ukey(userId))
		end)
		if not ok or type(partyId) ~= "string" then
			return nil
		end
		local ok2, rec = pcall(function()
			return hashMap():GetAsync(pkey(partyId))
		end)
		return if ok2 and type(rec) == "table" then rec :: Record else nil
	else
		local partyId = localUserParty[userId]
		return if partyId then localParties[partyId] else nil
	end
end

-- --- Lecture directe par partyId (pour pousser l'état aux membres après une mutation) ---
function Party.get(partyId: string): Record?
	if Env.isLive() then
		local ok, rec = pcall(function()
			return hashMap():GetAsync(pkey(partyId))
		end)
		return if ok and type(rec) == "table" then rec :: Record else nil
	else
		return localParties[partyId]
	end
end

-- --- Création : le joueur crée sa party (devient membre) ---
function Party.create(userId: number): Record
	local existing = Party.of(userId)
	if existing then
		return existing
	end
	local rec: Record = { partyId = newId(), members = { userId }, currentGame = nil }
	if Env.isLive() then
		pcall(function()
			hashMap():SetAsync(pkey(rec.partyId), rec, TTL)
			hashMap():SetAsync(ukey(userId), rec.partyId, TTL)
		end)
	else
		localParties[rec.partyId] = rec
		localUserParty[userId] = rec.partyId
	end
	return rec
end

-- --- Rejoindre : ajoute `userId` à la party `partyId` (cap PartyCore). false si pleine/introuvable ---
function Party.join(partyId: string, userId: number): boolean
	if Env.isLive() then
		local joined = false
		pcall(function()
			hashMap():UpdateAsync(pkey(partyId), function(old: Record?): Record?
				if not old then
					return nil
				end
				if not PartyCore.canJoin(old.members, userId) then
					return nil -- annule (plein ou déjà membre)
				end
				old.members = PartyCore.add(old.members, userId)
				joined = true
				return old
			end, TTL)
		end)
		if joined then
			pcall(function()
				hashMap():SetAsync(ukey(userId), partyId, TTL)
			end)
		end
		return joined
	else
		local rec = localParties[partyId]
		if not rec or not PartyCore.canJoin(rec.members, userId) then
			return false
		end
		rec.members = PartyCore.add(rec.members, userId)
		localUserParty[userId] = partyId
		return true
	end
end

-- --- Quitter : retire le joueur ; dissout la party si vide OU s'il ne reste qu'UN membre (⛔ on ne reste
-- jamais SEUL dans une équipe : une équipe de 1 = solo). Renvoie l'userId du membre resté seul et dissous
-- (nil sinon), pour que l'appelant rafraîchisse son UI. ---
function Party.leave(userId: number): number?
	local rec = Party.of(userId)
	if not rec then
		return nil
	end
	local partyId = rec.partyId
	if Env.isLive() then
		local orphan: number? = nil
		pcall(function()
			hashMap():RemoveAsync(ukey(userId))
			hashMap():UpdateAsync(pkey(partyId), function(old: Record?): Record?
				if not old then
					return nil
				end
				old.members = PartyCore.remove(old.members, userId)
				if #old.members <= 1 then
					orphan = old.members[1] -- le dernier membre (s'il existe) devient solo
					return nil -- vide/solo -> supprime l'enregistrement
				end
				return old
			end, TTL)
		end)
		if orphan then
			pcall(function()
				hashMap():RemoveAsync(ukey(orphan))
			end)
		end
		return orphan
	else
		localUserParty[userId] = nil
		rec.members = PartyCore.remove(rec.members, userId)
		local orphan: number? = nil
		if #rec.members == 1 then
			orphan = rec.members[1]
			localUserParty[orphan] = nil
			rec.members = {}
		end
		if #rec.members == 0 then
			localParties[partyId] = nil
		end
		return orphan
	end
end

-- --- Partie en cours de l'équipe (référent) ---
local function mutate(partyId: string, fn: (Record) -> ())
	if Env.isLive() then
		pcall(function()
			hashMap():UpdateAsync(pkey(partyId), function(old: Record?): Record?
				if not old then
					return nil
				end
				fn(old)
				return old
			end, TTL)
		end)
	else
		local rec = localParties[partyId]
		if rec then
			fn(rec)
		end
	end
end

function Party.setCurrentGame(partyId: string, game: Game)
	mutate(partyId, function(rec)
		rec.currentGame = game
	end)
end

function Party.setPhase(partyId: string, phase: string)
	mutate(partyId, function(rec)
		if rec.currentGame then
			rec.currentGame.phase = phase
		end
	end)
end

function Party.clearCurrentGame(partyId: string)
	mutate(partyId, function(rec)
		rec.currentGame = nil
	end)
end

-- Mémorise l'instance Hub où un membre se trouve (cible best-effort du regroupement « Rejoindre » au Hub).
function Party.setHubJob(partyId: string, jobId: string)
	mutate(partyId, function(rec)
		rec.hubJob = jobId
	end)
end

-- Joueurs (Player) connectés À CE SERVEUR membres de la party (pour téléporter ensemble).
function Party.connectedMembers(rec: Record): { Player }
	local out: { Player } = {}
	for _, id in ipairs(rec.members) do
		local p = Players:GetPlayerByUserId(id)
		if p then
			out[#out + 1] = p
		end
	end
	return out
end

-- Nettoyage LOCAL au départ d'un joueur (le TTL s'en charge en LIVE).
function Party.start()
	Players.PlayerRemoving:Connect(function(player: Player)
		if not Env.isLive() then
			Party.leave(player.UserId)
		end
	end)
end

return Party
