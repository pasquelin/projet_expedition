--!strict
-- PROJET EXPEDITION — DamageService : glue de la source de dégâts V1 (la CHUTE) + Vie utile (§4.4,
-- R-GD-16/57). Santé serveur-autoritaire par joueur ; DamageCore (pur) calcule les dégâts de chute.
-- HP 0 en ALIVE -> BLESSÉ (PlayerStateService.down). La Vie est diffusée (remote Health). BLESSÉ/MORT
-- n'encaissent plus de chute. Détection : Freefall (mémorise l'altitude) -> Landed/Running (calcule la
-- hauteur tombée). Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local DamageCore = require(ReplicatedStorage.Shared.Core.DamageCore)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local PlayerStateService = require(script.Parent.PlayerStateService)
local PlayerLifecycle = require(script.Parent.PlayerLifecycle)

local DamageService = {}

local health: { [Player]: number } = {}
local fallFromY: { [Player]: number? } = {} -- altitude d'entrée en chute libre

-- Diffuse la Vie LOGIQUE à TOUS (pas seulement au propriétaire) : le HUD local la lit pour SA barre, et
-- OverheadTags pour la barre au-dessus des AUTRES (la Vie moteur reste pleine — source unique ici).
local function broadcast(player: Player)
	Net.event("Health")
		:FireAllClients({ userId = player.UserId, hp = health[player] or Config.Health.maxHealth })
end

-- Réinitialise la Vie (au spawn) : plein, aucune chute en cours.
function DamageService.reset(player: Player)
	health[player] = Config.Health.maxHealth
	fallFromY[player] = nil
	broadcast(player)
end

-- Applique des dégâts. Seul un joueur ALIVE encaisse ; HP 0 -> BLESSÉ.
local function damage(player: Player, amount: number)
	if amount <= 0 or PlayerStateService.getStatus(player) ~= "ALIVE" then
		return
	end
	local hp, downed = DamageCore.applyDamage(health[player] or Config.Health.maxHealth, amount)
	health[player] = hp
	broadcast(player)
	if downed then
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
						damage(player, DamageCore.fallDamage(fell, Config.Health))
					end
				end
			end
		end)
	end
	PlayerLifecycle.onCharacter(bindChar)
	PlayerLifecycle.onRemoving(function(player)
		health[player] = nil
		fallFromY[player] = nil
	end)
end

return DamageService
