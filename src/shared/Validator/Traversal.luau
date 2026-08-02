--!strict
-- PROJET EXPEDITION — Résolution des capacités de traversée (doc cœur §44, VC-23..VC-25).
-- SEUL point traduisant (arête, état, sens) -> capacités (VC-24). Pur, sans allocation.
-- Zone PURE : aucun game/workspace/Instance/pairs.
local Types = require("@Shared/Types/Validator")
local TraversalTable = require("@Shared/Declarations/TraversalTable")

type Connection = Types.Connection
type GlobalState = Types.GlobalState
type TraversalMask = Types.TraversalMask
export type TraversalDirection = "FORWARD" | "BACKWARD"

local CAP = TraversalTable.CAP
local NORMAL = CAP.WALK + CAP.CLIMB + CAP.SWIM

local Traversal = {}
Traversal.CAP = CAP

-- FORWARD : fromRoomId -> toRoomId. BACKWARD : toRoomId -> fromRoomId (VC-23).
function Traversal.resolveCapabilities(
	connection: Connection,
	state: GlobalState,
	direction: TraversalDirection
): TraversalMask
	local props = connection.properties
	local mechId = connection.mechanismId
	local overrides = props.stateOverrides
	if mechId ~= nil and overrides ~= nil then
		local value = state[mechId]
		if value ~= nil then
			local override = overrides[value]
			if override ~= nil then
				return if direction == "FORWARD" then override.forward else override.backward
			end
		end
	end
	return if direction == "FORWARD" then props.forwardBase else props.backwardBase
end

-- Trois prédicats DISTINCTS et non interchangeables (VC-25).
function Traversal.canTraverseNormally(
	mask: TraversalMask
): boolean -- joueur non chargé, exclut DROP_ONLY
	return bit32.band(mask, NORMAL) ~= 0
end

function Traversal.canTraverseWithHeavy(
	mask: TraversalMask
): boolean -- joueur portant un HEAVY, exclut DROP_ONLY
	return bit32.band(mask, CAP.HEAVY) ~= 0
end

function Traversal.canMoveHeavyObject(
	mask: TraversalMask
): boolean -- objet porté OU lâché, inclut DROP_ONLY
	return bit32.band(mask, CAP.HEAVY + CAP.DROP_ONLY) ~= 0
end

return Traversal
