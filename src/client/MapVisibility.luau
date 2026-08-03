--!strict
-- PROJET EXPEDITION — MapVisibility (client) : n'affiche QUE la carte où se trouve le joueur local ;
-- rend toutes les AUTRES cartes invisibles — géométrie (LocalTransparencyModifier) ET labels/écrans
-- (BillboardGui/SurfaceGui.Enabled). Invisibilité LOCALE : ne touche NI les fichiers, NI le serveur, NI
-- les autres joueurs. La carte courante est DÉTERMINISTE : le nom du portail pressé (`Portal_<Map>`) donne
-- la destination ; au spawn on est sur le hall `Launch`. Runtime : require par instance.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer

local MapVisibility = {}

local PREFIX = "Portal_"
local START_MAP = "Launch" -- carte d'apparition (le hall)

local currentMap: string? = nil

local function mapsFolder(): Instance?
	return Workspace:FindFirstChild("Maps")
end

-- Affiche ou masque UNE carte (toutes ses Part + tous ses labels/écrans), localement.
local function setMapShown(map: Instance, shown: boolean)
	for _, inst in ipairs(map:GetDescendants()) do
		if inst:IsA("BasePart") then
			inst.LocalTransparencyModifier = if shown then 0 else 1
		elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
			inst.Enabled = shown
		end
	end
end

-- N'affiche que la carte `mapName` ; masque toutes les autres. `force` ré-applique même si inchangé.
local function showOnly(mapName: string, force: boolean?)
	if mapName == currentMap and not force then
		return
	end
	currentMap = mapName
	local maps = mapsFolder()
	if not maps then
		return
	end
	for _, map in ipairs(maps:GetChildren()) do
		setMapShown(map, map.Name == mapName)
	end
end

function MapVisibility.init()
	-- Au spawn / respawn : on réapparaît au hall (RespawnLocation) -> n'afficher que Launch.
	local function toStart()
		showOnly(START_MAP, true)
	end
	if player.Character then
		toStart()
	end
	player.CharacterAdded:Connect(toStart)

	-- À chaque téléport : le portail pressé donne la destination -> n'afficher que cette carte.
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, plr: Player)
		if plr ~= player or prompt.Name ~= "PortalPrompt" then
			return
		end
		local part = prompt.Parent
		if part and string.sub(part.Name, 1, #PREFIX) == PREFIX then
			showOnly(string.sub(part.Name, #PREFIX + 1))
		end
	end)

	-- Si les cartes se synchronisent après coup (Rojo), ré-appliquer l'état courant.
	local maps = mapsFolder()
	if maps then
		maps.ChildAdded:Connect(function()
			if currentMap then
				showOnly(currentMap, true)
			end
		end)
	end
end

return MapVisibility
