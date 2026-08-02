--!strict
-- PROJET EXPEDITION — Registre ORDONNÉ des invariants (doc §47.2, VC-40).
-- Ajouter un invariant = créer son module + l'inscrire ici. AUCUN autre fichier n'est modifié.
local Facts = require("@Shared/Validator/Facts")

local INV01 = require("@Shared/Validator/Invariants/INV01_ReturnToCamp")

local registry: { Facts.InvariantModule } = {
	INV01,
}

return registry
