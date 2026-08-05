--!strict
-- PROJET EXPEDITION — PlayerStateService : machine d'états joueur (CORE §2.2) via PlayerStateCore (pur).
-- Autorité serveur. BUDGET DE VIES (CORE §2.2) : en EXPÉDITION, une mort réelle consomme une vie ->
-- respawn au CAMP (MatchSession) tant qu'il en reste, sinon SPECTATEUR figé. Le butin porté est toujours
-- lâché AU SOL là où on meurt (récupérable). Chemin BLESSÉ : ALIVE -(HP=0)-> DOWNED -(timeout)-> mort ;
-- DOWNED -(relève)-> ALIVE (la relève ne coûte pas de vie). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerStateCore = require(ReplicatedStorage.Shared.Core.PlayerStateCore)
local LivesCore = require(ReplicatedStorage.Shared.Core.LivesCore)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local MatchController = require(script.Parent.MatchController)
local MatchSession = require(script.Parent.MatchSession)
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

-- Fige un joueur sur place (spectateur définitif) SANS mort moteur (donc aucun auto-respawn) : ancre le HRP.
local function freeze(player: Player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.Anchored = true
	end
end

-- Réapparition au CAMP (CORE §2.2) : LoadCharacter (les hooks onCharacter remettent ALIVE + Vie pleine),
-- puis téléport au camp de la session. Uniforme et robuste (pas de require croisé DamageService).
local function respawnAtCamp(player: Player)
	player:LoadCharacter()
	local cf = MatchSession.getCampCFrame()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if cf and root and root:IsA("BasePart") then
		root.CFrame = cf
	end
end

-- Passage spectateur (DEAD -> SPECTATING) + diffusion.
local function toSpectator(player: Player, rec: PlayerRecord)
	records[player] = PlayerStateCore.transition(rec, "DIED", 0)
	broadcast(player)
	records[player] = PlayerStateCore.transition(records[player], "SPECTATE", 0)
	broadcast(player)
end

-- Mort réelle (chute / plus tard pièges). En EXPÉDITION : consomme une VIE (respawn camp) ou passe
-- spectateur si épuisées (CORE §2.2). Le butin porté est TOUJOURS lâché au sol là où on meurt (récupérable).
local function applyDeath(player: Player)
	local rec = ensure(player)
	if rec.status == "DEAD" or rec.status == "SPECTATING" or rec.status == "EXTRACTED" then
		return
	end
	CarryService.drop(player) -- l'objet porté retombe au sol là où on meurt (R-GD-82 ; récupérable)
	deaths += 1

	local inExpedition = MatchController.getPhase() == GamePhase.EXPEDITION
		and MatchSession.isActive()
		and MatchSession.isParticipant(player)

	if inExpedition then
		local res = LivesCore.onDeath(MatchSession.livesOf(player))
		MatchSession.setLives(player, res.livesLeft)
		if res.respawn then
			Net.event("Notice"):FireClient(
				player,
				{ text = "Tu es tombé — respawn au camp (" .. res.livesLeft .. " vies)" }
			)
			respawnAtCamp(player) -- onCharacter remet ALIVE + Vie pleine ; puis téléport au camp
			return
		end
		toSpectator(player, rec)
		freeze(player) -- vies épuisées : spectateur figé, SANS mort moteur (pas d'auto-respawn)
		Net.event("Notice")
			:FireClient(player, { text = "Vies épuisées — tu observes l'équipe." })
		return
	end

	-- Hors expédition (bac à sable / Hub) : comportement historique (DEAD -> SPECTATING + mort moteur).
	toSpectator(player, rec)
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
	-- (Plus de « kill des ALIVE au SCORING » : la fin passe par les 3 issues, MatchResolver. Les vivants
	-- qui s'extraient valident le score ; les autres restent tels quels.)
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
