--!strict
-- PROJET EXPEDITION — Entrées gameplay (client) : le client DEMANDE, le serveur décide (R-GD-19).
-- Sprint : maintenir Maj (clavier) / L3 (manette). Lâcher la statue : G (clavier) / X (manette).
-- Clavier ET manette. Le client ne fait jamais autorité.
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Keys = require(script.Parent.Keys)

local Inputs = {}

local function isSprintKey(input: InputObject): boolean
	return input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Keys.SPRINT
end

function Inputs.init()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if isSprintKey(input) then
			Net.event("ReqSprint"):FireServer({ active = true })
		elseif input.KeyCode == Enum.KeyCode.G or input.KeyCode == Keys.DROP then
			Net.event("ReqCarryDrop"):FireServer() -- no-op serveur si rien n'est porté
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isSprintKey(input) then
			Net.event("ReqSprint"):FireServer({ active = false })
		end
	end)
end

return Inputs
