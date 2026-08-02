--!strict
-- PROJET EXPEDITION — PlayerStateService : machine d'états joueur (doc §4.4) via PlayerStateCore (pur).
-- Autorité serveur. AUCUN respawn (R-GD-16). États exercés : ALIVE -(extraction)-> EXTRACTED ;
-- ALIVE -(fin d'effondrement, non extrait)-> DEAD -> SPECTATING. À la mort : la statue retombe et le
-- sac est perdu (le sécurisé, lui, survit — R-GD-46). NB : le chemin DOWNED/kits n'a AUCUN déclencheur
-- organique (S2-08 : pas d'ennemis/dégâts) -> ReviveService déféré. Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerStateCore = require(ReplicatedStorage.Shared.Core.PlayerStateCore)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local MatchController = require(script.Parent.MatchController)
local CarryService = require(script.Parent.CarryService)
local MovementAuthority = require(script.Parent.MovementAuthority)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)

local PlayerStateService = {}

type PlayerRecord = { status: string, downedUntil: number? }

local records: { [Player]: PlayerRecord } = {}
local downedToken: { [Player]: number } = {} -- annule le timer BLESSÉ->MORT si relevé
local deaths = 0
local changedListeners: { () -> () } = {}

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
	for _, fn in ipairs(changedListeners) do
		fn()
	end
end

function PlayerStateService.getStatus(player: Player): string
	return ensure(player).status
end

function PlayerStateService.deaths(): number
	return deaths
end

-- Statuts de tous les joueurs présents (ordre indifférent : allResolved est ordre-indépendant).
function PlayerStateService.allStatuses(): { string }
	local out: { string } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		out[#out + 1] = ensure(player).status
	end
	return out
end

-- S'abonne aux changements d'état (appelé après chaque diffusion). Sert à PlayLoop (fin de partie).
function PlayerStateService.onChanged(fn: () -> ())
	table.insert(changedListeners, fn)
end

-- Mort (effondrement / chute) : lâche le portage, perd le sac (non sécurisé), DEAD -> SPECTATING.
local function applyDeath(player: Player)
	local rec = ensure(player)
	if rec.status == "DEAD" or rec.status == "SPECTATING" or rec.status == "EXTRACTED" then
		return
	end
	CarryService.drop(player) -- l'objet porté retombe au sol (R-GD-82 ; plus de sac)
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

-- BLESSÉ (§4.4, R-GD-74) : ALIVE -> DOWNED. Le porté retombe, le joueur rampe (attribut Downed lu par
-- MovementAuthority). Fenêtre de sauvetage : au bout de DOWNED_SECONDS sans relève -> MORT. Le jeton
-- annule le timer si le joueur est relevé entre-temps (kits, tranche 2).
function PlayerStateService.down(player: Player)
	local rec = ensure(player)
	if rec.status ~= "ALIVE" then
		return
	end
	CarryService.drop(player) -- BLESSÉ ne porte plus (§4.4)
	records[player] = PlayerStateCore.transition(rec, "HP_ZERO", os.clock())
	broadcast(player)
	local char = player.Character
	if char then
		char:SetAttribute(Attr.Downed, true)
		MovementAuthority.apply(char)
	end
	downedToken[player] = (downedToken[player] or 0) + 1
	local myToken = downedToken[player]
	task.delay(PlayerStateCore.DOWNED_SECONDS, function()
		if downedToken[player] == myToken and ensure(player).status == "DOWNED" then
			applyDeath(player) -- fenêtre écoulée -> MORT (R-GD-74)
		end
	end)
end

-- Relève (R-GD-48, kits) : DOWNED -> ALIVE. Efface Downed (fin de la rampe), annule le timer
-- BLESSÉ->MORT. La restauration de la Vie est faite par l'orchestrateur (ReviveService + DamageService).
function PlayerStateService.revive(player: Player)
	local rec = ensure(player)
	if rec.status ~= "DOWNED" then
		return
	end
	records[player] = PlayerStateCore.transition(rec, "REVIVED", os.clock())
	downedToken[player] = (downedToken[player] or 0) + 1 -- annule le timer en vol
	local char = player.Character
	if char then
		char:SetAttribute(Attr.Downed, nil)
		MovementAuthority.apply(char)
	end
	broadcast(player)
end

-- Extraction volontaire (R-GD-45) : ALIVE -> EXTRACTED. NE PAS utiliser PlatformStand (ragdoll ->
-- le perso s'enfonce/se bloque). Le gel réel + vue spectateur du vrai jeu seront gérés par un
-- SpectatorController dédié. En bac à sable, l'extraction ne fige pas (ExtractionService ne l'appelle pas).
function PlayerStateService.extract(player: Player): boolean
	local rec = ensure(player)
	if rec.status ~= "ALIVE" then
		return false
	end
	records[player] = PlayerStateCore.transition(rec, "EXTRACT", 0)
	broadcast(player)
	return true
end

function PlayerStateService.start()
	-- Fin d'effondrement (phase SCORING) : tout joueur encore ALIVE est laissé pour compte (DEAD).
	-- S'abonne AVANT ScoreService pour que `deaths` soit figé quand le score se calcule.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.SCORING then
			for _, player in ipairs(Players:GetPlayers()) do
				if ensure(player).status == "ALIVE" then
					applyDeath(player)
				end
			end
		end
	end)

	PlayerLifecycle.onCharacter(function(player: Player, char: Model)
		-- Respawn (banc de test) : le personnage revient VIVANT, jamais BLESSÉ ; invalide un timer
		-- BLESSÉ->MORT encore en vol et efface l'attribut Downed (rampe).
		records[player] = { status = "ALIVE" }
		downedToken[player] = (downedToken[player] or 0) + 1
		char:SetAttribute(Attr.Downed, nil)
		broadcast(player)
		local humanoid = char:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			applyDeath(player) -- mort directe (effondrement, HP moteur) -> DEAD ; la chute passe par down()
		end)
	end)
	PlayerLifecycle.onRemoving(function(player)
		records[player] = nil
		downedToken[player] = nil
	end)
end

return PlayerStateService
