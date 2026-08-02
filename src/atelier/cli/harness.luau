--!strict
-- PROJET EXPEDITION — Entrée CLI du harnais. Lancer : lune run src/atelier/cli/harness -- 10000
-- (défaut 10000). Sort en code != 0 s'il existe la moindre violation (VC-55, R-OBS-06). Zone atelier.
local process = require("@lune/process")
local Harness = require("@Atelier/Harness/TenThousand")

local count = tonumber(process.args[1]) or 10000
local result = Harness.run(count)

print(`Harnais : {result.seedsRun} seeds, {result.violations} violation(s)`)
if not result.ok then
	print(`Première violation : seed {result.firstFailSeed} ({result.firstFailReason})`)
	process.exit(1)
end
print("OK — zéro violation, zéro Part instanciée (VC-55)")
