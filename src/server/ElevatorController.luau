--!strict
-- PROJET EXPEDITION — ElevatorController : ascenseur ancré piloté par CFrame/Tween avec le joueur dessus
-- (spike T-03, R-RBX-09/10). Bidirectionnel garanti (R-GD-34). Station d'entraînement : le prompt
-- appelle/envoie la cabine entre LowY et HighY (attributs de la couture). Autorité serveur. Runtime : instance.
local ProximityPromptService = game:GetService("ProximityPromptService")
local TweenService = game:GetService("TweenService")

local ElevatorController = {}

type CarState = "low" | "high" | "moving"
local state: { [BasePart]: CarState } = {}

local RIDE_SECONDS = 2.5

function ElevatorController.start()
	ProximityPromptService.PromptTriggered:Connect(
		function(prompt: ProximityPrompt, _player: Player)
			if prompt.Name ~= "ElevatorPrompt" then
				return
			end
			local car = prompt.Parent
			if not car or not car:IsA("BasePart") then
				return
			end
			if state[car] == "moving" then
				return
			end
			local lowY = (car:GetAttribute("LowY") :: number?) or car.Position.Y
			local highY = (car:GetAttribute("HighY") :: number?) or (lowY + 20)
			local goingUp = state[car] ~= "high"
			local targetY = if goingUp then highY else lowY

			state[car] = "moving"
			local pos = car.Position
			local goal = CFrame.new(pos.X, targetY, pos.Z) * (car.CFrame - car.CFrame.Position)
			local tween = TweenService:Create(
				car,
				TweenInfo.new(RIDE_SECONDS, Enum.EasingStyle.Sine),
				{ CFrame = goal }
			)
			tween.Completed:Connect(function()
				state[car] = if goingUp then "high" else "low"
			end)
			tween:Play()
		end
	)
end

return ElevatorController
