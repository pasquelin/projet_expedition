--!strict
-- PROJET EXPEDITION — Politiques d'invariants par phase (doc cœur §47.3, VC-41/42/43).
-- Exhaustives par construction : forPhase couvre CHAQUE invariant du registre (clé manquante
-- impossible). INV-12 reste actif en COLLAPSE (restriction MANDATORY faite dans INV-12, VC-42) ;
-- INV-13/14/15 suspendus en COLLAPSE (VC-43). Zone PURE.
local Types = require("@Shared/Types/Validator")
local registry = require("@Shared/Validator/Invariants")

type InvariantPolicy = Types.InvariantPolicy
type ValidationPhase = Types.ValidationPhase

local function enabledSet(ids: { string }): { [string]: boolean }
	local s: { [string]: boolean } = {}
	for _, id in ipairs(ids) do
		s[id] = true
	end
	return s
end

-- Tableau §47.3.
local GENERATION =
	{ "INV-01", "INV-02", "INV-03", "INV-04", "INV-05", "INV-06", "INV-07", "INV-08" }
local PRE_LAUNCH =
	{ "INV-01", "INV-02", "INV-03", "INV-04", "INV-05", "INV-06", "INV-07", "INV-08", "INV-09" }
local RUNTIME = { "INV-10", "INV-11", "INV-12", "INV-13", "INV-14", "INV-15", "INV-16", "INV-17" }
local COLLAPSE = { "INV-10", "INV-11", "INV-12", "INV-16", "INV-17" } -- INV-13/14/15 suspendus (VC-43)

local PHASE_ENABLED: { [string]: { [string]: boolean } } = {
	GENERATION = enabledSet(GENERATION),
	PRE_LAUNCH = enabledSet(PRE_LAUNCH),
	RUNTIME = enabledSet(RUNTIME),
	COLLAPSE = enabledSet(COLLAPSE),
}

local Policies = {}

function Policies.forPhase(phase: ValidationPhase): InvariantPolicy
	local enabled = PHASE_ENABLED[phase]
	assert(enabled ~= nil, `VC-41: phase inconnue « {phase} »`)
	local policy: InvariantPolicy = {}
	for _, m in ipairs(registry) do
		policy[m.id] = enabled[m.id] == true
	end
	return policy
end

return Policies
