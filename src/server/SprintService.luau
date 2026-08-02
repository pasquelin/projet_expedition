--!strict
-- PROJET EXPEDITION — SprintService : le client DEMANDE le sprint (Maj / L3) ; le serveur décide via
-- MovementAuthority (writer unique). Le sprint est gouverné par la charge (interdit à 70-100 %) et le
-- portage. Autorité serveur (R-GD-19). Sprint = verbe V1 de base (CORE ligne 434). Runtime : require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local MovementAuthority = require(script.Parent.MovementAuthority)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)

local SprintService = {}

function SprintService.start()
	Net.event("ReqSprint").OnServerEvent:Connect(function(player: Player, payload: any)
		local char = player.Character
		if not char then
			return
		end
		local active = typeof(payload) == "table" and payload.active == true
		char:SetAttribute(Attr.Sprinting, active)
		MovementAuthority.apply(char)
	end)

	-- Reset du sprint au spawn (attribut propre). Câblage cycle de vie via la source UNIQUE : présents
	-- + futurs (l'ancienne variante ne connectait que les futurs joueurs).
	PlayerLifecycle.onCharacter(function(_player: Player, char: Model)
		char:SetAttribute(Attr.Sprinting, false)
	end)
end

return SprintService
