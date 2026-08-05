--!strict
-- PROJET EXPEDITION — Net : registre UNIQUE des RemoteEvent (autorité serveur R-GD-19, R-RBX-11).
-- Shared, dual-mode : le SERVEUR crée le dossier + tous les remotes (Net.init) ; le CLIENT les attend
-- (WaitForChild). Un seul endroit déclare les noms ; NetTypes documente les payloads. Le client émet
-- des REQUÊTES (Req*) ; le serveur seul décide et DIFFUSE l'état. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "ExpeditionNet"

-- Source unique des noms de RemoteEvent (croît par tâche). Deux sens réunis dans un seul registre.
local EVENT_NAMES: { string } = {
	-- Serveur -> client (diffusions HUD/état)
	"MatchPhase", -- {phase}
	"PrepState", -- {present, ready, seconds, meReady} : salle de préparation (CORE §1.3) — comptes + chrono partagé
	"PlayerRole", -- {userId, role} : rôle choisi par un joueur (role="" = aucun) ; affiché au-dessus des AUTRES
	"ExpeditionIntro", -- {} : déclenche la cinématique d'entrée (caméra haute -> camp + décompte 3-2-1)
	"Chrono", -- {seconds} : chrono de l'expédition (config par map, CORE §8) ; 0 = écoulé
	"Camp", -- {cf} : CFrame du camp de l'expédition en cours (boussole, CORE §7) ; diffusé à l'armement
	"Mode", -- {mode} : mode de session verrouillé (B-01), diffusé au verrouillage et à la connexion
	"PlayerState", -- {userId, status}
	"Charge", -- {tier, ratio, walkMul} (joueur local)
	"Danger", -- {level}
	"Stats", -- {speed, endurance} (barres 0-100, R-GD-83)
	"Health", -- {userId, hp} (Vie LOGIQUE 0..maxHealth, diffusée à tous : HUD local + OverheadTags des autres)
	"Kits", -- {count} (kits de réanimation restants, R-GD-17)
	"Secured", -- {total}
	"Carry", -- {carrying, kind, twoHanded}
	"Notice", -- {text}
	"Score", -- ScoreBreakdown (écran de fin)
	-- Équipe (brique 3) — serveur -> client
	"PartyState", -- {partyId, members:{userId}, phase} : état de MON équipe (phase = ""|"PREPARATION"|"EXPEDITION")
	"PartyPopup", -- {kind, dest} : popup de portail (kind = "JOIN_OR_LEAVE" | "LEAVE_OR_CANCEL")
	"PartyInviteOffer", -- {fromName, partyId} : invitation EN SERVEUR (mode LOCAL/Studio, l'invite native ne marche pas)
	-- Client -> serveur (requêtes ; l'autorité tranche). En v2.1 la prise/dépôt/extraction/réanimation
	-- passent par des ProximityPrompt ; seuls le lâcher, le sprint et le choix de rôle restent des requêtes.
	"ReqCarryDrop",
	"ReqSprint", -- {active}
	"ReqSelectRole", -- {role} : requête client de choix de rôle en Préparation ; le serveur valide/stocke (§2.3)
	"SelectMode", -- {mode} : requête client de choix de mode ; le serveur verrouille (R-GD-19)
	-- Équipe (brique 3) — client -> serveur
	"ReqInvitePrep", -- {} : crée MON équipe si solo (pour pouvoir inviter) ; le serveur renvoie PartyState
	"ReqLeaveParty", -- {} : quitter mon équipe
	"ReqRejoinTeam", -- {} : « Rejoindre mon équipe » (le serveur me téléporte où elle est)
	"ReqPortalChoice", -- {choice} : réponse au popup de portail ("JOIN" | "LEAVE" | "CANCEL")
	"ReqAcceptInvite", -- {partyId} : accepter une invitation EN SERVEUR (mode LOCAL) -> rejoint l'équipe
	"ReqKick", -- {userId} : le CHEF (créateur) exclut un équipier de l'équipe
	"ReqWhisper", -- {userId} : ouvre un canal de chat privé 1v1 avec un équipier (TextChatService)
}

local Net = {}

local folder: Folder? = nil

local function getFolder(): Folder
	if folder then
		return folder
	end
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			folder = existing :: Folder
			return folder :: Folder
		end
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = ReplicatedStorage
		folder = created
		return created
	end
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
	return folder :: Folder
end

-- SERVEUR uniquement : pré-crée le dossier + tous les remotes déclarés (à appeler au bootstrap, avant
-- les services). Le client n'attend alors jamais longtemps.
function Net.init()
	assert(RunService:IsServer(), "Net.init() est réservé au serveur (autorité)")
	local f = getFolder()
	for _, name in EVENT_NAMES do
		if not f:FindFirstChild(name) then
			local ev = Instance.new("RemoteEvent")
			ev.Name = name
			ev.Parent = f
		end
	end
end

-- Accès typé (par nom). Serveur : le remote existe (Net.init) ; client : attend sa réplication.
function Net.event(name: string): RemoteEvent
	local f = getFolder()
	local ev = f:FindFirstChild(name)
	if ev then
		return ev :: RemoteEvent
	end
	if RunService:IsServer() then
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = f
		return created
	end
	return f:WaitForChild(name) :: RemoteEvent
end

return Net
