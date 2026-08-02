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

return StateReducer
