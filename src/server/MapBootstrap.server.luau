--!strict
-- PROJET EXPEDITION — Bootstrap serveur P0 : construit la carte greybox au démarrage (autorité serveur).
-- Script serveur (.server) : s'exécute à Play. Require par instance (runtime Roblox).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local P0Map = require(ReplicatedStorage.Shared.Models.P0Map)

P0Map.build(Workspace)

print("[P0] Carte greybox construite. Marche vers le nord jusqu'à la Statue (zone or, nord-est),")
print(
	"[P0] puis reviens au pad de dépôt jaune. (Portage/Danger/extraction : prochaines couches.)"
)
