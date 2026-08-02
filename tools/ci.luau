--!strict
-- PROJET EXPEDITION — CI unique (Spec 0 §10). Enchaîne : selene (par zone) -> stylua --check -> tests.
-- Sort en code != 0 au premier échec. Lancer : lune run tools/ci
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local fs = require("@lune/fs")

-- Zones PURES : source unique. Chacune est lintée avec selene.pure.toml (expedition-pure, deny) et
-- DOIT figurer dans l'exclude du selene.toml racine — sinon `selene src/` la linterait avec std
-- roblox (pairs/game/math.random réautorisés) et le garde-fou de pureté serait silencieusement perdu.
local PURE_ZONES = { "src/shared/Validator", "src/shared/Declarations", "src/atelier" }
local PURE_CONFIG = "selene.pure.toml"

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

-- Garde fail-closed : toute zone pure absente de l'exclude racine ferait échouer la pureté en
-- silence. On le rend visible : CI rouge avant même de linter.
local rootConfig = fs.readFile("selene.toml")
for _, zone in ipairs(PURE_ZONES) do
	if not string.find(rootConfig, zone, 1, true) then
		stdio.write(
			"\n✗ ÉCHEC : zone pure '" .. zone .. "' absente de l'exclude de selene.toml\n"
		)
		process.exit(1)
	end
end

-- 1. Lint. Runtime (std roblox), zones pures exclues du run racine puis lintées avec leur config.
run("selene — runtime (std roblox)", "selene", { "src/" })
for _, zone in ipairs(PURE_ZONES) do
	run(
		"selene — " .. zone .. " (expedition-pure, deny)",
		"selene",
		{ "--config", PURE_CONFIG, zone }
	)
end

-- 2. Format.
run("stylua --check", "stylua", { "--check", "src/", "tests/", "tools/" })

-- 3. Tests hors ligne (frktest sous Lune).
run("tests (frktest)", "lune", { "run", "tools/run-tests" })

-- 4. Build jouable (pipeline darklua) : garde-fou de résolution des requires @Shared -> instance.
-- Un require alias non résoluble fait échouer `darklua process` ; un arbre invalide, `rojo build`.
run("build jouable (darklua + rojo)", "lune", { "run", "tools/build" })

stdio.write("\n✓ CI verte\n")
