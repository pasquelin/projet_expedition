--!strict
-- PROJET EXPEDITION — RoleService : SOURCE UNIQUE de l'attribution des rôles (CORE §2.3, autorité serveur
-- R-GD-19). Le client DEMANDE (Net "ReqSelectRole") ; le serveur valide (Role.isValid), stocke et DIFFUSE
-- (Net "PlayerRole") à tous. Le choix n'est accepté qu'en PREPARATION (figé au GO, jamais changé en course).
-- Doublons autorisés. Un rôle sans sélection = aucun (role="") = aucun avantage. Runtime : require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Role = require(ReplicatedStorage.Shared.Declarations.Role)
local GamePhase = require(ReplicatedStorage.Shared.Declarations.GamePhase)
local MatchController = require(script.Parent.MatchController)

local RoleService = {}

local roleOf: { [Player]: string } = {} -- rôle courant par joueur (absent = aucun)

local function broadcast(player: Player, role: string)
	Net.event("PlayerRole"):FireAllClients({ userId = player.UserId, role = role })
end

-- Rôle d'un joueur ("" si aucun) — lu par PrepFlow au snapshot du lancement.
function RoleService.get(player: Player): string
	return roleOf[player] or ""
end

-- Oublie le rôle d'un joueur (quitte la prépa) et prévient les clients (retire l'étiquette).
function RoleService.clear(player: Player)
	if roleOf[player] then
		roleOf[player] = nil
		broadcast(player, "")
	end
end

-- Oublie TOUS les rôles (retour Hub / nouvelle partie) : chaque rôle est ré-initialisé.
function RoleService.clearAll()
	for player in roleOf do
		broadcast(player, "")
	end
	roleOf = {}
end

function RoleService.start()
	-- Retour au Hub (LOBBY) = nouvelle partie : on ré-initialise tous les rôles.
	MatchController.onPhase(function(phase: string)
		if phase == GamePhase.LOBBY then
			RoleService.clearAll()
		end
	end)

	Net.event("ReqSelectRole").OnServerEvent:Connect(function(player: Player, payload: unknown)
		-- Choix figé au GO : on n'accepte un changement qu'en Préparation.
		if MatchController.getPhase() ~= GamePhase.PREPARATION then
			return
		end
		local role = typeof(payload) == "table" and (payload :: any).role or nil
		if not Role.isValid(role) then
			return -- garde d'autorité : on ne stocke jamais un rôle inconnu
		end
		roleOf[player] = role :: string
		broadcast(player, role :: string)
	end)

	-- Un nouveau venu doit voir les rôles déjà choisis par les autres (sinon il rate la diffusion passée).
	Players.PlayerAdded:Connect(function(player: Player)
		for other, role in roleOf do
			Net.event("PlayerRole"):FireClient(player, { userId = other.UserId, role = role })
		end
	end)

	-- Départ : oublier le rôle et prévenir les clients de retirer l'étiquette de tête (role="").
	Players.PlayerRemoving:Connect(function(player: Player)
		if roleOf[player] then
			roleOf[player] = nil
			broadcast(player, "")
		end
	end)
end

return RoleService
