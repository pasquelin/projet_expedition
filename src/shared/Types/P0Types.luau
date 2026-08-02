--!strict
-- PROJET EXPEDITION — Types du prototype P0 (Spec 2). Consommés par les cœurs purs et le runtime.
export type LightClass = "LIGHT" | "MEDIUM" | "RELIC" -- HEAVY n'entre jamais dans le sac (R-GD-14)
export type Item = { id: string, class: LightClass, weight: number, value: number }
export type Bag = { items: { Item } }

export type ChargeInfo = {
	tier: number, -- 0..3
	ratio: number,
	walkMul: number,
	sprintAllowed: boolean,
	climbAllowed: boolean,
	pickupAllowed: boolean,
}

export type PlayerStatus = "ALIVE" | "DOWNED" | "DEAD" | "SPECTATING" | "EXTRACTED"
export type StateEvent = "HP_ZERO" | "DOWNED_TIMEOUT" | "REVIVED" | "DIED" | "EXTRACT" | "SPECTATE"
export type PlayerRecord = { status: PlayerStatus, downedUntil: number? }

export type DangerState = { level: number, elapsed: number }
export type DangerConfig = {
	timeToMax: number, -- secondes pour atteindre le Danger 5 par le temps seul
	relicImpulse: number, -- montée instantanée à la prise d'une relique
}

export type ScoreResult = "PERFECT" | "NORMAL" | "HEROIC" | "DEFEAT"
export type ScoreInputs = {
	securedValue: number, -- Σ valeur du butin SÉCURISÉ (R-GD-07)
	relicBonus: number,
	deaths: number,
	result: ScoreResult,
}
export type ScoreBreakdown = {
	securedValue: number,
	relicBonus: number,
	resultBonus: number,
	deathPenalty: number,
	total: number,
}

export type SecuredLoot = { total: number }

return {}
