--!strict
-- PROJET EXPEDITION — Prompt : fabrique UNIQUE de ProximityPrompt (⛔ zéro duplication). Défauts calés sur
-- CarryConfig (durée maintenue, portée) ; `hold`/`distance` surchargeables (ex. réanimation : durées de
-- canal, R-GD-48). Idempotent : si `part` a déjà un prompt du même nom, le renvoie sans le recréer.
-- Runtime : require par instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)

local Prompt = {}

export type Spec = {
	name: string,
	actionText: string,
	objectText: string,
	hold: number?,
	distance: number?,
}

function Prompt.attach(part: BasePart, spec: Spec): ProximityPrompt
	local existing = part:FindFirstChild(spec.name)
	if existing and existing:IsA("ProximityPrompt") then
		return existing
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = spec.name
	prompt.ActionText = spec.actionText
	prompt.ObjectText = spec.objectText
	prompt.HoldDuration = spec.hold or CarryConfig.promptHoldSeconds
	prompt.MaxActivationDistance = spec.distance or CarryConfig.promptDistance
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

return Prompt
