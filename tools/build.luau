--!strict
-- PROJET EXPEDITION — build jouable (ETAT-ET-SUITE §4). Chaîne le pipeline darklua :
--   1. rojo sourcemap default.project.json -> sourcemap.json (topologie DataModel canonique).
--   2. darklua process src/{shared,server,client} -> .build/processed/* : convertit les requires par
--      alias `@Shared/...` (résolus hors Roblox par .luaurc) en requires par instance résolvables au
--      runtime, via convert_require path->roblox + rojo_sourcemap (.darklua.json). Les requires par
--      instance déjà présents dans le runtime ne sont pas touchés (seuls les requires-chaîne le sont).
--   3. rojo build build.project.json -> .build/ProjetExpedition.rbxl (arbre identique à default).
-- src/atelier n'est PAS traité (requires @lune non mappables sur des instances Roblox) et n'est pas
-- dans l'arbre de build. Lancer : lune run tools/build
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local fs = require("@lune/fs")

local SOURCEMAP = "sourcemap.json"
local OUT_PLACE = ".build/ProjetExpedition.rbxl"
local PROCESSED = ".build/processed"
-- Zones du runtime consommées par la place jouable (mirroir de default.project.json / build.project.json).
local ZONES = {
	{ src = "src/shared", out = ".build/processed/shared" },
	{ src = "src/server", out = ".build/processed/server" },
	{ src = "src/client", out = ".build/processed/client" },
}

local function run(label: string, program: string, args: { string })
	stdio.write("\n▶ " .. label .. "\n")
	local res = process.exec(program, args)
	if #res.stdout > 0 then
		stdio.write(res.stdout)
	end
	if not res.ok then
		if #res.stderr > 0 then
			stdio.write(res.stderr)
		end
		stdio.write("\n✗ ÉCHEC : " .. label .. " (code " .. tostring(res.code) .. ")\n")
		process.exit(if res.code ~= 0 then res.code else 1)
	end
end

-- 0. NETTOYAGE : darklua process n'efface pas la sortie -> les fichiers supprimés/renommés du source y
-- restent et sont buildés en DOUBLON (bug observé : ancien menu + ancienne caméra custom). On repart de zéro.
if fs.isDir(PROCESSED) then
	fs.removeDir(PROCESSED)
end

-- 1. Sourcemap canonique (darklua y lit où chaque fichier atterrit dans le DataModel).
run(
	"rojo sourcemap (default.project.json)",
	"rojo",
	{ "sourcemap", "default.project.json", "--output", SOURCEMAP }
)

-- 2. Conversion des requires alias -> instance, zone par zone.
for _, zone in ipairs(ZONES) do
	run(
		"darklua process " .. zone.src .. " -> " .. zone.out,
		"darklua",
		{ "process", zone.src, zone.out }
	)
end

-- 3. Place jouable à partir de la sortie transformée.
run(
	"rojo build (build.project.json)",
	"rojo",
	{ "build", "build.project.json", "--output", OUT_PLACE }
)

stdio.write("\n✓ Build jouable : " .. OUT_PLACE .. "\n")
