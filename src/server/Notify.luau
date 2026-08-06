--!strict
-- PROJET EXPEDITION — Notify : envoi CENTRALISÉ des notices (toasts) au client (⛔ fin de la duplication du
-- `Net.event("Notice"):FireClient(...)` éparpillé dans 7 services). Le serveur envoie une CLÉ (+ args) —
-- jamais un texte — et le client localise (client/Loc + client/Languages) dans la langue du joueur.
-- Autorité serveur : c'est lui qui décide QUAND notifier ; le texte final est choisi côté client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Notify = {}

-- Notifie UN joueur : `key` = clé Strings, `args` = valeurs des `{param}` (optionnel).
function Notify.to(player: Player, key: string, args: { [string]: any }?)
	Net.event("Notice"):FireClient(player, { key = key, args = args })
end

return Notify
