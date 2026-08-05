--!strict
-- PROJET EXPEDITION — Rôles (enum FERMÉ R-EN-52 ; CORE §2.3). Choisis en Préparation, doublons autorisés,
-- égaux pour tous, jamais achetés ni débloqués. Un rôle rend meilleur/plus rapide, JAMAIS le seul à pouvoir
-- agir. Wording joueur = ANGLAIS (CORE Partie III). SOURCE UNIQUE des valeurs de rôle (⛔ zéro duplication).
-- Zone PURE (data + fonctions pures, aucune API Roblox). Déterministe : ipairs sur liste ordonnée.
local Role = {}

Role.SCOUT = "SCOUT"
Role.CARRIER = "CARRIER"
Role.TECHNICIAN = "TECHNICIAN"
Role.MEDIC = "MEDIC"

-- Ordre d'affichage des cartes en Préparation (liste ordonnée = itération déterministe).
-- (La présentation réglable — libellé, tagline, couleur — vit dans Config.Roles, pas ici.)
Role.ORDER = { Role.SCOUT, Role.CARRIER, Role.TECHNICIAN, Role.MEDIC }

-- true ssi `role` est une valeur de rôle valide (garde d'autorité : le serveur ne stocke qu'un rôle connu).
function Role.isValid(role: unknown): boolean
	for _, r in ipairs(Role.ORDER) do
		if role == r then
			return true
		end
	end
	return false
end

return Role
