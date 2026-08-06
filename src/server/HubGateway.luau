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
local Games = require(script.Parent.Games)
local PartyChat = require(script.Parent.PartyChat)
local Notify = require(script.Parent.Notify)

local HubGateway = {}

local pendingPortal: { [number]: string } = {} -- userId -> map visée (résolution de popup)
local playerDest: { [number]: string } = {} -- LOCAL : map où chaque joueur se trouve (patch invite-depuis-prépa)
local pendingInvites: { [number]: string } = {} -- LOCAL : userId invité -> partyId réellement offert (verrou d'accept)

-- LIEU d'un membre (pour le panneau d'équipe) : Expédition:<map> / Préparation:<map> / Hub. « ? » si le
-- membre est sur un AUTRE serveur (LIVE) — on ne peut pas lire son état local.
-- Renvoie une CLÉ de lieu (+ map éventuelle) ; le client localise (Loc). ⛔ pas de texte figé côté serveur.
local function locationOf(userId: number): { key: string, map: string? }
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return { key = "loc_unknown" }
	end
	local g = Games.ofPlayer(player)
	if g then
		return { key = "loc_expedition", map = g.dest }
	end
	local prepDest = PrepFlow.destOf(player)
	if prepDest then
		return { key = "loc_preparation", map = prepDest }
	end
	return { key = "loc_hub" }
end

