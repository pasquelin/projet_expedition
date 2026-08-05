--!strict
-- PROJET EXPEDITION — DepositService : dépôt au camp par ZONE (R-GD-85, amendement v2.1). Entrer dans
-- la zone du pad (tag "DepositVolume") sécurise l'OBJET PORTÉ (portage universel R-GD-82) : valeur
-- versée au sécurisé, objet consommé. Irréversible, cumulatif, sans delta de Danger (R-GD-21).
-- Autorité serveur. Runtime : require par instance.
local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SecuredStore = require(script.Parent.SecuredStore)
local CarryService = require(script.Parent.CarryService)
local Games = require(script.Parent.Games)

local DepositService = {}

-- Sécurise l'objet porté (statue ou léger). Réutilisé par l'extraction (R-GD-06). true si sécurisé.
-- Le sécurisé va à la GAME du joueur (par-game) : hors game (pas d'expédition), pas de dépôt.
function DepositService.secure(player: Player): boolean
	local g = Games.ofPlayer(player)
	if not g then
		return false
	end
	local carried = CarryService.getCarriedPart(player)
	if not carried then
		return false
	end
	local value = (carried:GetAttribute("LootValue") :: number?) or 0
	local part = CarryService.consume(player)
	if part then
		part:Destroy()
	end
	SecuredStore.add(g, value)
	Net.event("Notice"):FireClient(player, { text = "Sécurisé ! (+" .. value .. ")" })
	return true
end

function DepositService.start()
	-- Dépôt par contact avec la zone (pas de bouton, R-GD-85).
	local function bindVolume(volume: Instance)
		if not volume:IsA("BasePart") then
			return
		end
		volume.Touched:Connect(function(hit: BasePart)
			local character = hit.Parent
			local player = character and Players:GetPlayerFromCharacter(character)
			if player and CarryService.isCarrying(player) then
				DepositService.secure(player)
			end
		end)
	end
	for _, volume in ipairs(CollectionService:GetTagged("DepositVolume")) do
		bindVolume(volume)
	end
	CollectionService:GetInstanceAddedSignal("DepositVolume"):Connect(bindVolume)
end

return DepositService
