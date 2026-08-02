--!strict
-- PROJET EXPEDITION — CI unique (Spec 0 §10). Enchaîne : selene (par zone) -> stylua --check -> tests.
-- Sort en code != 0 au premier échec. Lancer : lune run tools/ci
local process = require("@lune/process")
local stdio = require("@lune/stdio")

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

-- 1. Lint. Zones pures lintées séparément avec leur std expedition-pure (selene n'auto-découvre
--    pas les configs imbriqués).
run("selene — runtime (std roblox)", "selene", { "src/" })
run(
	"selene — Validator (expedition-pure, deny)",
	"selene",
	{ "--config", "src/shared/Validator/selene.toml", "src/shared/Validator" }
)
run(
	"selene — atelier (expedition-pure, deny)",
	"selene",
	{ "--config", "src/atelier/selene.toml", "src/atelier" }
)

-- 2. Format.
run("stylua --check", "stylua", { "--check", "src/", "tests/", "tools/" })

-- 3. Tests hors ligne (frktest sous Lune).
run("tests (frktest)", "lune", { "run", "tools/run-tests" })

stdio.write("\n✓ CI verte\n")
