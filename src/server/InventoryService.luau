--!strict
-- PROJET EXPEDITION — InventoryService : sac léger (LIGHT/MEDIUM/RELIC), autorité serveur (R-GD-19).
-- Ramassage via PickupPrompt -> InventoryCore.tryPickup (refus > 100 %, R-GD-10 ; HEAVY jamais ici,
-- R-GD-14). Le poids total -> attribut "BagWeight" -> MovementAuthority (la charge ralentit). Diffuse
-- la charge au HUD. La relique notifie un hook (impulsion de Danger, R-GD-22). Runtime : require instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MovementAuthority = require(script.Parent.MovementAuthority)
local InventoryCore = require(ReplicatedStorage.Shared.P0Core.InventoryCore)
local ChargeCore = require(ReplicatedStorage.Shared.P0Core.ChargeCore)
local Types = require(ReplicatedStorage.Shared.Types.P0Types)

local InventoryService = {}

type Bag = Types.Bag
local CAPACITY = InventoryCore.defaultCapacity

local bags: { [Player]: Bag } = {}
local relicListeners: { (player: Player) -> () } = {}

local function getBag(player: Player): Bag
	local b = bags[player]
	if not b then
		b = { items = {} }
		bags[player] = b
	end
	return b
end

-- Recalcule le poids, applique la charge (vitesse) et diffuse le palier au HUD du joueur.
local function refreshCharge(player: Player)
	local weight = InventoryCore.totalWeight(getBag(player))
	local char = player.Character
	if char then
		char:SetAttribute("BagWeight", weight)
		MovementAuthority.apply(char)
	end
	local info = ChargeCore.tierOf(weight, CAPACITY)
	Net.event("Charge"):FireClient(player, {
		tier = info.tier,
		ratio = info.ratio,
		walkMul = info.walkMul,
	})
end

-- Valeur totale du butin PORTÉ (non compté au score tant que non sécurisé, R-GD-07). Pour DepositService.
function InventoryService.bagValue(player: Player): number
	local total = 0
	for _, item in ipairs(getBag(player).items) do
		total += item.value
	end
	return total
end

-- Vide le sac (dépôt/extraction). Retourne la valeur vidée (le caller la sécurise).
function InventoryService.clearBag(player: Player): number
	local value = InventoryService.bagValue(player)
	bags[player] = { items = {} }
	refreshCharge(player)
	return value
end

-- Hook : appelé quand un joueur ramasse une RELIQUE (DangerDirector arme l'impulsion, R-GD-22).
function InventoryService.onRelicPicked(fn: (player: Player) -> ())
	table.insert(relicListeners, fn)
end

function InventoryService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "PickupPrompt" then
			return
		end
		local part = prompt.Parent
		if not part or not part:IsA("BasePart") then
			return
		end
		local id = part:GetAttribute("LootId")
		local class = part:GetAttribute("LootClass")
		local weight = part:GetAttribute("LootWeight")
		local value = part:GetAttribute("LootValue")
		if id == nil or class == nil or weight == nil or value == nil then
			return
		end

		local item: Types.Item = { id = id, class = class, weight = weight, value = value }
		local ok, newBag = InventoryCore.tryPickup(getBag(player), item, CAPACITY)
		if not ok then
			Net.event("Notice"):FireClient(player, { text = "Trop chargé — dépose au camp." })
			return
		end
		bags[player] = newBag
		part:Destroy() -- objet ramassé (retiré de la carte)
		refreshCharge(player)
		Net.event("Notice"):FireClient(player, { text = "Ramassé : " .. tostring(id) })

		if class == "RELIC" then
			for _, fn in ipairs(relicListeners) do
				fn(player)
			end
		end
	end)

	-- Init charge au spawn (attribut + HUD). Aucun respawn en P0 (R-GD-16) : un seul CharacterAdded.
	local function bindPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			refreshCharge(player)
		end)
		if player.Character then
			refreshCharge(player)
		end
	end
	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		bags[player] = nil
	end)
end

return InventoryService
