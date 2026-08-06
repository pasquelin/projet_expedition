--!strict
-- PROJET EXPEDITION — PortalScan : LECTEUR UNIQUE de la couture « portail » (source unique du contrat
-- asset↔code, partagé par HubPortals (Hub) et PrepFlow (sas de préparation)). Un portail = un `Model` nommé
-- `Portal` portant l'attribut `Destination` (string non vide) et un enfant `Ground` (BasePart, le déclencheur).
-- Pour chaque portail VALIDE sous `container`, appelle `onPortal(ground, dest, model)` ; renvoie le nombre
-- câblé. Chaque appelant ne garde que SON comportement (Hub : effet+entrée sas ; prép : sortie/retour).
-- Require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)

local PortalScan = {}

PortalScan.PORTAL_NAME = "Portal" -- nom du Model (prefab Assets.Models.Portal)
PortalScan.DEST_ATTR = "Destination" -- attribut « où ça emmène » posé sur le Model
-- L'enfant `Ground` (BasePart) d'un Model de couture, sinon nil. Le NOM vit dans Config.Maps.GROUND (zone
-- partagée) : `MapLoader` (shared) le lit aussi, un module serveur ne peut pas lui servir de source.
-- Le VISUEL est libre (arche, coffre…), c'est `Ground` qui porte la zone : changer le modèle 3D ne touche
-- aucune logique.
function PortalScan.groundOf(model: Instance): BasePart?
	local ground = model:FindFirstChild(Config.Maps.GROUND)
	return if ground and ground:IsA("BasePart") then ground else nil
end

function PortalScan.each(container: Instance, onPortal: (BasePart, string, Instance) -> ()): number
	local count = 0
	for _, model in ipairs(container:GetDescendants()) do
		if not (model:IsA("Model") and model.Name == PortalScan.PORTAL_NAME) then
			continue
		end
		local dest = model:GetAttribute(PortalScan.DEST_ATTR)
		local ground = PortalScan.groundOf(model)
		if typeof(dest) ~= "string" or dest == "" or not ground then
			continue
		end
		onPortal(ground, dest :: string, model)
		count += 1
	end
	return count
end

return PortalScan
