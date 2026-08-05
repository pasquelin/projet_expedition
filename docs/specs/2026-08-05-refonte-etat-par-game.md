# Refonte — état de partie « par-game » (id unique) + panneau d'équipe

> ✅ IMPLÉMENTÉ (2026-08-05) — option A retenue. Phases 1 (état par-game), 2 (Danger visuel client-side) et 3
> (panneau d'équipe + chat texte) faites, CI verte. **À VÉRIFIER EN STUDIO** (2 joueurs). Différé : voice
> (Roblox VoiceChat natif proximité, opt-in — non implémenté), UI de chat 100 % custom (on utilise les onglets
> du chat natif), lieu d'un équipier sur un AUTRE serveur = « ? » (LIVE), games concurrentes sur la MÊME map
> partagent encore le monde physique (orbes/pads/ascenseur) — recommander des maps différentes en LOCAL.
>
> Modules ajoutés : `src/server/{Games,PartyChat}.luau`, `src/client/{Popup,DangerVisual}.luau`. Supprimés :
> `src/server/{MatchController,MatchSession}.luau` (absorbés par Games). ⚠️ Fichiers ajoutés/supprimés ->
> Rojo **Disconnect/Connect** (ou relancer `./tools/dev`) avant de tester.

> Handoff. Deux chantiers approuvés par le propriétaire (2026-08-05) :
> **(1)** passer l'état de partie de « global au serveur » à « par-game » (bug : le chrono d'un joueur se
> réinitialise quand un autre lance une game, car en LOCAL plusieurs games partagent UN serveur) ;
> **(2)** refondre le menu d'équipe en un **panneau de droite permanent** (kit).

## ⚠️ Contrainte structurante : le monde est PARTAGÉ (LOCAL)

`Workspace.Maps` = **une instance par carte** ; le **Lighting** (ambiance Danger) est un **service global**.
Donc :
- **État LOGIQUE** (phase, chrono, Danger level, roster, vies, score, rôles, kits, butin, morts) →
  scopable par-game + diffusions ciblables par-game. **Corrige le bug.** Deux games sur des maps
  DIFFÉRENTES tournent indépendamment.
- **État PHYSIQUE/VISUEL** (ambiance Danger/Lighting, orbes, pads de dépôt, ascenseurs) → **partagé**.
  Deux games sur la MÊME map collisionnent physiquement ; une seule ambiance Danger serveur.
- Isolation physique totale = **brique 3 LIVE** (serveurs réservés, `Config.Party.liveIsolation`).

**Décision de portée (à confirmer)** — option A recommandée :
- **A.** Logique par-game + **Danger visuel client-side par-game** (le client applique SON Lighting selon
  le palier de SA game). Games sur maps différentes = indépendantes. Même map = collision physique
  acceptée en LOCAL, résolue en LIVE.
- **B.** Logique par-game, Lighting Danger laissé global (plus simple, l'ambiance d'une game affecte l'autre).
- **C.** Garder LOCAL en 1-game, se reposer sur l'isolation LIVE (petit correctif, pas de test multi-game).

## Cartographie (Explore, 2026-08-05) — variables à scoper par-game

Tous les cœurs purs `src/shared/Core/` sont SANS état (OK). Tout l'état mutable vit dans `src/server/`.
Point d'entrée UNIQUE : `src/server/Main.server.luau` (pas de Bootstrap). Pas d'ExtractionService ni de
CollapseSequencer (supprimés). `Party.luau` est le seul module déjà « par-id ».

| Fichier:ligne | Variable | Rôle |
|---|---|---|
| MatchController:16-17 | `currentPhase`, `listeners` | phase + abonnés |
| MatchSession:13-20 | `active`, `campCFrame`, `exitPortal`, `participants`, `lives`, `chronoLeft`, `chronoToken`, `issue` | état de partie (chrono = symptôme) |
| MatchResolver:74 | `since` | accumulateur de tick |
| DangerDirector:21-23 | `state{level,elapsed}`, `lastBroadcast` | palier Danger |
| PrepFlow:29-32 | `present`, `ready`, `chronoRunning`, `secondsLeft` | salle de prépa |
| ScoreService:18 | `computed` | garde de calcul |
| RoleService:16 | `roleOf` | rôles /joueur |
| PlayerStateService:25-28 | `records`, `downedToken`, `deaths`, `changedListeners` | statut + morts agrégées |
| SecuredStore:13 | `secured.total` | butin d'équipe |
| ReviveService:25 | `kits` | kits d'équipe |
| StatsService:26-28 | `stats`, `lastSent`, `sinceBroadcast` | barres /joueur |
| DamageService:17-18 | `health`, `fallFromY` | vie /joueur |
| CarryService:26-27 | `carriesByPlayer`, `carrierByPart` | portage (aura à restreindre au roster) |

**Monde partagé** (par-game seulement si cartes dupliquées) : DangerDirector Lighting, ElevatorController
`state`, orbes (StatsService), volumes de dépôt (DepositService).

## Diffusions `FireAllClients` à cibler par-game

MatchController:43 `MatchPhase` · MatchSession:77 `Camp` · MatchSession:101 `Chrono` ·
DangerDirector:47 `Danger` · DangerDirector:77 `Notice` · ScoreService:32 `Score` ·
RoleService:19 `PlayerRole` · PlayerStateService:41 `PlayerState` · SecuredStore:21 `Secured` ·
ReviveService:28 `Kits` · DamageService:24 `Health`.

Déjà `FireClient` (à conserver, filtrer/router par game) : `PrepState`, `Carry`, `Stats`,
`ExpeditionIntro`, rattrapages join.

## Plan d'implémentation (par-game) — incrémental, CI verte à chaque étape

1. **Registre `Game`** (`src/server/Game.luau`) : objet-session par `gameId` (UUID via HttpService) portant
   tous les champs listés ; index `player -> gameId` ; helper `fireToGame(gameId, event, payload)` (boucle
   FireClient sur les membres). Création/destruction pilotées par Main/PrepFlow/HubGateway.
2. **PrepFlow par-game** : une salle de prépa par game (present/ready/chrono) ; `launch` crée la game.
3. **MatchController/MatchSession par-game** : phase + chrono + camp + vies + issue portés par la game ;
   diffusions ciblées. (Corrige le chrono.)
4. **Danger par-game** : palier dans la game ; diffusion ciblée ; visuel (option A) appliqué client-side.
5. **Score/Secured/Revive/RoleService/PlayerStateService/DamageService par-game** : scoping + diffusions.
6. **MatchResolver/MatchReturn par-game** : boucle sur les games ; fin d'UNE game ne touche pas les autres.
7. Nettoyage : suppression des singletons ; `Main.server` orchestre le registre.

## Panneau d'équipe (chantier 2, après la refonte)

Panneau de droite UNIQUE et permanent (kit `Theme`/`Popup`), contenu selon Hub/Prépa/Game :
- **Roster + lieu** de chaque équipier (Hub / Préparation / Game+map) via `PartyState` enrichi.
- **Inviter** visible si <4, caché à 4/4.
- **Exclure** (le créateur = chef ; bouton par ligne).
- **Réduire/agrandir** (bouton en haut du panneau).
- **Chat texte** équipe + 1v1 via `TextChatService` (canaux). Voice = étape séparée (natif proximité, limité).
- Accès **Triangle**, sortie **Rond**. Gros bouton « rôle » en prépa (déjà géré côté PrepHud/PartyHud).
