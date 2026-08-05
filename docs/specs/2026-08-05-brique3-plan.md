# Brique 3 — Plan d'implémentation

> Réf. design : `docs/specs/2026-08-05-brique3-equipes-isolation-design.md`. Construction **par phases** ;
> on bâtit et prouve **le cerveau pur (testable CI)** d'abord, puis les coquilles réseau (validées en jeu
> **publié** — non testable en Studio). Un commit par tâche ; `stylua` + `lune run tools/ci` verts.

## Ordre de build

**Cœurs purs (testables maintenant) :**
- **T1 — `PartyRouteCore`** : décision du flux portail (§6/§9 du design). Pur, tests exhaustifs.
- **T2 — `PartyCore`** : membership d'équipe (cap 4, invariants, add/remove/join). Pur, tests.

**Coquilles live (bâties dessus ; validées à la publication) :**
- **T3 — `Transport`** : réservation + téléports (regroupToHub capacity-safe, sendToMatch, tryJoinInstance, readArrivalData).
- **T4 — Boot Hub/Match** : `Main.server` branche selon `game.PrivateServerId` ; la boucle de match ne tourne que sur serveur réservé.
- **T5 — `Party`** : carnet cross-serveur (MemoryStore) au-dessus de `PartyCore` + `MessagingService`.
- **T6 — `HubGateway`** : portail → `PartyRouteCore` → réserve/join/popup ; invitations ; « Rejoindre mon équipe ».
- **T7 — `PartyHud`** : roster, Quitter, Rejoindre mon équipe, popups.

## Contrat des cœurs purs

### PartyRouteCore
```
type GameState = "NONE" | "PREPARATION" | "EXPEDITION"
type Action = "GO_SOLO" | "GO_REFERENT" | "JOIN_PREP" | "WAIT"
            | "POPUP_JOIN_OR_LEAVE" | "POPUP_LEAVE_OR_CANCEL"
PartyRouteCore.decide(inParty: boolean, gameState: GameState, sameMap: boolean): Action
```
Table (design §6) :
- `not inParty` → `GO_SOLO`
- inParty, `NONE` → `GO_REFERENT`
- inParty, `PREPARATION`, sameMap → `JOIN_PREP` ; autre map → `POPUP_JOIN_OR_LEAVE`
- inParty, `EXPEDITION`, sameMap → `WAIT` ; autre map → `POPUP_LEAVE_OR_CANCEL`

### PartyCore
```
PartyCore.MAX = 4
PartyCore.contains(members: {number}, userId: number): boolean
PartyCore.canJoin(members: {number}, userId: number): boolean   -- < MAX et pas déjà dedans
PartyCore.add(members: {number}, userId: number): {number}      -- copie + ajout (no-op si plein/déjà)
PartyCore.remove(members: {number}, userId: number): {number}   -- copie - userId
```

Note test : listes ordonnées (déterminisme zone pure) ; jamais `pairs`/`math.random`.
