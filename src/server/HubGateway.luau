--!strict
-- PROJET EXPEDITION — HubGateway (brique 3, design §6/§7) : porte d'entrée des portails côté serveur HUB.
-- La DÉCISION (PartyRouteCore) est IDENTIQUE en LIVE et LOCAL ; seul le TRANSPORT diffère :
--   LIVE  : réserve un serveur MATCH + téléporte (Transport). LOCAL : PrepFlow.enter dans le même serveur
--   (comportement brique 2). Donc référent/popups/join/leave sont TESTABLES en Studio. Autorité serveur.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local PartyRouteCore = require(ReplicatedStorage.Shared.Core.PartyRouteCore)
local Party = require(script.Parent.Party)
local Transport = require(script.Parent.Transport)
local Env = require(script.Parent.Env)
local PrepFlow = require(script.Parent.PrepFlow)
local MatchController = require(script.Parent.MatchController)

local HubGateway = {}

local pendingPortal: { [number]: string } = {} -- userId -> map visée (résolution de popup)
local localActiveParty: string? = nil -- LOCAL : la party dont la partie tourne dans CE serveur (1 match à la fois)
local playerDest: { [number]: string } = {} -- LOCAL : map où chaque joueur se trouve (patch invite-depuis-prépa)

local function noticeTo(player: Player, text: string)
	Net.event("Notice"):FireClient(player, { text = text })
end

