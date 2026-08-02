--!strict
-- PROJET EXPEDITION — Parcours imbriqué des états (doc cœur §46, VC-30..VC-33).
-- PRÉCONDITION STRUCTURELLE avant métier : un mécanisme dans une salle INACCESSIBLE dans l'état
-- courant ne produit JAMAIS de transition (VC-30, VC-31). Arrêt dès MAX_REACHABLE_STATES (VC-32).
-- Déterminisme (VC-33) : mechanisms triés + ipairs, visited jamais itérée, file par index. Zone PURE.
local Types = require("@Shared/Types/Validator")
local StateCodec = require("@Shared/Validator/StateCodec")
local Reachability = require("@Shared/Validator/Reachability")
local Traversal = require("@Shared/Validator/Traversal")
local StateReducer = require("@Shared/Validator/StateReducer")

type Monument = Types.Monument
type GlobalState = Types.GlobalState
type EncodedState = Types.EncodedState
type RoomSet = Types.RoomSet
type MechanismId = Types.MechanismId

export type ExploreLimits = { maxReachableStates: number }
export type StateExploration = {
	ok: boolean,
	reasonCode: string?,
	countedStates: number?,
	reachableStates: { EncodedState }?,
	reachableRoomsByState: { [EncodedState]: RoomSet }?,
	actionableByState: { [EncodedState]: { MechanismId } }?,
}

local Facts = {}

function Facts.exploreStates(
	monument: Monument,
	startState: GlobalState,
	limits: ExploreLimits
): StateExploration
	local order = monument.mechanismOrder
	local startCode = StateCodec.encode(startState, order)

	local visited: { [EncodedState]: boolean } = { [startCode] = true }
	local ordered: { EncodedState } = { startCode } -- ordre canonique de sortie
	local queue: { GlobalState } = { startState }
	local head = 1

	local reachableRoomsByState: { [EncodedState]: RoomSet } = {}
	local actionableByState: { [EncodedState]: { MechanismId } } = {}

	while head <= #queue do
		local state = queue[head]
		head += 1
		local code = StateCodec.encode(state, order)

		local reachable = Reachability.forwardFrom(
			monument,
			state,
			monument.campRoomId,
			Traversal.canTraverseNormally
		)
		reachableRoomsByState[code] = reachable

		local actionable: { MechanismId } = {}
		for _, mechanism in ipairs(monument.mechanisms) do
			-- PRÉCONDITION STRUCTURELLE : la salle du mécanisme doit être accessible (VC-30).
			if reachable[mechanism.roomId] then
				local current = state[mechanism.id]
				for _, t in ipairs(mechanism.transitions) do
					-- La précondition métier vient APRÈS la structurelle (VC-31).
					if
						t.from == current
						and (mechanism.precondition == nil or mechanism.precondition(state))
					then
						actionable[#actionable + 1] = mechanism.id
						local nextState = StateReducer.applyMechanism(state, mechanism.id, t.to)
						local nextCode = StateCodec.encode(nextState, order)
						if not visited[nextCode] then
							if #ordered >= limits.maxReachableStates then
								return {
									ok = false,
									reasonCode = "RC-STATES-EXCEEDED",
									countedStates = #ordered,
								}
							end
							visited[nextCode] = true
							ordered[#ordered + 1] = nextCode
							queue[#queue + 1] = nextState
						end
					end
				end
			end
		end
		actionableByState[code] = actionable
	end

	return {
		ok = true,
		reachableStates = ordered,
		reachableRoomsByState = reachableRoomsByState,
		actionableByState = actionableByState,
	}
end

return Facts
