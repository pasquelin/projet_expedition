--!strict
-- PROJET EXPEDITION — Transport (brique 3) : SOURCE UNIQUE du transport (réservation + téléports). Toute la
-- logique de match reste transport-indépendante et passe PAR ICI (jamais TeleportService en direct ailleurs).
-- ⚠️ LIVE, NON testable en Studio (ReserveServer/TeleportAsync exigent un jeu publié) : validé à la publication.
-- API vérifiées (create.roblox.com) : TeleportAsync(placeId, {players}, TeleportOptions) ; TeleportOptions
-- {ReservedServerAccessCode, ServerInstanceId, ShouldReserveServer, SetTeleportData} ; ReserveServer(placeId)
-- -> (accessCode, privateServerId) ; Player:GetJoinData() -> {TeleportData, LaunchData, SourcePlaceId,...}.
local TeleportService = game:GetService("TeleportService")

local Transport = {}

local PLACE_ID = game.PlaceId

export type Reservation = { accessCode: string, privateServerId: string }
export type Arrival = { partyId: string?, accessCode: string?, dest: string?, intent: string? }

-- Réserve un serveur privé (serveur MATCH) pour la map `dest`. nil sur échec (cas X1). Le `dest` sert d'intention
-- (la réservation elle-même est agnostique de la map ; le serveur MATCH lira `dest` dans le TeleportData).
function Transport.reserveMatch(_dest: string): Reservation?
	local ok, accessCode, privateServerId = pcall(function()
		return TeleportService:ReserveServer(PLACE_ID)
	end)
	if not ok then
		warn("[Transport] ReserveServer a échoué : " .. tostring(accessCode))
		return nil
	end
	return { accessCode = accessCode :: string, privateServerId = privateServerId :: string }
end

-- Envoie des joueurs dans le serveur MATCH réservé (`accessCode`) avec des données (partyId/accessCode/dest).
function Transport.sendToMatch(
	players: { Player },
	accessCode: string,
	data: { [string]: any }
): boolean
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = accessCode
	options:SetTeleportData(data)
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(PLACE_ID, players, options)
	end)
	if not ok then
		warn("[Transport] sendToMatch a échoué : " .. tostring(err))
	end
	return ok
end

-- Regroupement CAPACITY-SAFE : téléport de GROUPE vers la place PUBLIQUE (aucune instance ciblée) -> Roblox
-- co-localise le groupe dans un serveur avec de la place (neuf si besoin). Sert au retour d'expédition ET au
-- regroupement (« Rejoindre mon équipe »). Jamais bloqué par une instance pleine (cas X6).
function Transport.regroupToHub(players: { Player }): boolean
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(PLACE_ID, players) -- sans options -> public, groupe co-localisé
	end)
	if not ok then
		warn("[Transport] regroupToHub a échoué : " .. tostring(err))
	end
	return ok
end

-- Best-effort : amener un joueur dans l'instance Hub `jobId` (confort d'invitation). Sur échec/plein,
-- l'appelant (HubGateway) bascule sur regroupToHub.
function Transport.tryJoinInstance(player: Player, jobId: string, data: { [string]: any }?): boolean
	local options = Instance.new("TeleportOptions")
	options.ServerInstanceId = jobId
	if data then
		options:SetTeleportData(data)
	end
	local ok, err = pcall(function()
		TeleportService:TeleportAsync(PLACE_ID, { player }, options)
	end)
	if not ok then
		warn("[Transport] tryJoinInstance a échoué : " .. tostring(err))
	end
	return ok
end

-- Lit les données d'arrivée (serveur) : TeleportData (serveur->serveur) + LaunchData (invitation, string).
function Transport.readArrival(player: Player): Arrival
	local out: Arrival = {}
	local ok, joinData = pcall(function()
		return player:GetJoinData()
	end)
	if ok and joinData then
		local td = joinData.TeleportData
		if type(td) == "table" then
			out.partyId = td.partyId
			out.accessCode = td.accessCode
			out.dest = td.dest
			out.intent = td.intent
		end
		local ld = joinData.LaunchData
		if type(ld) == "string" and ld ~= "" then
			out.partyId = out.partyId or ld -- LaunchData d'invite = partyId (≤ 200 car.)
			out.intent = out.intent or "INVITE"
		end
	end
	return out
end

return Transport
