--!strict
-- PROJET EXPEDITION — Language ENGLISH. One entry per KEY ; `{param}` = dynamic value. ⛔ Same keys in every
-- language (see Languages/init for the index). Missing key -> Loc falls back to French, then the raw key.
local en: { [string]: string } = {
	common_join = "Join",
	common_leave = "Leave",
	common_cancel = "Cancel",
	common_ignore = "Ignore",

	party_invite = "Invite",
	party_team = "Team ({count})",
	party_role = "Role",
	party_title = "Team {count}/4",
	party_kick = "Kick",

	invite_title = "Invitation",
	invite_offer = "{name} invites you to their team.",

	portal_join_title = "Team",
	portal_join_message = "Your team is playing elsewhere. Join them, or leave the team to go to this map?",
	portal_busy_title = "Team on expedition",
	portal_busy_message = "Your team is already on an expedition — you can't join now. Leave the team to go solo on this map, or cancel?",
	portal_busy_leave = "Leave and go",

	role_scout_label = "Scout",
	role_carrier_label = "Carrier",
	role_technician_label = "Technician",
	role_medic_label = "Medic",
	role_scout_tag = "Spots traps",
	role_carrier_tag = "Hauls the heavy",
	role_technician_tag = "Works mechanisms faster",
	role_medic_tag = "Revives the downed",

	end_extraction = "EXTRACTED — LOOT SECURED",
	end_wipe = "TEAM WIPED — 0",
	end_timeout = "OUT OF TIME — 0",
	end_over = "MATCH OVER",
	end_secured = "LOOT SECURED",
	end_deaths = "Deaths: {count}",
	end_score = "SCORE: {score}",

	state_downed = "🩸 DOWNED — get up before you bleed out",
	state_spectating = "☠ Out of lives — spectating",

	carry_heavy = "🗿 Heavy object (2 hands) — [G] / [X gamepad] to drop",
	carry_downed = "🧑 Carrying a teammate — [G] / [X gamepad] to drop",
	carry_default = "📦 Carrying object — [G] / [X gamepad] to drop",

	intro_go = "GO",

	loading_title = "PROJET EXPEDITION",
	loading_dots = "Loading",

	compass_n = "N",
	compass_e = "E",
	compass_s = "S",
	compass_o = "W",

	loc_unknown = "?",
	loc_expedition = "Expedition: {map}",
	loc_preparation = "Preparation: {map}",
	loc_hub = "Hub",

	notice_no_kit = "No revive kit.",
	notice_revived = "Revived!",
	notice_server_unavailable = "Server unavailable, try again.",
	notice_no_team = "You have no team.",
	notice_team_busy = "Your team is on an expedition — wait for them to return.",
	notice_team_at_hub = "Your team is already at the Hub with you.",
	notice_join_failed = "Can't join the team (full or not found).",
	notice_kicked = "You were removed from the team.",
	notice_joined_busy = "You joined the team — it's on an expedition. You'll join them when they return (\"Rejoin my team\").",
	notice_joined = 'You joined the team. Use "Rejoin my team" to find them.',
	notice_fell = "You fell — respawning at camp ({lives} lives)",
	notice_lives_out = "Out of lives — you're spectating the team.",
	notice_too_tired = "Too exhausted to carry.",
	notice_danger = "The relic awakens — Danger is rising!",
	notice_secured = "Secured! (+{value})",
	notice_exhausted_drop = "Exhausted — you drop the object!",
	notice_resource = "+{amount} {kind}",
}

return en
