--!strict
-- PROJET EXPEDITION — Issues de fin de partie (CORE §1.4, enum FERMÉ esprit R-EN-52). Une partie se termine
-- par EXACTEMENT une de ces trois issues. SEULE l'extraction fait compter le butin (countsScore) ; wipe et
-- timeout = score 0. SOURCE UNIQUE de ces valeurs (⛔ zéro duplication). Zone PURE (data + fonctions pures).
local MatchIssue = {}

MatchIssue.EXTRACTION = "EXTRACTION" -- toute l'équipe vivante ressort par le PORTAIL DE SORTIE
MatchIssue.WIPE = "WIPE" -- anéantissement : tous morts (vies épuisées)
MatchIssue.TIMEOUT = "TIMEOUT" -- chrono de la map écoulé

-- Le butin ne compte QUE si l'équipe s'extrait (CORE §1.4). SOURCE UNIQUE de cette règle.
function MatchIssue.countsScore(issue: string): boolean
	return issue == MatchIssue.EXTRACTION
end

return MatchIssue
