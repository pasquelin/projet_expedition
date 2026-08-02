--!strict
-- PROJET EXPEDITION — Valeurs fermées de l'attribut CarryKind (voir Declarations/CharacterAttributes).
-- SOURCE UNIQUE : une faute de frappe dans une comparaison (« HEAVEY ») désactiverait silencieusement
-- le malus de portage. HEAVY = 2 mains (R-GD-13/14) ; LIGHT = objet en main (R-GD-82) ; DOWNED = allié
-- porté (§4.3). Distinct de LootClass (enum de butin, Annexe B). Zone PURE (data uniquement).
return {
	HEAVY = "HEAVY",
	LIGHT = "LIGHT",
	DOWNED = "DOWNED",
}
