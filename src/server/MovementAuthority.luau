--!strict
-- PROJET EXPEDITION — Autorité UNIQUE de mouvement (R-GD-19). Écrit WalkSpeed/saut d'un personnage à
-- partir de SES attributs seulement : "BagWeight" (charge, posé par InventoryService) et "CarryKind"
-- (portage, posé par CarryService). Idempotent : recompose tout à chaque appel. Un seul writer -> pas
-- de conflit charge/portage. Vitesse = base × walkMul(charge) × malus(portage). Runtime : require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChargeCore = require(ReplicatedStorage.Shared.P0Core.ChargeCore)
local ChargeTiers = require(ReplicatedStorage.Shared.Declarations.ChargeTiers)
local MovementConfigP0 = require(ReplicatedStorage.Shared.Declarations.MovementConfigP0)
local CarryConfigP0 = require(ReplicatedStorage.Shared.Declarations.CarryConfigP0)

local MovementAuthority = {}

-- Recompose et applique WalkSpeed + saut. Portage HEAVY : escalade/saut interdits (R-GD-13) ; un seul
-- porteur = lent, deux = malus levé (R-GD-15). Portage DOWNED : malus dédié (§4.3).
function MovementAuthority.apply(character: Instance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	local bagWeight = (character:GetAttribute("BagWeight") :: number?) or 0
	local info = ChargeCore.tierOf(bagWeight, ChargeTiers.capacityBase)
	local mul = info.walkMul

	local carryKind = character:GetAttribute("CarryKind") :: string?
	local jumpBlocked = false
	if carryKind == "HEAVY" then
		local assisted = character:GetAttribute("CarryAssisted") == true
		mul =
			math.min(mul, if assisted then CarryConfigP0.duoWalkMul else CarryConfigP0.soloWalkMul)
		jumpBlocked = true -- saut/escalade interdits en portage HEAVY (R-GD-13)
	elseif carryKind == "DOWNED" then
		mul = math.min(mul, CarryConfigP0.downedWalkMul)
	end

	humanoid.WalkSpeed = MovementConfigP0.baseWalkSpeed * mul
	humanoid.JumpPower = if jumpBlocked then 0 else MovementConfigP0.baseJumpPower
	humanoid.JumpHeight = if jumpBlocked then 0 else MovementConfigP0.baseJumpHeight
end

return MovementAuthority
