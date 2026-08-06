--!strict
-- PROJET EXPEDITION — Loc : localisation CÔTÉ CLIENT. Résout une CLÉ (Declarations/Strings) -> texte dans la
-- LANGUE du joueur, déduite de `LocalizationService.RobloxLocaleId` (langue Roblox in-experience). Écoute les
-- CHANGEMENTS de langue EN DIRECT (menu Roblox) et émet `Loc.changed` : les écrans s'y abonnent pour se
-- redessiner sans relancer. Repli sur le français (référence) puis sur la clé brute. Substitue les `{param}`.
-- ⛔ SOURCE UNIQUE d'accès aux textes d'UI côté client.
local LocalizationService = game:GetService("LocalizationService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Languages = require(script.Parent.Languages)

local Loc = {}

-- Langue courante (préfixe : "fr", "en"…). Ordre des sources :
--   1) Override de TEST : attribut Workspace `ForceLocale` (ex. "en") — pratique en Studio pour tester.
--   2) En STUDIO, `RobloxLocaleId` est souvent bloqué à "en-us" -> on privilégie la locale SYSTÈME (le Mac).
--      En LIVE, `RobloxLocaleId` (langue Roblox du joueur / de l'expérience) fait foi.
-- Repli final : "fr" (référence). ⛔ ne prendre qu'une langue RÉELLEMENT présente dans Languages.
local function detect(): string
	local forced = Workspace:GetAttribute("ForceLocale")
	if typeof(forced) == "string" and Languages[(forced :: string):lower()] then
		return (forced :: string):lower()
	end
	-- En STUDIO, RobloxLocaleId ET SystemLocaleId renvoient "en-us" (pas la vraie langue) -> on force le
	-- DÉFAUT sur la langue primaire "fr" ; pour tester une autre langue, poser l'attribut Workspace `ForceLocale`.
	if RunService:IsStudio() then
		return "fr"
	end
	-- En LIVE : langue Roblox du joueur, puis locale système, puis repli fr.
	for _, id in { LocalizationService.RobloxLocaleId, LocalizationService.SystemLocaleId } do
		local lang = id:sub(1, 2):lower()
		if Languages[lang] then
			return lang
		end
	end
	return "fr"
end

local current = detect()

-- Signal émis quand la langue change EN DIRECT : les écrans s'y abonnent pour re-appliquer leurs textes.
local changedEvent = Instance.new("BindableEvent")
Loc.changed = changedEvent.Event

local function onMaybeChanged()
	local next = detect()
	if next ~= current then
		current = next
		changedEvent:Fire()
	end
end
LocalizationService:GetPropertyChangedSignal("RobloxLocaleId"):Connect(onMaybeChanged)
LocalizationService:GetPropertyChangedSignal("SystemLocaleId"):Connect(onMaybeChanged)
Workspace:GetAttributeChangedSignal("ForceLocale"):Connect(onMaybeChanged)

-- Substitue les placeholders `{param}` (un {param} sans valeur est laissé tel quel).
local function fill(template: string, args: { [string]: any }?): string
	if not args then
		return template
	end
	return (
		template:gsub("{(%w+)}", function(name: string): string
			local value = args[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	)
end

-- Texte localisé de `key` dans la langue courante (repli FR, puis la clé brute). `args` = valeurs des {param}.
function Loc.get(key: string, args: { [string]: any }?): string
	local dict = Languages[current] or Languages.fr
	local template = dict[key] or Languages.fr[key] or key
	return fill(template, args)
end

return Loc
