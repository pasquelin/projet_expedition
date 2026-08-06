--!strict
-- PROJET EXPEDITION — PlayerStateService : machine d'états joueur (CORE §2.2) via PlayerStateCore (pur).
-- Autorité serveur. BUDGET DE VIES (CORE §2.2) : en EXPÉDITION, une mort réelle consomme une vie ->
-- respawn au CAMP (Games, par-game) tant qu'il en reste, sinon SPECTATEUR figé. Le butin porté est toujours
-- lâché AU SOL là où on meurt (récupérable). Chemin BLESSÉ : ALIVE -(HP=0)-> DOWNED -(timeout)-> mort ;
-- DOWNED -(relève)-> ALIVE (la relève ne coûte pas de vie). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local PlayerStateCore = require(ReplicatedStorage.Shared.Core.PlayerStateCore)
local LivesCore = require(ReplicatedStorage.Shared.Core.LivesCore)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local MatchEndCore = require(ReplicatedStorage.Shared.Core.MatchEndCore)
local Games = require(script.Parent.Games)
local CarryService = require(script.Parent.CarryService)
local MovementAuthority = require(script.Parent.MovementAuthority)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)
local Notify = require(script.Parent.Notify)

local PlayerStateService = {}

type PlayerRecord = { status: string, downedUntil: number? }

local records: { [Player]: PlayerRecord } = {}
local downedToken: { [Player]: number } = {} -- annule le timer BLESSÉ->MORT si relevé
local changedListeners: { () -> () } = {}

local function ensure(player: Player): PlayerRecord
	local rec = records[player]
	if not rec then
		rec = { status = "ALIVE" }
		records[player] = rec
	end
	return rec
end

-- Diffuse le statut. ⛔ CIBLÉ SUR LA GAME (comme tout état de partie, cf. en-tête de Games) : en brique 2
-- plusieurs parties tournent dans le même serveur, et un spectateur qui recevrait les statuts d'une AUTRE
-- game finirait par suivre un joueur d'une autre carte. Hors game (bac à sable / Hub), seul l'intéressé est
-- concerné (son propre toast).
local function broadcast(player: Player)
	local payload = { userId = player.UserId, status = ensure(player).status }
	local g = Games.ofPlayer(player)
	if g then
		Games.fireToGame(g, "PlayerState", payload)
	else
		Net.event("PlayerState"):FireClient(player, payload)
	end
	for _, fn in ipairs(changedListeners) do
		fn()
	end
end

function PlayerStateService.getStatus(player: Player): string
	return ensure(player).status
end

-- Statuts de tous les joueurs présents (ordre indifférent : allResolved est ordre-indépendant).
function PlayerStateService.allStatuses(): { string }
	local out: { string } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		out[#out + 1] = ensure(player).status
	end
	return out
end

-- S'abonne aux changements d'état (appelé après chaque diffusion). Sert à MatchResolver (fin de partie).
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
-- puis téléport au camp de la game. Uniforme et robuste (pas de require croisé DamageService).
local function respawnAtCamp(player: Player, campCFrame: CFrame?)
	player:LoadCharacter()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if campCFrame and root and root:IsA("BasePart") then
		root.CFrame = campCFrame
	end
end

-- Ce joueur a-t-il déjà quitté la carte (mort ou sorti) ? Garde d'idempotence partagée par la mort et la
-- sortie — même partition que MatchEndCore.isResolved, appliquée à l'enregistrement serveur.
local function hasLeft(rec: PlayerRecord): boolean
	return MatchEndCore.isResolved(rec.status)
end

-- Passage spectateur (DEAD -> SPECTATING) + diffusion.
local function toSpectator(player: Player, rec: PlayerRecord)
	records[player] = PlayerStateCore.transition(rec, "DIED", 0)
	broadcast(player)
	records[player] = PlayerStateCore.transition(records[player], "SPECTATE", 0)
	broadcast(player)
end

-- SÉQUENCE UNIQUE « ce joueur quitte la carte » (⛔ zéro duplication) : vies épuisées ET sortie volontaire
-- par le portail y passent. Spectateur + figé sur place, sans mort moteur (donc aucun auto-respawn).
-- L'appelant garde ce qui lui est propre (le Notify, le drapeau `exited` de la game).
local function retire(player: Player, rec: PlayerRecord)
	toSpectator(player, rec)
	freeze(player)
end

-- Mort réelle (chute / plus tard pièges). En EXPÉDITION : consomme une VIE (respawn camp) ou passe
-- spectateur si épuisées (CORE §2.2). Le butin porté est TOUJOURS lâché au sol là où on meurt (récupérable).
local function applyDeath(player: Player)
	local rec = ensure(player)
	if hasLeft(rec) then
		return
	end
	CarryService.drop(player) -- l'objet porté retombe au sol là où on meurt (R-GD-82 ; récupérable)

	local g = Games.ofPlayer(player)
	local inExpedition = g ~= nil
		and g.phase == GamePhase.EXPEDITION
		and g.active
		and g.participants[player] == true

	if inExpedition then
		local game = g :: Games.Game
		game.deaths += 1 -- morts comptées PAR GAME (pour le score)
		local res = LivesCore.onDeath(game.lives[player] or 0)
		game.lives[player] = res.livesLeft
		if res.respawn then
			Notify.to(player, "notice_fell", { lives = res.livesLeft })
			respawnAtCamp(player, game.campCFrame) -- onCharacter remet ALIVE + Vie pleine ; puis téléport au camp
			return
		end
		retire(player, rec) -- vies épuisées : spectateur figé, SANS mort moteur (pas d'auto-respawn)
		Notify.to(player, "notice_lives_out")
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

-- SORTIE par le portail (§1.4 amendé) : le joueur quitte la carte de son plein gré. Ni mort, ni vie
-- consommée, aucun malus — il devient SPECTATEUR de ceux qui restent et demeure membre de la game (il aura
-- l'écran de fin). Ce qu'il portait retombe au sol (il ne l'a pas mis dans le coffre : c'est perdu pour
-- l'équipe, comme s'il l'avait lâché). Idempotent. Autorité serveur.
function PlayerStateService.exit(player: Player)
	local rec = ensure(player)
	if hasLeft(rec) then
		return -- déjà sorti (ou mort)
	end
	CarryService.drop(player)
	retire(player, rec)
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
