--!strict
-- PROJET EXPEDITION — Env (brique 3) : SOURCE UNIQUE de la décision LIVE vs LOCAL (⛔ zéro `IsStudio()`
-- dispersé). Le SWITCH central est la config globale `Config.Party.liveIsolation` ; Env n'ajoute que le
-- garde-fou « Studio ne peut pas téléporter » (ReserveServer/TeleportAsync/MemoryStore indisponibles).
--   LIVE  = jeu PUBLIÉ **et** flag config activé -> isolation par serveurs réservés + carnet cross-serveur.
--   LOCAL = sinon -> comportement brique 2 (un serveur, jouable en Studio) : dev live intact.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local Env = {}

-- true seulement si le flag config est activé ET qu'on n'est pas en Studio (où le transport n'existe pas).
function Env.isLive(): boolean
	return Config.Party.liveIsolation == true and not RunService:IsStudio()
end

-- Serveur réservé (= serveur MATCH d'une équipe) : PrivateServerId non vide. En LOCAL, toujours false.
function Env.isMatchServer(): boolean
	return Env.isLive() and game.PrivateServerId ~= ""
end

return Env
