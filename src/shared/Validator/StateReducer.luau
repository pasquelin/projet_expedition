--!strict
-- PROJET EXPEDITION — Réducteur d'état (doc cœur §49, VC-48). applyMechanism retourne TOUJOURS une
-- nouvelle table (immutabilité). simulate/commit arrivent en V10. Zone PURE.
local Types = require("@Shared/Types/Validator")

type GlobalState = Types.GlobalState
type MechanismId = Types.MechanismId

local StateReducer = {}

function StateReducer.applyMechanism(
	state: GlobalState,
	id: MechanismId,
	value: string
): GlobalState
	local updated = table.clone(state)
	updated[id] = value
	return updated
end

export type MechanismEvent = { mechanismId: MechanismId, value: string }

-- simulate retourne TOUJOURS une nouvelle table, ne mute jamais la source (VC-48/09).
function StateReducer.simulate(state: GlobalState, event: MechanismEvent): GlobalState
	return StateReducer.applyMechanism(state, event.mechanismId, event.value)
end

-- commit n'est appelé qu'APRÈS un rapport favorable (VC-49) — cette garde vit dans l'orchestrateur
-- runtime (TransactionService, Spec 3). Ici : application immuable, identique à simulate.
function StateReducer.commit(state: GlobalState, event: MechanismEvent): GlobalState
	return StateReducer.applyMechanism(state, event.mechanismId, event.value)
end

return StateReducer
