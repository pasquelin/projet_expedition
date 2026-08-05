--!strict
-- PROJET EXPEDITION — Contrat d'attributs de personnage : SOURCE UNIQUE des clés partagées entre les
-- writers (CarryService, StatsService, SprintService) et le reader UNIQUE MovementAuthority (R-GD-19).
-- Une clé = une constante ; jamais de chaîne en dur dispersée (une faute de frappe = échec silencieux,
-- l'attribut lu vaut nil et le malus n'est jamais appliqué). Zone PURE (data uniquement).
return {
	CarryKind = "CarryKind", -- "HEAVY" | "LIGHT" | "DOWNED" | nil — nature de l'objet porté
	CarryWeight = "CarryWeight", -- poids de l'objet porté — draine l'Endurance (× facteur)
	CarryAssisted = "CarryAssisted", -- portage à deux : le malus de vitesse est levé (R-GD-15)
	Sprinting = "Sprinting", -- le joueur demande le sprint (Maj / L3)
	CanSprint = "CanSprint", -- Vitesse > 0 : gate le bonus de sprint
	CanCarry = "CanCarry", -- Endurance > 0 : gate la prise d'un objet
	Downed = "Downed", -- BLESSÉ (§4.4) : le joueur rampe, ne porte pas, ne sprinte pas (R-GD-74)
	Frozen = "Frozen", -- intro d'expédition : contrôles bloqués (WalkSpeed/saut 0), MAIS gravité active
}
