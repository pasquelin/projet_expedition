--!strict
-- PROJET EXPEDITION — ReviveService : kits de réanimation (R-GD-17) + relève d'un BLESSÉ (R-GD-48/74).
-- Quand un joueur passe BLESSÉ (attribut Downed), pose sur lui DEUX prompts : auto-relève (SELF, longue,
-- R-GD-48) et relève par un allié (ALLY, courte). À l'issue du maintien : consomme un kit d'ÉQUIPE et
-- relève (PlayerStateService.revive + DamageService.reset restaure la Vie). Compteur de kits diffusé
-- (remote Kits). BANC DE TEST : les kits se rechargent au respawn (le vrai mode « Jouer » : 2 par
-- expédition, non rechargeables). Autorité serveur (R-GD-19). Runtime : require par instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local ReviveCore = require(ReplicatedStorage.Shared.Core.ReviveCore)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)

local ReviveService = {}

local SELF_PROMPT = "ReviveSelfPrompt"
local ALLY_PROMPT = "ReviveAllyPrompt"

local kits = ReviveCore.KIT_COUNT

local function broadcastKits()
	Net.event("Kits"):FireAllClients({ count = kits })
end

local function removePrompts(char: Instance)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	for _, name in ipairs({ SELF_PROMPT, ALLY_PROMPT }) do
		local p = hrp:FindFirstChild(name)
		if p then
			p:Destroy()
		end
	end
end

local function addPrompt(hrp: BasePart, name: string, hold: number, object: string)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.HoldDuration = hold
	p.ActionText = "Maintenir"
	p.ObjectText = object
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = CarryConfig.promptDistance
	p.Parent = hrp
end

-- Pose les deux prompts sur le BLESSÉ (SELF long / ALLY court, R-GD-48).
local function addPrompts(char: Instance)
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	removePrompts(char)
	addPrompt(hrp, SELF_PROMPT, ReviveCore.CHANNEL_SELF, "Te soigner")
	addPrompt(hrp, ALLY_PROMPT, ReviveCore.CHANNEL_ALLY, "Relever")
end

local function bindChar(char: Model)
	char:GetAttributeChangedSignal(Attr.Downed):Connect(function()
		if char:GetAttribute(Attr.Downed) == true then
			addPrompts(char)
		else
			removePrompts(char)
		end
	end)
end

function ReviveService.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		local isSelf = prompt.Name == SELF_PROMPT
		local isAlly = prompt.Name == ALLY_PROMPT
		if not (isSelf or isAlly) then
			return
		end
		local hrp = prompt.Parent
		local targetChar = hrp and hrp.Parent
		local target = targetChar and Players:GetPlayerFromCharacter(targetChar)
		if not target or PlayerStateService.getStatus(target) ~= "DOWNED" then
			return
		end
		-- SELF : seul le BLESSÉ ; ALLY : un autre joueur VIVANT (R-GD-48).
		if isSelf and player ~= target then
			return
		end
		if isAlly and (player == target or PlayerStateService.getStatus(player) ~= "ALIVE") then
			return
		end
		local ok = ReviveCore.beginRevive(kits, if isSelf then "SELF" else "ALLY")
		if not ok then
			Net.event("Notice"):FireClient(player, { text = "Aucun kit de réanimation." })
			return
		end
		kits = ReviveCore.consumeKit(kits)
		broadcastKits()
		PlayerStateService.revive(target)
		DamageService.reset(target) -- Vie restaurée
		Net.event("Notice"):FireClient(target, { text = "Relevé !" })
	end)

	PlayerLifecycle.onCharacter(function(_player: Player, char: Model)
		-- Banc de test : recharge les kits au (re)spawn — seulement si le compte a bougé.
		if kits ~= ReviveCore.KIT_COUNT then
			kits = ReviveCore.KIT_COUNT
			broadcastKits()
		end
		bindChar(char)
	end)
	broadcastKits()
end

return ReviveService
