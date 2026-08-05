--!strict
-- PROJET EXPEDITION — tools/save-maps : SAUVEGARDE AUTOMATIQUE de toutes les cartes d'un coup.
--
-- POURQUOI : Rojo ne sait pas remonter la géométrie de Studio vers les fichiers (son two-way est limité au
-- .Source des scripts — d'où les warnings « Cannot change properties besides BaseScript.Source »). Le clic
-- droit « Save to File » carte par carte est la corvée que cet outil supprime.
--
-- COMMENT : quand tu fais Ctrl+S dans Studio, Studio écrit ta place dans un fichier .rbxl. Cet outil
-- SURVEILLE ce .rbxl : à chaque changement, il l'ouvre, découpe Workspace.Maps et réécrit TOUTES les
-- assets/maps/<Nom>.rbxm d'un coup. Un seul Ctrl+S remplace tous les « Save to File ».
--
-- USAGE :
--   lune run tools/save-maps                    -> passe unique depuis map.rbxl
--   lune run tools/save-maps -- <place.rbxl>     -> passe unique depuis une autre place
--   lune run tools/save-maps -- --watch          -> surveille map.rbxl en continu (Ctrl-C pour arrêter)
--   lune run tools/save-maps -- <place> --watch  -> surveille la place donnée
--   options : --interval <s> (période du watch, défaut 1) ; --dry-run (montre sans écrire)
--
-- SÛR : écrit une carte SEULEMENT si son .rbxm a réellement changé (pas de churn, pas de repush Rojo
-- inutile). Ne SUPPRIME jamais un fichier (une carte retirée de la place laisse son .rbxm en place).
-- Round-trip prouvé fidèle (serializeModel binaire = format .rbxm attendu). Les pivots (WorldPivot) sont
-- préservés tels qu'édités dans Studio.
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local task = require("@lune/task")
local process = require("@lune/process")
local stdio = require("@lune/stdio")

local MAPS_DIR = "assets/maps"

-- Analyse des arguments : [placePath] [--watch] [--interval N].
local placePath = "map.rbxl"
local watch = false
local dryRun = false
local interval = 1
do
	local args = process.args
	local i = 1
	while i <= #args do
		local a = args[i]
		if a == "--watch" then
			watch = true
		elseif a == "--dry-run" then
			dryRun = true
		elseif a == "--interval" then
			i += 1
			interval = tonumber(args[i]) or 1
		elseif string.sub(a, 1, 2) ~= "--" then
			placePath = a
		end
		i += 1
	end
end

local function log(msg: string)
	stdio.write(msg .. "\n")
end

-- Extrait toutes les cartes de la place vers MAPS_DIR. Écrit une carte uniquement si son .rbxm a changé.
-- Renvoie le nombre de cartes réécrites.
local function extractOnce(): number
	local place = roblox.deserializePlace(fs.readFile(placePath))
	local maps = place:GetService("Workspace"):FindFirstChild("Maps")
	if not maps then
		log("⚠ Workspace.Maps introuvable dans " .. placePath .. " — rien à faire.")
		return 0
	end

	local written = 0
	for _, child in maps:GetChildren() do
		local bytes = roblox.serializeModel({ child }, false) -- false = binaire (.rbxm)
		local dest = MAPS_DIR .. "/" .. child.Name .. ".rbxm"
		local prev: string? = if fs.isFile(dest) then fs.readFile(dest) else nil
		if prev ~= bytes then
			if not dryRun then
				fs.writeFile(dest, bytes)
			end
			written += 1
			local tag = if dryRun then "  ~ (dry-run) " else "  ✎ "
			local kind = if prev == nil then " [nouvelle]" else ""
			log(tag .. child.Name .. ".rbxm (" .. tostring(#bytes) .. " o)" .. kind)
		end
	end
	if written == 0 then
		log("  = aucune carte modifiée (déjà à jour)")
	end
	return written
end

if not fs.isFile(placePath) then
	log(
		"✗ Place introuvable : "
			.. placePath
			.. " (fais Ctrl+S dans Studio pour la créer/mettre à jour)"
	)
	process.exit(1)
end

if not watch then
	log("▶ save-maps (passe unique) depuis " .. placePath)
	local n = extractOnce()
	log("✓ " .. tostring(n) .. " carte(s) écrite(s).")
	return
end

-- Mode watch : ré-extrait à chaque modification de la place. On mémorise le mtime pour ne réagir qu'aux
-- vrais changements (le poll ne lit que les métadonnées — bon marché). On n'extrait PAS au démarrage :
-- seuls tes Ctrl+S suivants déclenchent une sauvegarde (on ne touche pas aux fichiers sans raison).
log(
	"▶ save-maps EN WATCH sur "
		.. placePath
		.. " — Ctrl+S dans Studio = toutes les cartes sauvegardées. Ctrl-C pour arrêter."
)
local last = -1
while true do
	local ok, meta = pcall(fs.metadata, placePath)
	if ok and meta.modifiedAt then
		local ts = meta.modifiedAt.unixTimestampMillis
		if ts ~= last then
			if last >= 0 then
				log("● changement détecté → extraction…")
				local okE, err = pcall(extractOnce)
				if not okE then
					log("  ✗ erreur d'extraction : " .. tostring(err))
				end
			end
			last = ts
		end
	end
	task.wait(interval)
end
