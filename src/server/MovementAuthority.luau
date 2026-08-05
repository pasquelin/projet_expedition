--!strict
-- PROJET EXPEDITION — Autorité UNIQUE de mouvement (R-GD-19). Écrit WalkSpeed/saut d'un personnage à
-- partir de SES attributs seulement : "CarryWeight"/"CarryKind" (objet porté, posés par CarryService)
-- et "Sprinting"/"CanSprint" (posés par SprintService/StatsService). Idempotent : recompose tout à
-- chaque appel. Un seul writer. Portage universel v2.1 (R-GD-82) : la charge = poids de l'objet PORTÉ.
-- Sprint (R-GD-83) gouverné par la Vitesse via CanSprint. Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ChargeCore = require(ReplicatedStorage.Shared.Core.ChargeCore)
local ChargeTiers = require(ReplicatedStorage.Shared.Declarations.ChargeTiers)
local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local CarryKind = require(ReplicatedStorage.Shared.Declarations.CarryKind)

local MovementAuthority = {}

-- Recompose et applique WalkSpeed + saut. Portage HEAVY : escalade/saut interdits (R-GD-13) ; un seul
-- porteur = lent, deux = malus levé (R-GD-15). Portage DOWNED : malus dédié (§4.3).
function MovementAuthority.apply(character: Instance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	-- GEL D'INTRO (ExpeditionStart) : contrôles bloqués mais SANS ancrage — la gravité reste active, le
	-- perso se pose au sol au lieu de rester en pose de chute (bras en l'air). Prioritaire sur tout.
	if character:GetAttribute(Attr.Frozen) == true then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		return
	end

	-- BLESSÉ (§4.4, R-GD-74) : le joueur rampe — prioritaire sur tout le reste. Ni saut, ni sprint,
	-- ni escalade ; le portage est déjà lâché à la chute (PlayerStateService).
	if character:GetAttribute(Attr.Downed) == true then
		humanoid.WalkSpeed = Config.Movement.baseWalkSpeed * Config.Health.downedCrawlMul
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		return
	end

	-- Charge = poids de l'objet PORTÉ en main (R-GD-82). Léger -> aucun malus ; HEAVY -> malus dédié.
	local carryWeight = (character:GetAttribute(Attr.CarryWeight) :: number?) or 0
	local info = ChargeCore.tierOf(carryWeight, ChargeTiers.capacityBase)
	local mul = info.walkMul

	local carryKind = character:GetAttribute(Attr.CarryKind) :: string?
	local jumpBlocked = false
	if carryKind == CarryKind.HEAVY then
		-- Duo (R-GD-15) : un coéquipier dans la zone d'assistance (CarryAssisted posé par CarryService)
		-- ANNULE l'effet du poids sur la vitesse. Solo : malus dédié. Saut/escalade restent bloqués.
		local assisted = character:GetAttribute(Attr.CarryAssisted) == true
		mul = if assisted then Config.Carry.duoWalkMul else math.min(mul, Config.Carry.soloWalkMul)
		jumpBlocked = true -- saut/escalade interdits en portage HEAVY (R-GD-13)
	elseif carryKind == CarryKind.DOWNED then
		mul = math.min(mul, Config.Carry.downedWalkMul)
	end

	-- Sprint (R-GD-83) : bonus de vitesse tant que la Vitesse > 0 (CanSprint) ; interdit en portage HEAVY.
	if carryKind ~= CarryKind.HEAVY then
		local sprinting = character:GetAttribute(Attr.Sprinting) == true
		local canSprint = character:GetAttribute(Attr.CanSprint) ~= false
		if sprinting and canSprint then
			mul *= Config.Movement.sprintMul
		end
	end

	humanoid.WalkSpeed = Config.Movement.baseWalkSpeed * mul
	humanoid.JumpPower = if jumpBlocked then 0 else Config.Movement.baseJumpPower
	humanoid.JumpHeight = if jumpBlocked then 0 else Config.Movement.baseJumpHeight

	-- Escalade = seul verbe vertical, INTERDITE en charge 70-100 % (climbAllowed) ou en portage (R-GD-13).
	humanoid:SetStateEnabled(
		Enum.HumanoidStateType.Climbing,
		info.climbAllowed and carryKind == nil
	)
end

return MovementAuthority
