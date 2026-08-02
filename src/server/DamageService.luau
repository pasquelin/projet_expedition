--!strict
-- PROJET EXPEDITION — DamageService : glue de la source de dégâts V1 (la CHUTE) + Vie utile (§4.4,
-- R-GD-16/57). Santé serveur-autoritaire par joueur ; DamageCore (pur) calcule les dégâts de chute.
-- HP 0 en ALIVE -> BLESSÉ (PlayerStateService.down). La Vie est diffusée (remote Health). BLESSÉ/MORT
-- n'encaissent plus de chute. Détection : Freefall (mémorise l'altitude) -> Landed/Running (calcule la
-- hauteur tombée). Runtime : require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DamageCore = require(ReplicatedStorage.Shared.Core.DamageCore)
local HealthConfig = require(ReplicatedStorage.Shared.Declarations.HealthConfig)
local PlayerStateService = require(script.Parent.PlayerStateService)

local DamageService = {}

local health: { [Player]: number } = {}
local fallFromY: { [Player]: number? } = {} -- altitude d'entrée en chute libre

local function broadcast(player: Player)
	Net.event("Health"):FireClient(player, { hp = health[player] or HealthConfig.maxHealth })
end

-- Réinitialise la Vie (au spawn) : plein, aucune chute en cours.
function DamageService.reset(player: Player)
	health[player] = HealthConfig.maxHealth
	fallFromY[player] = nil
	broadcast(player)
end

-- Applique des dégâts. Seul un joueur ALIVE encaisse ; HP 0 -> BLESSÉ.
local function damage(player: Player, amount: number)
	if amount <= 0 or PlayerStateService.getStatus(player) ~= "ALIVE" then
		return
	end
	local hp = math.max(0, (health[player] or HealthConfig.maxHealth) - amount)
	health[player] = hp
	broadcast(player)
	if hp <= 0 then
		PlayerStateService.down(player) -- BLESSÉ (R-GD-74)
	end
end

function DamageService.start()
	local function bindChar(player: Player, char: Model)
		DamageService.reset(player)
		local humanoid = char:WaitForChild("Humanoid") :: Humanoid
		local hrp = char:WaitForChild("HumanoidRootPart") :: BasePart
		humanoid.StateChanged:Connect(function(_old, new: Enum.HumanoidStateType)
			if new == Enum.HumanoidStateType.Freefall then
				fallFromY[player] = hrp.Position.Y
			elseif
				new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running
			then
				local from = fallFromY[player]
				fallFromY[player] = nil
				if from then
					local fell = from - hrp.Position.Y
					if fell > 0 then
						damage(player, DamageCore.fallDamage(fell, HealthConfig))
					end
				end
			end
		end)
	end
	local function bindPlayer(player: Player)
		if player.Character then
			bindChar(player, player.Character)
		end
		player.CharacterAdded:Connect(function(char)
			bindChar(player, char)
		end)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(player)
		health[player] = nil
		fallFromY[player] = nil
	end)
end

return DamageService
