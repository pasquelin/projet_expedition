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

export type FactsMetrics = {
	reachableStateCount: number,
	roomCount: number,
	connectionCount: number,
	bfsRuns: number,
}

export type ValidationFacts = {
	ok: true,
	order: Types.MechanismOrder,
	reachableStates: { EncodedState },
	reachableRoomsByState: { [EncodedState]: RoomSet },
	returnableRoomsByState: { [EncodedState]: RoomSet },
	heavyCarryRoomsByState: { [EncodedState]: RoomSet },
	heavyExtractRoomsByState: { [EncodedState]: RoomSet },
	actionableMechanismsByState: { [EncodedState]: { MechanismId } },
	everReachableRooms: RoomSet,
	everHeavyExtractRooms: RoomSet,
	metrics: FactsMetrics,
}

export type FactsFailure = { ok: false, reasonCode: string, countedStates: number }
export type BuildResult = ValidationFacts | FactsFailure

-- Contrat d'un module d'invariant (doc §47.2, VC-38..VC-40). Un invariant est PUR, n'écrit jamais
-- dans facts, et retourne une LISTE de verdicts (vide si conforme).
export type InvariantModule = {
	id: Types.InvariantId,
	label: string,
	factsUsed: { string },
	check: (
		monument: Monument,
		facts: ValidationFacts,
		context: Types.ValidationContext
	) -> { Types.InvariantVerdict },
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

-- buildFacts : appelé UNE fois par validate (VC-35). Calcule les quatre ensembles par état + unions.
-- Les unions itèrent la liste ORDONNÉE monument.rooms (jamais pairs sur un RoomSet) -> déterministe.
function Facts.buildFacts(
	monument: Monument,
	startState: GlobalState,
	limits: ExploreLimits
): BuildResult
	local exploration = Facts.exploreStates(monument, startState, limits)
	if not exploration.ok then
		return {
			ok = false,
			reasonCode = exploration.reasonCode :: string,
			countedStates = exploration.countedStates :: number,
		}
	end

	local order = monument.mechanismOrder
	local reachableStates = exploration.reachableStates :: { EncodedState }
	local reachableRoomsByState = exploration.reachableRoomsByState :: { [EncodedState]: RoomSet }
	local actionableByState = exploration.actionableByState :: { [EncodedState]: { MechanismId } }

	local returnableRoomsByState: { [EncodedState]: RoomSet } = {}
	local heavyCarryRoomsByState: { [EncodedState]: RoomSet } = {}
	local heavyExtractRoomsByState: { [EncodedState]: RoomSet } = {}
	local everReachableRooms: RoomSet = {}
	local everHeavyExtractRooms: RoomSet = {}

	local camp = monument.campRoomId
	for _, code in ipairs(reachableStates) do
		local state = StateCodec.decode(code, order)
		returnableRoomsByState[code] =
			Reachability.backwardTo(monument, state, camp, Traversal.canTraverseNormally)
		heavyCarryRoomsByState[code] =
			Reachability.backwardTo(monument, state, camp, Traversal.canTraverseWithHeavy)
		local extract = Reachability.backwardTo(monument, state, camp, Traversal.canMoveHeavyObject)
		heavyExtractRoomsByState[code] = extract

		local reach = reachableRoomsByState[code]
		for _, room in ipairs(monument.rooms) do
			if reach[room.id] then
				everReachableRooms[room.id] = true
			end
			if extract[room.id] then
				everHeavyExtractRooms[room.id] = true
			end
		end
	end

	return {
		ok = true,
		order = order,
		reachableStates = reachableStates,
		reachableRoomsByState = reachableRoomsByState,
		returnableRoomsByState = returnableRoomsByState,
		heavyCarryRoomsByState = heavyCarryRoomsByState,
		heavyExtractRoomsByState = heavyExtractRoomsByState,
		actionableMechanismsByState = actionableByState,
		everReachableRooms = everReachableRooms,
		everHeavyExtractRooms = everHeavyExtractRooms,
		metrics = {
			reachableStateCount = #reachableStates,
			roomCount = #monument.rooms,
			connectionCount = #monument.connections,
			bfsRuns = #reachableStates * 4, -- 1 forward (explore) + 3 backward par état
		},
	}
end

return Facts
