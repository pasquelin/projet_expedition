--!strict
-- PROJET EXPEDITION — Autorité UNIQUE de mouvement (R-GD-19). Écrit WalkSpeed/saut d'un personnage à
-- partir de SES attributs seulement : "CarryWeight"/"CarryKind" (objet porté, posés par CarryService)
-- et "Sprinting"/"CanSprint" (posés par SprintService/StatsService). Idempotent : recompose tout à
-- chaque appel. Un seul writer. Portage universel v2.1 (R-GD-82) : la charge = poids de l'objet PORTÉ.
-- Sprint (R-GD-83) gouverné par la Vitesse via CanSprint. Runtime : require par instance.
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

	-- Charge = poids de l'objet PORTÉ en main (R-GD-82). Léger -> aucun malus ; HEAVY -> malus dédié.
	local carryWeight = (character:GetAttribute("CarryWeight") :: number?) or 0
	local info = ChargeCore.tierOf(carryWeight, ChargeTiers.capacityBase)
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

	-- Sprint (R-GD-83) : bonus de vitesse tant que la Vitesse > 0 (CanSprint) ; interdit en portage HEAVY.
	if carryKind ~= "HEAVY" then
		local sprinting = character:GetAttribute("Sprinting") == true
		local canSprint = character:GetAttribute("CanSprint") ~= false
		if sprinting and canSprint then
			mul *= MovementConfigP0.sprintMul
		end
	end

	humanoid.WalkSpeed = MovementConfigP0.baseWalkSpeed * mul
	humanoid.JumpPower = if jumpBlocked then 0 else MovementConfigP0.baseJumpPower
	humanoid.JumpHeight = if jumpBlocked then 0 else MovementConfigP0.baseJumpHeight

	-- Escalade = seul verbe vertical, INTERDITE en charge 70-100 % (climbAllowed) ou en portage (R-GD-13).
	humanoid:SetStateEnabled(
		Enum.HumanoidStateType.Climbing,
		info.climbAllowed and carryKind == nil
	)
end

return MovementAuthority
