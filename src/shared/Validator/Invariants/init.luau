--!strict
-- PROJET EXPEDITION — Registre ORDONNÉ des invariants (doc §47.2, VC-40).
-- Ajouter un invariant = créer son module + l'inscrire ici. AUCUN autre fichier n'est modifié.
local Facts = require("@Shared/Validator/Facts")

local INV01 = require("@Shared/Validator/Invariants/INV01_ReturnToCamp")
local INV02 = require("@Shared/Validator/Invariants/INV02_Solvability")
local INV03 = require("@Shared/Validator/Invariants/INV03_NoDeadState")
local INV04 = require("@Shared/Validator/Invariants/INV04_MechanismOrder")
local INV05 = require("@Shared/Validator/Invariants/INV05_HeavyLogistics")
local INV06 = require("@Shared/Validator/Invariants/INV06_VerticalBidirectional")
local INV07 = require("@Shared/Validator/Invariants/INV07_ShortcutsGuaranteed")
local INV08 = require("@Shared/Validator/Invariants/INV08_Budget")
local INV09 = require("@Shared/Validator/Invariants/INV09_GeometricIntegrity")

-- Ordonné par identifiant. INV-10..17 (runtime) seront insérés à leur place.
local registry: { Facts.InvariantModule } = {
	INV01,
	INV02,
	INV03,
	INV04,
	INV05,
	INV06,
	INV07,
	INV08,
	INV09,
}

return registry
