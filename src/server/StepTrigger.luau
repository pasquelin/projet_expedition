--!strict
-- PROJET EXPEDITION — StepTrigger : helper UNIQUE « un joueur marche sur une BasePart → callback », avec
-- anti-rebond par joueur (cooldown). Source unique du motif touch+cooldown, partagé par HubPortals (entrée
-- dans le sas) et PrepFlow (marcher dans le Portal de la prép = départ). ⛔ zéro duplication. Require instance.
local Players = game:GetService("Players")

local StepTrigger = {}

-- Connecte `ground.Touched` : quand un joueur le touche (et n'est pas en cooldown), appelle `onStep(player)`,
-- puis l'ignore pendant `cooldown` s (évite les re-déclenchements en rafale / au rebond).
function StepTrigger.on(ground: BasePart, cooldown: number, onStep: (Player) -> ())
	local cooling: { [Player]: boolean } = {}
	ground.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player or cooling[player] then
			return
		end
		cooling[player] = true
		task.delay(cooldown, function()
			cooling[player] = nil
		end)
		onStep(player)
	end)
end

return StepTrigger
