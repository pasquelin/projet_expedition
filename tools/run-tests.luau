--!strict
-- PROJET EXPEDITION — runner de tests hors ligne (Lune + frktest).
-- Découvre tests/**/*.spec.luau, les charge, exécute frktest, sort en code != 0 si un test échoue.
-- Réf. Spec 0 §10 (S0-02 précisé : frktest remplace jest-lua, incompatible Lune).
local fs = require("@lune/fs")
local process = require("@lune/process")

local function collect(dir: string, acc: { string })
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			collect(path, acc)
		elseif string.match(entry, "%.spec%.luau$") then
			table.insert(acc, path)
		end
	end
	return acc
end

local specs = collect("tests", {})
table.sort(specs)

for _, path in specs do
	local moduleName = "../" .. string.gsub(path, "%.luau$", "")
	local suite = require(moduleName) :: () -> ()
	suite()
end

local reporter = require("@frktest/reporters/lune_console_reporter")
reporter.init()

local frktest = require("@frktest/frktest")
local ok = frktest.run()
if not ok then
	process.exit(1)
end
