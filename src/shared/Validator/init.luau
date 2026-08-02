--!strict
-- PROJET EXPEDITION — Validateur (salle × états) : API unique validate() (doc cœur §41, §48, §51).
-- Faits d'abord (buildFacts UNE fois, VC-35), invariants ensuite (registre ordonné, selon la
-- politique). Erreur de contrat -> assert (VC-50) ; invariant violé -> verdict (résultat normal).
-- Zone PURE : aucun game/workspace/Instance/pairs.
local Types = require("@Shared/Types/Validator")
local Facts = require("@Shared/Validator/Facts")
local registry = require("@Shared/Validator/Invariants")

type Monument = Types.Monument
type GlobalState = Types.GlobalState
type ValidationContext = Types.ValidationContext
type InvariantPolicy = Types.InvariantPolicy
type ValidationReport = Types.ValidationReport
type InvariantVerdict = Types.InvariantVerdict

local DEFAULT_MAX_REACHABLE_STATES = 128 -- V1 (R-EN-53) ; [À MESURER]

local Validator = {}
Validator.Policies = require("@Shared/Validator/Policies")
Validator.StateReducer = require("@Shared/Validator/StateReducer")

function Validator.validate(
	monument: Monument,
	state: GlobalState,
	context: ValidationContext,
	policy: InvariantPolicy
): ValidationReport
	-- Erreurs de contrat (entrée malformée) -> assert immédiat (VC-10/50).
	assert(monument.campRoomId ~= nil, "VC-10: camp absent du monument")
	assert(monument.roomIndex[monument.campRoomId] ~= nil, "VC-10: campRoomId inconnu")
	-- Politique EXHAUSTIVE : chaque invariant du registre doit y figurer (VC-41).
	for _, m in ipairs(registry) do
		assert(policy[m.id] ~= nil, `VC-41: politique incomplète, invariant {m.id} absent`)
	end

	local facts =
		Facts.buildFacts(monument, state, { maxReachableStates = DEFAULT_MAX_REACHABLE_STATES })

	if not facts.ok then
		return {
			ok = false,
			phase = context.phase,
			checkedInvariants = {},
			failures = {
				{
					ok = false,
					invariantId = "FACTS",
					reasonCode = facts.reasonCode,
					message = "exploration des états interrompue",
				},
			},
			metrics = {
				reachableStateCount = facts.countedStates,
				roomCount = #monument.rooms,
				connectionCount = #monument.connections,
				bfsRuns = 0,
				durationMs = 0,
				factsCacheHit = false,
			},
		}
	end

	local checkedInvariants: { string } = {}
	local failures: { InvariantVerdict } = {}
	for _, m in ipairs(registry) do
		if policy[m.id] then
			checkedInvariants[#checkedInvariants + 1] = m.id
			for _, verdict in ipairs(m.check(monument, facts, context)) do
				failures[#failures + 1] = verdict
			end
		end
	end

	return {
		ok = #failures == 0,
		phase = context.phase,
		checkedInvariants = checkedInvariants,
		failures = failures,
		-- durationMs/factsCacheHit constants -> rapport déterministe bit pour bit (VC-03).
		metrics = {
			reachableStateCount = facts.metrics.reachableStateCount,
			roomCount = facts.metrics.roomCount,
			connectionCount = facts.metrics.connectionCount,
			bfsRuns = facts.metrics.bfsRuns,
			durationMs = 0,
			factsCacheHit = false,
		},
	}
end

return Validator
