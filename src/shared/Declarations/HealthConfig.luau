--!strict
-- PROJET EXPEDITION — Santé & dégâts en DONNÉES (§4.4, R-GD-16/57). [À CALIBRER]. Source de dégâts V1 =
-- la CHUTE (universelle, exploite le relief, télégraphiée par la hauteur : R-GD-57 « pas de mort sans
-- avertissement »). Les profondeurs 0-1 restent peu létales (R-GD-56). Zone PURE (data uniquement).
return {
	maxHealth = 100,
	safeFallStuds = 12, -- chute en dessous : aucun dégât (marches, sauts normaux)
	damagePerStud = 5, -- au-delà : dégâts par stud de chute
	downedCrawlMul = 0.35, -- vitesse en BLESSÉ : le joueur rampe (§4.4)
}
