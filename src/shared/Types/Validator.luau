--!strict
-- PROJET EXPEDITION — Types du contrat du validateur (doc cœur §42, VC-11..VC-17).
-- Identifiants stables et triables ; le tri lexicographique est le seul ordre canonique (VC-11).

export type RoomId = string
export type ConnectionId = string
export type MechanismId = string
export type LootId = string
export type ObjectiveId = string
export type PlayerId = string
export type InvariantId = string -- "INV-01" .. "INV-17"

export type EncodedState = number -- entier exact, clé de table (VC-20)
export type StateKey = string -- forme lisible canonique (VC-21/22)
export type TraversalMask = number

export type GlobalState = { [MechanismId]: string } -- associative, jamais itérée directement (VC-16)

export type MechanismOrderEntry = {
	mechanismId: MechanismId,
	values: { string },
	valueIndex: { [string]: number }, -- 0-based
	domainSize: number,
	radixWeight: number, -- produit des domaines précédents
}
export type MechanismOrder = { MechanismOrderEntry }

export type Transition = { from: string, to: string }

export type Mechanism = {
	id: MechanismId,
	roomId: RoomId, -- salle où il est actionnable
	scope: "GLOBAL",
	values: { string }, -- domaine ORDONNÉ, 2 ou 3 valeurs (VC-13)
	initial: string,
	transitions: { Transition }, -- irréversible = absence de la transition inverse (VC-14)
	precondition: ((state: GlobalState) -> boolean)?,
}

export type RoomFunction =
	"CAMP"
	| "ENTRANCE"
	| "HUB"
	| "TRAVERSAL"
	| "COMBAT"
	| "PUZZLE"
	| "TREASURE"
	| "REST"
	| "SECRET"
	| "BOSS"
	| "SANCTUARY"

export type Room = {
	id: RoomId,
	fn: RoomFunction,
	depth: number,
	branchId: string?,
}

export type ConnectorProfile = "DOOR_M" | "GALLERY_L" | "SHAFT_V" | "WATER_S" | "SERVICE_S"

export type StateOverride = { forward: TraversalMask, backward: TraversalMask }

export type ConnectionProperties = {
	forwardBase: TraversalMask,
	backwardBase: TraversalMask,
	stateOverrides: { [string]: StateOverride }?,
}

-- Une connexion porte DEUX masques, un par sens (VC-12).
export type Connection = {
	id: ConnectionId,
	fromRoomId: RoomId,
	toRoomId: RoomId,
	baseProfile: ConnectorProfile,
	mechanismId: MechanismId?,
	properties: ConnectionProperties,
}

export type LootClass = "LIGHT" | "MEDIUM" | "HEAVY" | "RELIC"
export type LootItem = { id: LootId, roomId: RoomId, class: LootClass, value: number }

export type Objective = {
	id: ObjectiveId,
	kind: "REACH_ROOM" | "ACTIVATE_MECHANISM" | "EXTRACT_LOOT",
	priority: "MANDATORY" | "OPTIONAL", -- obligatoire (VC-15)
	targetRoomId: RoomId?,
	targetMechanismId: MechanismId?,
	targetLootId: LootId?,
}

export type Monument = {
	monumentId: string,
	mapVersion: number,
	schemaVersion: number,
	campRoomId: RoomId,
	-- Listes ORDONNÉES par identifiant.
	rooms: { Room },
	connections: { Connection },
	mechanisms: { Mechanism },
	loot: { LootItem },
	objectives: { Objective },
	-- Index dérivés. Lecture seule, JAMAIS itérés.
	roomIndex: { [RoomId]: number },
	connectionIndex: { [ConnectionId]: number },
	connectionsByRoom: { [RoomId]: { ConnectionId } },
	mechanismOrder: MechanismOrder,
	initialState: GlobalState,
	budget: { [string]: number }?,
}

export type ValidationPhase = "GENERATION" | "PRE_LAUNCH" | "RUNTIME" | "COLLAPSE"
export type InvariantPolicy = { [InvariantId]: boolean }

export type ValidationContext = {
	phase: ValidationPhase,
	playerRooms: { [PlayerId]: RoomId }?,
	playerOrder: { PlayerId }?,
	activeObjectives: { ObjectiveId }?,
	discoveredHeavyLoot: { LootId }?,
	carriedHeavyLoot: { { lootId: LootId, carrierId: PlayerId } }?,
	placementReport: { complete: boolean }?,
}

export type RoomSet = { [RoomId]: boolean }

export type ValidationFailureContext = {
	stateKey: StateKey?,
	roomId: RoomId?,
	lootId: LootId?,
	blockingConnections: { ConnectionId }?,
}

export type InvariantVerdict = {
	ok: boolean,
	invariantId: InvariantId,
	reasonCode: string?,
	message: string?, -- lisible, jamais analysé par du code
	context: ValidationFailureContext?,
}

export type ValidationMetrics = {
	reachableStateCount: number,
	roomCount: number,
	connectionCount: number,
	bfsRuns: number,
	durationMs: number,
	factsCacheHit: boolean,
}

export type ValidationReport = {
	ok: boolean,
	phase: ValidationPhase,
	checkedInvariants: { InvariantId }, -- ce qui a été RÉELLEMENT vérifié (VC-44)
	failures: { InvariantVerdict },
	metrics: ValidationMetrics,
}

return {}
