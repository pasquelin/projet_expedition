--!strict
-- PROJET EXPEDITION — PlayerStateService : machine d'états joueur (doc §4.4) via PlayerStateCore (pur).
-- Autorité serveur. AUCUN respawn (R-GD-16). États exercés en P0 : ALIVE -(extraction)-> EXTRACTED ;
-- ALIVE -(fin d'effondrement, non extrait)-> DEAD -> SPECTATING. À la mort : la statue retombe et le
-- sac est perdu (le sécurisé, lui, survit — R-GD-46). NB : le chemin DOWNED/kits n'a AUCUN déclencheur
-- organique en P0 (S2-08 : pas d'ennemis/dégâts) -> ReviveService déféré. Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerStateCore = require(ReplicatedStorage.Shared.P0Core.PlayerStateCore)
local GamePhaseP0 = require(ReplicatedStorage.Shared.Declarations.GamePhaseP0)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local InventoryService = require(script.Parent.InventoryService)

local PlayerStateService = {}

type PlayerRecord = { status: string, downedUntil: number? }

local records: { [Player]: PlayerRecord } = {}
local deaths = 0

local function ensure(player: Player): PlayerRecord
	local rec = records[player]
	if not rec then
		rec = { status = "ALIVE" }
		records[player] = rec
	end
	return rec
end

local function broadcast(player: Player)
	Net.event("PlayerState")
		:FireAllClients({ userId = player.UserId, status = ensure(player).status })
end

function PlayerStateService.getStatus(player: Player): string
	return ensure(player).status
end

function PlayerStateService.deaths(): number
	return deaths
end

-- Mort (effondrement / chute) : lâche le portage, perd le sac (non sécurisé), DEAD -> SPECTATING.
local function applyDeath(player: Player)
	local rec = ensure(player)
	if rec.status == "DEAD" or rec.status == "SPECTATING" or rec.status == "EXTRACTED" then
		return
	end
	CarryService.drop(player)
	InventoryService.clearBag(player)
	records[player] = PlayerStateCore.transition(rec, "DIED", 0)
	deaths += 1
	broadcast(player)
	records[player] = PlayerStateCore.transition(records[player], "SPECTATE", 0)
	broadcast(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Health = 0
	end
end

-- Extraction volontaire (R-GD-45) : ALIVE -> EXTRACTED, gèle le personnage (repli assuré).
function PlayerStateService.extract(player: Player): boolean
	local rec = ensure(player)
	if rec.status ~= "ALIVE" then
		return false
	end
	records[player] = PlayerStateCore.transition(rec, "EXTRACT", 0)
	broadcast(player)
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.PlatformStand = true
	end
	return true
end

function PlayerStateService.start()
	-- Fin d'effondrement (phase SCORING) : tout joueur encore ALIVE est laissé pour compte (DEAD).
	-- S'abonne AVANT ScoreService pour que `deaths` soit figé quand le score se calcule.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhaseP0.SCORING then
			for _, player in ipairs(Players:GetPlayers()) do
				if ensure(player).status == "ALIVE" then
					applyDeath(player)
				end
			end
		end
	end)

	local function bindPlayer(player: Player)
		ensure(player)
		broadcast(player)
		player.CharacterAdded:Connect(function(char)
			local humanoid = char:WaitForChild("Humanoid") :: Humanoid
			humanoid.Died:Connect(function()
				applyDeath(player) -- toute mort (ex. chute) -> DEAD (pas de DOWNED en P0)
			end)
		end)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		records[player] = nil
	end)
end

return PlayerStateService
