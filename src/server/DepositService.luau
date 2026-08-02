--!strict
-- PROJET EXPEDITION — DepositService : dépôt au camp (doc §5, R-GD-40). Le camp (pad jaune) sécurise le
-- butin porté : la statue HEAVY (versée + consommée) et/ou le sac léger. Irréversible, cumulatif, sans
-- delta de Danger (R-GD-21). Autorité serveur. Runtime : require par instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local SecuredStore = require(script.Parent.SecuredStore)
local CarryService = require(script.Parent.CarryService)
local InventoryService = require(script.Parent.InventoryService)

local DepositService = {}

-- Sécurise TOUT ce que le joueur porte (statue HEAVY consommée + sac vidé). Réutilisé par
-- l'extraction (R-GD-06 : le porté est versé au sécurisé). Retourne true si quelque chose a été sécurisé.
function DepositService.secure(player: Player): boolean
	local securedAny = false

	-- 1. Statue HEAVY portée -> sécurisée + consommée.
	local carried = CarryService.getCarriedPart(player)
	if carried then
		local value = (carried:GetAttribute("LootValue") :: number?) or 0
		local part = CarryService.consume(player)
		if part then
			part:Destroy()
		end
		SecuredStore.add(value)
		securedAny = true
		Net.event("Notice"):FireClient(player, { text = "Statue sécurisée ! (+" .. value .. ")" })
	end

	-- 2. Sac léger -> sécurisé (vidé).
	local bagValue = InventoryService.bagValue(player)
	if bagValue > 0 then
		InventoryService.clearBag(player)
		SecuredStore.add(bagValue)
		securedAny = true
		Net.event("Notice"):FireClient(player, { text = "Butin sécurisé (+" .. bagValue .. ")" })
	end

	return securedAny
end

function DepositService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "DepositPrompt" then
			return
		end
		if not DepositService.secure(player) then
			Net.event("Notice"):FireClient(player, { text = "Rien à déposer." })
		end
	end)
end

return DepositService
