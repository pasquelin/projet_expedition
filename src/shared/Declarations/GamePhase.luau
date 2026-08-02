--!strict
-- PROJET EXPEDITION — Phases de partie (doc §3.1, enum FERMÉ R-EN-52). Le jeu DÉMARRE en PREPARATION
-- (camp/équipement/briefing, 20-30 s, ligne 170 du CORE), PAS en EXPEDITION. LOADING = chargement de la carte,
-- phase serveur transitoire (< 5 s). Zone PURE (data uniquement).
return {
	LOBBY = "LOBBY", -- attente, composition d'équipe
	LOADING = "LOADING", -- chargement de la carte (< 5 s)
	PREPARATION = "PREPARATION", -- camp, équipement, briefing — phase de départ
	EXPEDITION = "EXPEDITION", -- cœur de partie, Danger 0->4
	COLLAPSE = "COLLAPSE", -- Danger 5, le monument se referme
	SCORING = "SCORING", -- résultat, classement
}
