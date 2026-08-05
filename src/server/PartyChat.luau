--!strict
-- PROJET EXPEDITION — PartyChat : canaux de chat TEXTE d'équipe (TextChatService). Deux usages :
--   • CANAL D'ÉQUIPE : un TextChannel « Party_<partyId> » auquel on ajoute/retire les membres selon le roster
--     (source unique = le carnet Party). Il apparaît comme un onglet dans le chat Roblox natif.
--   • WHISPER 1v1 : un TextChannel « DM_<a>_<b> » (paire triée -> un seul par paire) créé à la demande.
-- Le TEXTE se tape/lit dans l'UI de chat native (onglets de canaux) ; ce module ne gère QUE l'appartenance
-- (côté serveur, autorité). Tous les appels Async sont pcall-gardés (chat coupé / joueur parti = no-op).
-- Runtime : require par instance.
local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")

local Party = require(script.Parent.Party)

local PartyChat = {}

local function channelsFolder(): Instance
	return TextChatService:WaitForChild("TextChannels")
end

-- Ensemble des userIds membres (test d'appartenance O(1)).
local function memberSet(members: { number }): { [number]: boolean }
	local s: { [number]: boolean } = {}
	for _, id in ipairs(members) do
		s[id] = true
	end
	return s
end

-- Synchronise le canal d'équipe avec le roster : ajoute les membres connectés, retire les partis, détruit le
-- canal si l'équipe est vide/dissoute. Idempotent (appelé à chaque mutation d'équipe).
function PartyChat.sync(partyId: string)
	task.spawn(function()
		local folder = channelsFolder()
		local name = "Party_" .. partyId
		local rec = Party.get(partyId)
		if not rec or #rec.members == 0 then
			local existing = folder:FindFirstChild(name)
			if existing then
				existing:Destroy()
			end
			return
		end
		local channel = folder:FindFirstChild(name)
		if not (channel and channel:IsA("TextChannel")) then
			local c = Instance.new("TextChannel")
			c.Name = name
			c.Parent = folder
			channel = c
		end
		local ch = channel :: TextChannel
		local want = memberSet(rec.members)
		for _, src in ipairs(ch:GetChildren()) do
			if src:IsA("TextSource") and not want[src.UserId] then
				src:Destroy() -- membre parti : retire sa voix du canal
			end
		end
		for _, id in ipairs(rec.members) do
			if Players:GetPlayerByUserId(id) then
				pcall(function()
					ch:AddUserAsync(id)
				end)
			end
		end
	end)
end

-- Ouvre (ou réutilise) un canal privé 1v1 entre `fromPlayer` et `toUserId`. Nom canonique (paire triée) ->
-- un seul canal par paire, quel que soit l'initiateur.
function PartyChat.whisper(fromPlayer: Player, toUserId: number)
	local to = Players:GetPlayerByUserId(toUserId)
	if not to or to == fromPlayer then
		return
	end
	local a, b = fromPlayer.UserId, toUserId
	if a > b then
		a, b = b, a
	end
	local name = "DM_" .. a .. "_" .. b
	task.spawn(function()
		local folder = channelsFolder()
		local channel = folder:FindFirstChild(name)
		if not (channel and channel:IsA("TextChannel")) then
			local c = Instance.new("TextChannel")
			c.Name = name
			c.Parent = folder
			pcall(function()
				c:SetDirectChatRequester(fromPlayer) -- chat direct (whisper) : l'initiateur est le demandeur
			end)
			channel = c
		end
		local ch = channel :: TextChannel
		pcall(function()
			ch:AddUserAsync(fromPlayer.UserId)
		end)
		pcall(function()
			ch:AddUserAsync(toUserId)
		end)
	end)
end

return PartyChat
