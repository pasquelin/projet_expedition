--!strict
-- PROJET EXPEDITION — Machine d'états du joueur (doc §4.4). AUCUN respawn (R-GD-16). Pur, zéro Roblox.
-- ALIVE -(HP=0)-> DOWNED -(timeout)-> DEAD -> SPECTATING ; DOWNED -(relève)-> ALIVE ;
-- ALIVE -(extraction)-> EXTRACTED. Transitions pures.
local Types = require("@Shared/Types/GameTypes")
local Config = require("@Shared/Declarations/Config")

type PlayerRecord = Types.PlayerRecord
type StateEvent = Types.StateEvent

local DOWNED_SECONDS = Config.Health.downedSeconds -- calibrable (source unique : Config.Health)

local PlayerStateCore = {}
PlayerStateCore.DOWNED_SECONDS = DOWNED_SECONDS

function PlayerStateCore.transition(rec: PlayerRecord, event: StateEvent, now: number): PlayerRecord
	local status = rec.status
	if status == "ALIVE" then
		if event == "HP_ZERO" then
			return { status = "DOWNED", downedUntil = now + DOWNED_SECONDS }
		elseif event == "EXTRACT" then
			return { status = "EXTRACTED" } -- volontaire, irréversible (R-GD-45)
		elseif event == "DIED" then
			return { status = "DEAD" }
		end
	elseif status == "DOWNED" then
		if event == "REVIVED" then
			return { status = "ALIVE" }
		elseif event == "DOWNED_TIMEOUT" or event == "DIED" then
			return { status = "DEAD" }
		end
	elseif status == "DEAD" then
		if event == "SPECTATE" then
			return { status = "SPECTATING" }
		end
	end
	-- Aucune transition applicable (dont : aucun chemin de respawn, R-GD-16) : état inchangé.
	return rec
end

return PlayerStateCore