-- Diffuse l'état d'équipe (roster + phase) au client d'un joueur (PartyHud).
local function pushState(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	local rec = Party.of(userId)
	Net.event("PartyState"):FireClient(player, {
		partyId = if rec then rec.partyId else "",
		members = if rec then rec.members else {},
		phase = if rec and rec.currentGame then rec.currentGame.phase else "",
	})
end

local function pushToParty(partyId: string?)
	if not partyId then
		return
	end
	local rec = Party.get(partyId)
	if not rec then
		return
	end
	for _, id in ipairs(rec.members) do
		pushState(id)
	end
end

-- Un joueur vient de rejoindre une équipe (accept d'invite en LOCAL, ou arrivée par LaunchData en LIVE) : il
-- est ajouté au carnet mais ⛔ JAMAIS téléporté dans un match en cours — il ATTEND au Hub. On l'informe, et
-- il rejoindra via « Rejoindre mon équipe » quand l'équipe sera en préparation / de retour (règle onRejoin).
local function noticeJoinedTeam(player: Player)
	local rec = Party.of(player.UserId)
	local g = rec and rec.currentGame
	if g and g.phase == GamePhase.EXPEDITION then
		noticeTo(
			player,
			"Tu as rejoint l'équipe — elle est en expédition. Tu la rejoindras à son retour (« Rejoindre mon équipe »)."
		)
	else
		noticeTo(
			player,
			"Tu as rejoint l'équipe. Utilise « Rejoindre mon équipe » pour la retrouver."
		)
	end
end

-- TRANSPORT « aller en préparation sur `dest` » : LIVE réserve+téléporte ; LOCAL entre dans le sas local.
local function goToPrep(players: { Player }, dest: string, rec: Party.Record?)
	if Env.isLive() then
		local reservation = Transport.reserveMatch(dest)
		if not reservation then
			for _, p in ipairs(players) do
				noticeTo(p, "Serveur indisponible, réessaie.") -- cas X1
			end
			return
		end
		if rec then
			Party.setCurrentGame(rec.partyId, {
				accessCode = reservation.accessCode,
				privateServerId = reservation.privateServerId,
				dest = dest,
				phase = GamePhase.PREPARATION,
			})
			pushToParty(rec.partyId)
		end
		Transport.sendToMatch(players, reservation.accessCode, {
			partyId = if rec then rec.partyId else nil,
			accessCode = reservation.accessCode,
			dest = dest,
		})
	else
		if rec then
			Party.setCurrentGame(rec.partyId, {
				accessCode = "",
				privateServerId = "",
				dest = dest,
				phase = GamePhase.PREPARATION,
			})
			localActiveParty = rec.partyId
			pushToParty(rec.partyId)
		end
		for _, p in ipairs(players) do
			playerDest[p.UserId] = dest -- mémorise la map en cours (patch invite-depuis-prépa)
			PrepFlow.enter(p, dest) -- brique 2 : sas de préparation dans le même serveur
		end
	end
end

-- Décision + exécution quand un joueur entre dans un portail de monde `dest`.
function HubGateway.enterPortal(player: Player, dest: string)
	local rec = Party.of(player.UserId)
	local inParty = rec ~= nil
	local gameState: PartyRouteCore.GameState = if rec and rec.currentGame
		then rec.currentGame.phase :: any
		else "NONE"
	local sameMap = rec ~= nil and rec.currentGame ~= nil and rec.currentGame.dest == dest
	local action = PartyRouteCore.decide(inParty, gameState, sameMap)

	if action == "GO_SOLO" or action == "GO_REFERENT" then
		goToPrep({ player }, dest, rec)
	elseif action == "JOIN_PREP" then
		local g = (rec :: Party.Record).currentGame :: Party.Game
		goToPrep({ player }, g.dest, rec) -- rejoint l'équipe sur SA map
	elseif action == "WAIT" then
		noticeTo(player, "Ton équipe est déjà en expédition — attends qu'elle revienne.")
	else -- POPUP_JOIN_OR_LEAVE | POPUP_LEAVE_OR_CANCEL
		pendingPortal[player.UserId] = dest
		local kind = if action == "POPUP_JOIN_OR_LEAVE" then "JOIN_OR_LEAVE" else "LEAVE_OR_CANCEL"
		Net.event("PartyPopup"):FireClient(player, { kind = kind, dest = dest })
	end
end

-- Réponse du client au popup de portail.
local function onPortalChoice(player: Player, choice: string)
	local dest = pendingPortal[player.UserId]
	pendingPortal[player.UserId] = nil
	if not dest then
		return
	end
	local rec = Party.of(player.UserId)
	if choice == "JOIN" and rec and rec.currentGame then
		goToPrep({ player }, rec.currentGame.dest, rec) -- rejoint l'équipe sur SA map
	elseif choice == "LEAVE" then
		local pid = if rec then rec.partyId else nil
		Party.leave(player.UserId) -- quitte l'équipe puis part seul sur la map visée
		pushToParty(pid)
		pushState(player.UserId)
		goToPrep({ player }, dest, nil)
	end -- CANCEL : rien
end

-- « Rejoindre mon équipe » : téléporte le joueur là où est son équipe (pull, lit le carnet).
local function onRejoin(player: Player)
	local rec = Party.of(player.UserId)
	if not rec then
		noticeTo(player, "Tu n'as pas d'équipe.")
		return
	end
	local g = rec.currentGame
	if g and g.phase == GamePhase.PREPARATION then
		if Env.isLive() then
			Transport.sendToMatch({ player }, g.accessCode, {
				partyId = rec.partyId,
				accessCode = g.accessCode,
				dest = g.dest,
			})
		else
			goToPrep({ player }, g.dest, rec) -- LOCAL : rejoint le sas local
		end
	elseif g and g.phase == GamePhase.EXPEDITION then
		noticeTo(player, "Ton équipe est en expédition — attends qu'elle revienne.")
	elseif Env.isLive() then
		-- Équipe au Hub : cible best-effort l'instance d'un coéquipier, sinon regroupement capacity-safe (X6).
		if rec.hubJob and rec.hubJob ~= "" and Transport.tryJoinInstance(player, rec.hubJob) then
			return
		end
		Transport.regroupToHub({ player })
	else
		noticeTo(player, "Ton équipe est déjà au Hub avec toi.")
	end
end

-- Arrivée sur le serveur HUB : invitation (LaunchData) -> rejoint l'équipe ; note l'instance Hub.
local function onArrival(player: Player)
	local joinedByInvite = false
	if Env.isLive() then
		local arr = Transport.readArrival(player)
		if arr.intent == "INVITE" and arr.partyId then
			-- L'invité atterrit TOUJOURS au Hub (les invites ne visent pas le serveur de match) : il rejoint le
			-- carnet et attend ici, même si l'équipe est en expédition. Aucun téléport vers le match en cours.
			joinedByInvite = Party.join(arr.partyId, player.UserId)
		end
	end
	local rec = Party.of(player.UserId)
	if rec then
		if Env.isLive() then
			Party.setHubJob(rec.partyId, game.JobId)
		end
		pushToParty(rec.partyId)
	end
	pushState(player.UserId)
	if joinedByInvite then
		noticeJoinedTeam(player)
	end
end

function HubGateway.start()
	Party.start()

	Net.event("ReqInvitePrep").OnServerEvent:Connect(function(player: Player)
		local rec = Party.of(player.UserId)
		if not rec then
			rec = Party.create(player.UserId) -- crée une équipe (de 1) pour pouvoir inviter
			if Env.isLive() then
				Party.setHubJob(rec.partyId, game.JobId)
			end
		end
		-- Patch (LOCAL) : si j'invite en étant DÉJÀ dans une prépa, enregistre la map de l'équipe -> les popups
		-- (autre map) marchent pour les invités (sans ça, la « partie en cours » resterait vide).
		if not Env.isLive() and not rec.currentGame and playerDest[player.UserId] then
			Party.setCurrentGame(rec.partyId, {
				accessCode = "",
				privateServerId = "",
				dest = playerDest[player.UserId],
				phase = GamePhase.PREPARATION,
			})
			localActiveParty = rec.partyId
		end
		pushState(player.UserId)
		-- LOCAL (Studio) : l'invite NATIVE ne marche pas -> on PROPOSE l'équipe aux autres joueurs du serveur
		-- (invitation « en serveur ») pour pouvoir tester la mécanique d'équipe avec plusieurs instances.
		if not Env.isLive() then
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= player and not Party.of(other.UserId) then
					Net.event("PartyInviteOffer")
						:FireClient(other, { fromName = player.DisplayName, partyId = rec.partyId })
				end
			end
		end
	end)
	Net.event("ReqAcceptInvite").OnServerEvent
		:Connect(function(player: Player, p: { partyId: string })
			if Party.join(p.partyId, player.UserId) then
				pushToParty(p.partyId)
				noticeJoinedTeam(player) -- ⛔ pas de téléport dans le match en cours : il attend au Hub
			else
				noticeTo(player, "Impossible de rejoindre l'équipe (pleine ou introuvable).")
			end
		end)
	Net.event("ReqLeaveParty").OnServerEvent:Connect(function(player: Player)
		local rec = Party.of(player.UserId)
		local pid = if rec then rec.partyId else nil
		Party.leave(player.UserId)
		pushToParty(pid)
		pushState(player.UserId)
	end)
	Net.event("ReqRejoinTeam").OnServerEvent:Connect(onRejoin)
	Net.event("ReqPortalChoice").OnServerEvent
		:Connect(function(player: Player, p: { choice: string })
			onPortalChoice(player, p.choice)
		end)

	Players.PlayerAdded:Connect(onArrival)
	for _, p in ipairs(Players:GetPlayers()) do
		onArrival(p)
	end

	-- Suivi de phase (LOCAL, 1 match à la fois) : flip EXPEDITION à l'entrée en expédition, efface à la fin
	-- (SCORING). On IGNORE PREPARATION/LOBBY (sinon on effacerait la partie qu'on vient d'ouvrir).
	MatchController.onPhase(function(phase: string)
		local pid = localActiveParty
		if not pid then
			return
		end
		if phase == GamePhase.EXPEDITION then
			Party.setPhase(pid, GamePhase.EXPEDITION)
			pushToParty(pid)
		elseif phase == GamePhase.SCORING then
			Party.clearCurrentGame(pid)
			localActiveParty = nil
			table.clear(playerDest) -- fin de match (LOCAL, 1 match) -> plus personne « en cours »
			pushToParty(pid)
		end
	end)
end

return HubGateway
