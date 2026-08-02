--!strict
-- PROJET EXPEDITION — Payloads typés des remotes P0 (documentation des contrats Net, R-GD-19).
-- Les RemoteEvent Roblox ne portent pas de type ; ces types servent de contrat lisible/vérifié aux
-- deux bouts. Réf. plan P0 Task 10. Croît par tâche.
local Types = require(script.Parent.P0Types)

-- Serveur -> client (diffusions)
export type MatchPhasePayload = { phase: string }
export type PlayerStatePayload = { userId: number, status: Types.PlayerStatus }
export type ChargePayload = { tier: number, ratio: number, walkMul: number }
export type DangerPayload = { level: number }
export type SecuredPayload = { total: number }
export type CarryPayload = { carrying: boolean, kind: string?, twoHanded: boolean }
export type NoticePayload = { text: string }
export type ScorePayload = Types.ScoreBreakdown

-- Client -> serveur (requêtes ; l'autorité décide, jamais le client)
export type RevivePayload = { mode: "SELF" | "ALLY" }
export type DropPayload = { itemId: string }

return {}
