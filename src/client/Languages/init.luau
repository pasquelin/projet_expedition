--!strict
-- PROJET EXPEDITION — Languages : INDEX des langues. Un fichier par langue (fr, en, …), regroupés ici par
-- préfixe de langue (celui de LocalizationService.RobloxLocaleId : "fr", "en"…). `fr` = référence / repli.
-- Ajouter une langue = créer `Languages/<xx>.luau` (mêmes clés que fr) et l'ajouter à cette table.
local Languages: { [string]: { [string]: string } } = {
	fr = require(script.fr),
	en = require(script.en),
}

return Languages
