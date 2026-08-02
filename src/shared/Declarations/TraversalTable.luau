--!strict
-- PROJET EXPEDITION — Table normative de traversabilité EN DONNÉES (doc cœur §44.3, R-EN-16, VC-26).
-- La règle de traversabilité vit ici et NULLE PART ailleurs. Les constructeurs de connexions
-- (tests, générateur) utilisent ces presets ; le validateur lit les masques via Traversal.
-- Zone PURE : aucun game/workspace/Instance/pairs.

local CAP = { WALK = 1, CLIMB = 2, SWIM = 4, HEAVY = 8, DROP_ONLY = 16 }
local W, C, S, H, D = CAP.WALK, CAP.CLIMB, CAP.SWIM, CAP.HEAVY, CAP.DROP_ONLY

local TraversalTable = {}
TraversalTable.CAP = CAP

-- Presets à masque fixe (indépendants de l'état).
TraversalTable.STAIR_INTACT = { forward = W + H, backward = W + H }
TraversalTable.STAIR_COLLAPSED = { forward = 0, backward = 0 }
TraversalTable.LADDER = { forward = C, backward = C } -- échelle/corniche : jamais le lourd
TraversalTable.BRIDGE_BUILT = { forward = W + H, backward = W + H }
TraversalTable.BRIDGE_ABSENT = { forward = 0, backward = 0 }
TraversalTable.SHAFT_ACTIVE = { forward = D, backward = 0 } -- puits : objet lâché seul, jamais le joueur

-- Presets à état (à placer dans Connection.properties.stateOverrides), keyés par valeur de mécanisme.
TraversalTable.ELEVATOR = {
	BROKEN = { forward = 0, backward = 0 },
	FIXED = { forward = W + H, backward = W + H },
}
TraversalTable.TUNNEL_WATER = {
	WATER_LOW = { forward = W + H, backward = W + H },
	WATER_HIGH = { forward = S, backward = S }, -- nage oui, portage lourd non
}
TraversalTable.ONE_WAY_SHORTCUT = {
	CLOSED = { forward = 0, backward = W }, -- ouvrable depuis le côté profond (R-GD-28)
	OPEN = { forward = W + H, backward = W + H },
}

return TraversalTable
