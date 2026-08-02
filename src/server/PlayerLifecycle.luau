--!strict
-- PROJET EXPEDITION — PlayerLifecycle : SOURCE UNIQUE du câblage cycle de vie joueur (le motif « rejouer
-- les joueurs/personnages présents + s'abonner aux futurs + nettoyer au départ » était recopié dans
-- chaque service, avec des variantes divergentes = nid à bugs). Autorité serveur. Runtime : require instance.
local Players = game:GetService("Players")

local PlayerLifecycle = {}

-- Exécute fn(player, character) pour CHAQUE personnage — présent ET futur — de CHAQUE joueur.
function PlayerLifecycle.onCharacter(fn: (Player, Model) -> ())
	local function bind(player: Player)
		if player.Character then
			fn(player, player.Character)
		end
		player.CharacterAdded:Connect(function(char)
			fn(player, char)
		end)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		bind(player)
	end
	Players.PlayerAdded:Connect(bind)
end

-- Exécute fn(player) quand un joueur quitte (nettoyage des tables par joueur).
function PlayerLifecycle.onRemoving(fn: (Player) -> ())
	Players.PlayerRemoving:Connect(fn)
end

return PlayerLifecycle
