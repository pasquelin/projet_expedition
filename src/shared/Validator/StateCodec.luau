--!strict
-- PROJET EXPEDITION — Encodage déterministe des états (doc cœur §43, VC-18..VC-22).
-- Zone PURE : aucun game/workspace/Instance/pairs (selene expedition-pure).
local Types = require("@Shared/Types/Validator")

type GlobalState = Types.GlobalState
type MechanismOrder = Types.MechanismOrder
type Mechanism = Types.Mechanism
type EncodedState = Types.EncodedState
type StateKey = Types.StateKey

local StateCodec = {}

-- Construit l'ordre canonique UNE fois, trié par mechanismId croissant (VC-18).
-- Source unique du déterminisme de l'encodage.
function StateCodec.build(mechanisms: { Mechanism }): MechanismOrder
	local sorted = table.clone(mechanisms)
	table.sort(sorted, function(a, b)
		return a.id < b.id
	end)

	local order: MechanismOrder = {}
	local weight = 1
	local capacity = 1
	for _, m in ipairs(sorted) do
		local valueIndex: { [string]: number } = {}
		for i, v in ipairs(m.values) do
			valueIndex[v] = i - 1
		end
		local domainSize = #m.values
		table.insert(order, {
			mechanismId = m.id,
			values = m.values,
			valueIndex = valueIndex,
			domainSize = domainSize,
			radixWeight = weight,
		})
		weight *= domainSize
		capacity *= domainSize
	end

	-- capacity = Π domainSize doit tenir dans un number exact (VC-19).
	assert(capacity <= 2 ^ 53, "VC-19: espace d'encodage hors de la précision exacte")
	return order
end

function StateCodec.encode(state: GlobalState, order: MechanismOrder): EncodedState
	local code = 0
	for _, e in ipairs(order) do
		local index = e.valueIndex[state[e.mechanismId]]
		assert(index ~= nil, "VC-10: valeur de mécanisme inconnue")
		code += index * e.radixWeight
	end
	return code
end

function StateCodec.decode(code: EncodedState, order: MechanismOrder): GlobalState
	local state: GlobalState = {}
	for _, e in ipairs(order) do
		local index = math.floor(code / e.radixWeight) % e.domainSize
		state[e.mechanismId] = e.values[index + 1]
	end
	return state
end

-- StateKey canonique : composants dans l'ordre de mechanismOrder (VC-21).
-- Sert EXCLUSIVEMENT aux rapports/logs/outillage, jamais comme clé de calcul (VC-22).
function StateCodec.toKey(state: GlobalState, order: MechanismOrder): StateKey
	local parts = table.create(#order)
	for i, e in ipairs(order) do
		parts[i] = e.mechanismId .. "=" .. state[e.mechanismId]
	end
	return table.concat(parts, ";")
end

return StateCodec
