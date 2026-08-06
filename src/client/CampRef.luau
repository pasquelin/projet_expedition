--!strict
-- PROJET EXPEDITION — CampRef : SOURCE UNIQUE, côté client, du CAMP DE MA GAME. Le serveur le diffuse à
-- l'armement (Games.arm → remote « Camp », par-game donc jamais celui du match d'un autre). Ici : UN seul
-- écouteur, UN seul état, lu par la boussole (marqueur camp, CORE §7) et par le spectateur (vue d'ensemble).
-- ⛔ ne JAMAIS chercher le camp par son nom dans Workspace : toutes les cartes portent la même couture, on
-- trouverait celle d'une autre carte. Oublié dès qu'on n'est plus en expédition. Require par instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local CampRef = {}

local player = Players.LocalPlayer
local campCFrame: CFrame? = nil

-- Le camp de MA game (nil hors expédition, ou si la carte n'a pas de couture de camp).
function CampRef.get(): CFrame?
	return campCFrame
end

function CampRef.init()
	Net.event("Camp").OnClientEvent:Connect(function(p: { cf: CFrame })
		campCFrame = p.cf
	end)
	-- Fin de MA participation (retour Hub, abandon, fin de game) : le camp n'est plus le mien.
	player:GetAttributeChangedSignal(Config.Expedition.IN_EXPEDITION_ATTR):Connect(function()
		if player:GetAttribute(Config.Expedition.IN_EXPEDITION_ATTR) ~= true then
			campCFrame = nil
		end
	end)
end

return CampRef
