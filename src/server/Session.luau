--!strict
-- PROJET EXPEDITION — Session : SOURCE UNIQUE du mode VERROUILLÉ du serveur (B-01, autorité serveur
-- R-GD-19). Une session = un mode : la 1ʳᵉ sélection valide verrouille, les suivantes sont refusées.
-- PLAY = no-respawn (R-GD-16) ; TRAINING = banc de test. Lu par ExtractionService (gel PLAY) et Main.
-- Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameMode = require(ReplicatedStorage.Shared.Declarations.GameMode)

local Session = {}

local locked: string? = nil

-- Verrouille le mode si aucun ne l'est déjà et si `mode` est valide. true si CE verrouillage a réussi.
function Session.tryLock(mode: string): boolean
	if locked ~= nil then
		return false
	end
	if mode ~= GameMode.TRAINING and mode ~= GameMode.PLAY then
		return false
	end
	locked = mode
	return true
end

function Session.getMode(): string?
	return locked
end

function Session.isPlay(): boolean
	return locked == GameMode.PLAY
end

return Session
