--!strict
-- PROJET EXPEDITION — Harnais : valide N monuments synthétiques sous GENERATION (doc §33, VC-55).
-- Zéro Part instanciée (aucune API Roblox, garanti par selene expedition-pure). Zone PURE (atelier).
local Validator = require("@Shared/Validator")
local Policies = require("@Shared/Validator/Policies")
local SyntheticMonuments = require("@Atelier/Harness/SyntheticMonuments")

export type HarnessResult = {
	ok: boolean,
	seedsRun: number,
	violations: number,
	firstFailSeed: number?,
	firstFailReason: string?,
}

local Harness = {}

function Harness.run(count: number): HarnessResult
	local policy = Policies.forPhase("GENERATION")
	local context = { phase = "GENERATION" :: any }
	local violations = 0
	local firstFailSeed: number? = nil
	local firstFailReason: string? = nil

	for seed = 1, count do
		local monument = SyntheticMonuments.generate(seed)
		local report = Validator.validate(monument, monument.initialState, context, policy)
		if not report.ok then
			violations += 1
			if firstFailSeed == nil then
				firstFailSeed = seed
				local first = report.failures[1]
				firstFailReason = if first ~= nil then first.reasonCode else "?"
			end
		end
	end

	return {
		ok = violations == 0,
		seedsRun = count,
		violations = violations,
		firstFailSeed = firstFailSeed,
		firstFailReason = firstFailReason,
	}
end

return Harness
