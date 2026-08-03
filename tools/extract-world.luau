local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local game = roblox.deserializePlace(fs.readFile("map.rbxl"))
local ws = game:GetService("Workspace")
local allZones = ws.Map["All Zones"]

-- folder de zone -> nom interne (Hub + Map01..Map13)
local MAP = {
	["Spawn_Zone"]="Hub",
	["Ancient Ruins_Zone"]="Map01", ["Corrupted Volcano_Zone"]="Map02",
	["Cyber City_Zone"]="Map03", ["Galactic Paradise_Zone"]="Map04",
	["AlienTech_Zone"]="Map05", ["Heaven_Zone"]="Map06", ["Magic_Zone"]="Map07",
	["Samurai Land_Zone"]="Map08", ["Spooky_Zone"]="Map09", ["Tiki Island_Zone"]="Map10",
	["Jungle_Zone"]="Map11", ["Island_Zone"]="Map12", ["Secret World_Zone"]="Map13",
}

local total = 0
for _, folder in ipairs(allZones:GetChildren()) do
	local internal = MAP[folder.Name]
	if internal then
		local model = folder:FindFirstChild(folder.Name) -- Model interne homonyme
		if model then
			model.Name = internal
			local bin = roblox.serializeModel({ model })
			local path = "assets/world/" .. internal .. ".rbxm"
			fs.writeFile(path, bin)
			total += #bin
			-- repérer un point d'arrivée
			local sp = model:FindFirstChild("SpawnPoint") or model:FindFirstChild("Spawn")
				or model:FindFirstChildWhichIsA("SpawnLocation", true)
			print(string.format("  %-6s <- %-24s  %6.1f Ko  descend=%-4d  arrivée=%s",
				internal, folder.Name, #bin/1024, #model:GetDescendants(),
				sp and (sp.Name.."/"..sp.ClassName) or "AUCUNE"))
		end
	end
end
print(string.format("TOTAL = %.1f Mo", total/1024/1024))
