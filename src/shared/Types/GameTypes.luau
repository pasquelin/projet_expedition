--!strict
-- PROJET EXPEDITION — Types de gameplay partagés. Consommés par les cœurs purs et le runtime.
export type CarryKind = "HEAVY" | "LIGHT" | "DOWNED" -- attribut de personnage (valeurs : Declarations/CarryKind)
export type ResourceKind = "SPEED" | "ENDURANCE" -- barres en course (R-GD-83 ; Declarations/ResourceKind)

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

-- Santé & dégâts (R-GD-16/57, §4.4). Cœur pur DamageCore ; source V1 = chute.
export type HealthConfig = {
	maxHealth: number,
	safeFallStuds: number, -- chute en dessous : aucun dégât (R-GD-56/57)
	damagePerStud: number, -- au-delà : dégâts par stud
	downedCrawlMul: number, -- vitesse en BLESSÉ (le joueur rampe, §4.4)
}

-- Barres de ressources en course (R-GD-83, v2.1) : cœur pur StatsCore.
export type Stats = { speed: number, endurance: number }
export type StatsConfig = {
	maxSpeed: number,
	maxEndurance: number,
	speedRegenPerSec: number,
	sprintDrainPerSec: number,
	enduranceRegenPerSec: number,
	carryDrainPerSec: number,
	carryRefWeight: number,
	speedItemAmount: number,
	enduranceItemAmount: number,
	orbRespawnSeconds: number,
}
export type StatsInput = {
	dt: number,
	sprinting: boolean,
	moving: boolean?, -- le joueur se déplace réellement (nil = supposé oui) : la Vitesse ne draine qu'en mouvement
	carryKind: CarryKind?, -- nil = mains libres ; HEAVY bloque le drain de sprint
	carryWeight: number, -- poids de l'objet porté (× facteur de drain d'Endurance)
}
export type StatsStep = {
	stats: Stats,
	canSprint: boolean, -- Vitesse > 0
	canCarry: boolean, -- Endurance > 0
	forceDrop: boolean, -- portait ET Endurance épuisée -> lâche forcé
}

return {}
