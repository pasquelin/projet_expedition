--!strict
-- PROJET EXPEDITION — ReviveService : kits de réanimation (R-GD-17) + relève d'un BLESSÉ (R-GD-48/74).
-- Quand un joueur passe BLESSÉ (attribut Downed), pose sur lui DEUX prompts : auto-relève (SELF, longue,
-- R-GD-48) et relève par un allié (ALLY, courte). À l'issue du maintien : consomme un kit d'ÉQUIPE (budget
-- PAR GAME) et relève (PlayerStateService.revive + DamageService.reset restaure la Vie). Compteur de kits
-- diffusé aux MEMBRES de la game (remote Kits). BANC DE TEST : les kits se rechargent au respawn (le vrai
-- mode « Jouer » : 2 par expédition, non rechargeables). Autorité serveur (R-GD-19). Runtime : require instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReviveCore = require(ReplicatedStorage.Shared.Core.ReviveCore)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local Prompt = require(ReplicatedStorage.Shared.Models.Prompt)
local PlayerStateService = require(script.Parent.PlayerStateService)
local DamageService = require(script.Parent.DamageService)
local Notify = require(script.Parent.Notify)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)
local Games = require(script.Parent.Games)

local ReviveService = {}

local SELF_PROMPT = "ReviveSelfPrompt"
local ALLY_PROMPT = "ReviveAllyPrompt"

-- Les kits sont un budget d'ÉQUIPE PAR GAME (g.kits), fixé à l'armement (Games.arm). Diffusion ciblée.
local function broadcastKits(g: Games.Game)
	Games.fireToGame(g, "Kits", { count = g.kits })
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

-- Pose les deux prompts sur le BLESSÉ (SELF long / ALLY court, R-GD-48). Fabrique unique : Prompt.attach
-- (défauts Config.Carry ; on ne surcharge que la durée de canal).
local function addPrompts(char: Instance)
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end
	removePrompts(char)
	Prompt.attach(hrp, {
		name = SELF_PROMPT,
		actionText = "Maintenir",
		objectText = "Te soigner",
		hold = ReviveCore.CHANNEL_SELF,
	})
	Prompt.attach(hrp, {
		name = ALLY_PROMPT,
		actionText = "Maintenir",
		objectText = "Relever",
		hold = ReviveCore.CHANNEL_ALLY,
	})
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
		local g = Games.ofPlayer(target) -- kits = budget de la GAME du BLESSÉ
		if not g then
			return
		end
		if isAlly and Games.ofPlayer(player) ~= g then
			return -- l'allié doit être dans la MÊME game que le blessé (pas d'entraide inter-games, LOCAL)
		end
		local ok = ReviveCore.beginRevive(g.kits, if isSelf then "SELF" else "ALLY")
		if not ok then
			Notify.to(player, "notice_no_kit")
			return
		end
		g.kits = ReviveCore.consumeKit(g.kits)
		broadcastKits(g)
		PlayerStateService.revive(target)
		DamageService.reset(target) -- Vie restaurée
		Notify.to(target, "notice_revived")
	end)

	PlayerLifecycle.onCharacter(function(player: Player, char: Model)
		-- Banc de test : recharge les kits de la game au (re)spawn — seulement si le compte a bougé.
		local g = Games.ofPlayer(player)
		if g and g.kits ~= ReviveCore.KIT_COUNT then
			g.kits = ReviveCore.KIT_COUNT
			broadcastKits(g)
		end
		bindChar(char)
	end)
end

return ReviveService