-- Diffuse l'état d'équipe au client d'un joueur (PartyHud) : roster détaillé (nom + LIEU par membre), chef
-- (leaderId = créateur = 1ᵉʳ membre) et phase de la partie en cours de l'équipe.
local function pushState(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	if not player then
		return
	end
	local rec = Party.of(userId)
	local members: { { userId: number, name: string, location: { key: string, map: string? } } } =
		{}
	if rec then
		for _, id in ipairs(rec.members) do
			local p = Players:GetPlayerByUserId(id)
			members[#members + 1] = {
				userId = id,
				name = if p then p.DisplayName else "Joueur",
				location = locationOf(id),
			}
		end
	end
	Net.event("PartyState"):FireClient(player, {
		partyId = if rec then rec.partyId else "",
		leaderId = if rec and rec.members[1] then rec.members[1] else 0, -- créateur = chef
		members = members,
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
		Notify.to(player, "notice_joined_busy")
	else
		Notify.to(player, "notice_joined")
	end
end

-- TRANSPORT « aller en préparation sur `dest` » : LIVE réserve+téléporte ; LOCAL entre dans le sas local.
local function goToPrep(players: { Player }, dest: string, rec: Party.Record?)
	if Env.isLive() then
		local reservation = Transport.reserveMatch(dest)
		if not reservation then
			for _, p in ipairs(players) do
				Notify.to(p, "notice_server_unavailable") -- cas X1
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
		local orphan = Party.leave(player.UserId) -- quitte l'équipe puis part seul sur la map visée
		pushToParty(pid)
		pushState(player.UserId)
		if orphan then
			pushState(orphan)
		end
		if pid then
			PartyChat.sync(pid)
		end
		goToPrep({ player }, dest, nil)
	end -- CANCEL : rien
end

-- « Rejoindre mon équipe » : téléporte le joueur là où est son équipe (pull, lit le carnet).
local function onRejoin(player: Player)
	local rec = Party.of(player.UserId)
	if not rec then
		Notify.to(player, "notice_no_team")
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
		Notify.to(player, "notice_team_busy")
	elseif Env.isLive() then
		-- Équipe au Hub : cible best-effort l'instance d'un coéquipier, sinon regroupement capacity-safe (X6).
		if rec.hubJob and rec.hubJob ~= "" and Transport.tryJoinInstance(player, rec.hubJob) then
			return
		end
		Transport.regroupToHub({ player })
	else
		Notify.to(player, "notice_team_at_hub")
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
		PartyChat.sync(rec.partyId)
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
		end
		pushState(player.UserId)
		PartyChat.sync(rec.partyId) -- canal d'équipe prêt dès la création (pour l'inviteur)
		-- LOCAL (Studio) : l'invite NATIVE ne marche pas -> on PROPOSE l'équipe aux autres joueurs du serveur
		-- (invitation « en serveur ») pour pouvoir tester la mécanique d'équipe avec plusieurs instances.
		if not Env.isLive() then
			for _, other in ipairs(Players:GetPlayers()) do
				if other ~= player and not Party.of(other.UserId) then
					pendingInvites[other.UserId] = rec.partyId -- verrou : n'accepte QUE cette offre émise
					Net.event("PartyInviteOffer"):FireClient(other, {
						fromName = player.DisplayName,
						fromUserId = player.UserId, -- pour l'avatar (rbxthumb) dans la popup d'invitation
						partyId = rec.partyId,
					})
				end
			end
		end
	end)
	Net.event("ReqAcceptInvite").OnServerEvent
		:Connect(function(player: Player, p: { partyId: string })
			if type(p) ~= "table" or type(p.partyId) ~= "string" then
				return -- argument client non conforme : on ignore (autorité serveur)
			end
			-- Verrou : n'accepter QUE si une offre a réellement été émise à CE joueur pour CETTE équipe
			-- (sinon quiconque connaît un partyId rejoindrait l'équipe sans invitation).
			if pendingInvites[player.UserId] ~= p.partyId then
				Notify.to(player, "notice_join_failed")
				return
			end
			pendingInvites[player.UserId] = nil
			if Party.join(p.partyId, player.UserId) then
				pushToParty(p.partyId)
				PartyChat.sync(p.partyId)
				noticeJoinedTeam(player) -- ⛔ pas de téléport dans le match en cours : il attend au Hub
			else
				Notify.to(player, "notice_join_failed")
			end
		end)
	Net.event("ReqLeaveParty").OnServerEvent:Connect(function(player: Player)
		local rec = Party.of(player.UserId)
		local pid = if rec then rec.partyId else nil
		local orphan = Party.leave(player.UserId)
		pushToParty(pid)
		pushState(player.UserId)
		if orphan then
			pushState(orphan) -- le membre resté seul redevient solo -> rafraîchir son UI
		end
		if pid then
			PartyChat.sync(pid)
		end
	end)
	Net.event("ReqRejoinTeam").OnServerEvent:Connect(onRejoin)
	-- Exclure un équipier : réservé au CHEF (créateur = 1ᵉʳ membre). L'exclu quitte l'équipe et est prévenu.
	Net.event("ReqKick").OnServerEvent:Connect(function(player: Player, p: { userId: number })
		local rec = Party.of(player.UserId)
		if not rec or rec.members[1] ~= player.UserId then
			return -- pas d'équipe, ou pas le chef
		end
		local target = if type(p) == "table" then p.userId else nil
		if type(target) ~= "number" or target == player.UserId then
			return
		end
		local isMember = false
		for _, id in ipairs(rec.members) do
			if id == target then
				isMember = true
				break
			end
		end
		if not isMember then
			return
		end
		local pid = rec.partyId
		local orphan = Party.leave(target)
		pushToParty(pid)
		pushState(target) -- l'exclu voit son roster vidé (redevient solo)
		if orphan then
			pushState(orphan) -- si le chef reste seul après l'exclusion, il redevient solo
		end
		PartyChat.sync(pid)
		local tp = Players:GetPlayerByUserId(target)
		if tp then
			Notify.to(tp, "notice_kicked")
		end
	end)

	-- Le LIEU d'un membre change (entrée/sortie de prépa) -> rafraîchir le roster de toute son équipe.
	PrepFlow.onChange(function(p: Player)
		local rec = Party.of(p.UserId)
		if rec then
			pushToParty(rec.partyId)
		else
			pushState(p.UserId)
		end
	end)
	Net.event("ReqPortalChoice").OnServerEvent
		:Connect(function(player: Player, p: { choice: string })
			if type(p) ~= "table" or type(p.choice) ~= "string" then
				return -- argument client non conforme : on ignore (autorité serveur)
			end
			onPortalChoice(player, p.choice)
		end)

	Players.PlayerAdded:Connect(onArrival)
	for _, p in ipairs(Players:GetPlayers()) do
		onArrival(p)
	end

	-- Départ d'un joueur : Party (LOCAL) l'a retiré et dissous l'équipe si elle tombe à 1 -> on rafraîchit
	-- l'état de TOUS les connectés (le coéquipier resté seul redevient solo) après la vague de PlayerRemoving.
	Players.PlayerRemoving:Connect(function(player: Player)
		-- Purge les tables indexées par joueur (sinon fuite : réponse de popup jamais reçue / départ anticipé).
		pendingPortal[player.UserId] = nil
		playerDest[player.UserId] = nil
		pendingInvites[player.UserId] = nil
		task.defer(function()
			for _, p in ipairs(Players:GetPlayers()) do
				pushState(p.UserId)
			end
		end)
	end)

	-- Suivi de phase PAR-GAME : reflète la phase de la game dans le carnet d'équipe de SES membres (pour les
	-- popups de portail). EXPEDITION à l'entrée en expédition ; efface la partie en cours à la fin (SCORING).
	Games.onPhase(function(g: Games.Game, phase: string)
		if phase ~= GamePhase.EXPEDITION and phase ~= GamePhase.SCORING then
			return
		end
		local seen: { [string]: boolean } = {}
		for _, member in ipairs(Games.connectedParticipants(g)) do
			local rec = Party.of(member.UserId)
			if rec and not seen[rec.partyId] then
				seen[rec.partyId] = true
				if phase == GamePhase.EXPEDITION then
					Party.setPhase(rec.partyId, GamePhase.EXPEDITION)
				else
					Party.clearCurrentGame(rec.partyId)
					playerDest[member.UserId] = nil
				end
				pushToParty(rec.partyId)
			end
		end
	end)
end

return HubGateway
