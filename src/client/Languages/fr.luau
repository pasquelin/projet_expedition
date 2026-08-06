--!strict
-- PROJET EXPEDITION — Langue FRANÇAIS (référence / repli). Une entrée par CLÉ ; `{param}` = valeur dynamique
-- (nombre, nom, map…). ⛔ Mêmes clés dans TOUTES les langues (voir Languages/init pour l'index).
local fr: { [string]: string } = {
	common_join = "Rejoindre",
	common_leave = "Quitter",
	common_cancel = "Annuler",
	common_ignore = "Ignorer",

	party_invite = "Inviter",
	party_team = "Équipe ({count})",
	party_role = "Rôle",
	party_title = "Équipe {count}/4",
	party_kick = "Exclure",

	invite_title = "Invitation",
	invite_offer = "{name} t'invite dans son équipe.",

	portal_join_title = "Équipe",
	portal_join_message = "Ton équipe joue ailleurs. Rejoindre l'équipe, ou la quitter pour aller sur cette map ?",
	portal_busy_title = "Équipe en expédition",
	portal_busy_message = "Ton équipe est déjà en expédition — tu ne peux pas la rejoindre maintenant. Quitter l'équipe pour partir seul sur cette map, ou annuler ?",
	portal_busy_leave = "Quitter et partir",

	role_scout_label = "Éclaireur",
	role_carrier_label = "Porteur",
	role_technician_label = "Technicien",
	role_medic_label = "Médecin",
	role_scout_tag = "Repère les pièges",
	role_carrier_tag = "Porte les objets lourds",
	role_technician_tag = "Active les mécanismes plus vite",
	role_medic_tag = "Réanime les alliés à terre",

	end_extraction = "EXTRACTION — BUTIN SÉCURISÉ",
	end_wipe = "ÉQUIPE ANÉANTIE — 0",
	end_timeout = "TEMPS ÉCOULÉ — 0",
	end_over = "PARTIE TERMINÉE",
	end_secured = "BUTIN SÉCURISÉ",
	end_deaths = "Morts : {count}",
	end_score = "SCORE : {score}",

	state_downed = "🩸 BLESSÉ — relève-toi avant l'hémorragie",
	state_spectating = "☠ Vies épuisées — spectateur",

	carry_heavy = "🗿 Objet lourd porté (2 mains) — [G] / [X manette] pour lâcher",
	carry_downed = "🧑 Coéquipier porté — [G] / [X manette] pour lâcher",
	carry_default = "📦 Objet porté — [G] / [X manette] pour lâcher",

	intro_go = "GO",

	loading_title = "PROJET EXPEDITION",
	loading_dots = "Chargement",

	compass_n = "N",
	compass_e = "E",
	compass_s = "S",
	compass_o = "O",

	loc_unknown = "?",
	loc_expedition = "Expédition : {map}",
	loc_preparation = "Préparation : {map}",
	loc_hub = "Hub",

	notice_no_kit = "Aucun kit de réanimation.",
	notice_revived = "Relevé !",
	notice_server_unavailable = "Serveur indisponible, réessaie.",
	notice_no_team = "Tu n'as pas d'équipe.",
	notice_team_busy = "Ton équipe est en expédition — attends qu'elle revienne.",
	notice_team_at_hub = "Ton équipe est déjà au Hub avec toi.",
	notice_join_failed = "Impossible de rejoindre l'équipe (pleine ou introuvable).",
	notice_kicked = "Tu as été exclu de l'équipe.",
	notice_joined_busy = "Tu as rejoint l'équipe — elle est en expédition. Tu la rejoindras à son retour (« Rejoindre mon équipe »).",
	notice_joined = "Tu as rejoint l'équipe. Utilise « Rejoindre mon équipe » pour la retrouver.",
	notice_fell = "Tu es tombé — respawn au camp ({lives} vies)",
	notice_lives_out = "Vies épuisées — tu observes l'équipe.",
	notice_too_tired = "Trop épuisé pour porter.",
	notice_danger = "La relique s'éveille — le Danger monte !",
	notice_secured = "Sécurisé ! (+{value})",
	notice_exhausted_drop = "Épuisé — tu lâches l'objet !",
	notice_resource = "+{amount} {kind}",
}

return fr
