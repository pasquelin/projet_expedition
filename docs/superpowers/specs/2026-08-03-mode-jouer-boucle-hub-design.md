# Mode « Jouer » — Boucle branchée sur le hub + budget de vies (design)

> **Date :** 2026-08-03 · **Statut :** design validé (brainstorming propriétaire). Source de vérité de
> design = `docs/EXPEDITION_CORE.md` **v2.4**. Fait suite à `2026-08-03-mode-jouer-tranche1-design.md`
> (conçu pour l'ancien UX **menu**) : ce document **re-cadre** la boucle pour le **prototype hub + portails**
> (v2.3) et intègre le **budget de vies par map** (`R-GD-86/87`, amendement v2.4).

## 0. Contexte & problème

Le pivot v2.3 a remplacé le menu par un **hub physique** : spawn au hall `Launch`, portails `Portal_<Map>`
qui téléportent vers `Workspace.Maps.<Map>`, toutes les cartes coexistent, **respawn actif** (banc de test).
La machine de phases (`MatchController` : `LOBBY→PREPARATION→EXPEDITION→COLLAPSE→SCORING`) et les services
de la tranche 1 (`Session`, `PlayLoop`, `ExtractionService`, `SpectatorController`, `MatchEndCore`) existent
mais sont **dormants** : le serveur reste en `LOBBY`, et `Session` verrouillait **tout le serveur** en un mode
— logique inadaptée à un hub multi-zones.

Le joueur arrive au **camp de PREPARATION** du portail Jouer, mais **aucune phase ne tourne derrière**.
Objectif de cette tranche : **brancher la vraie boucle** sur le portail Jouer, jouable **bout-en-bout**.

## 1. Décisions de brainstorming (arbitrées par le propriétaire)

| # | Décision | Implication |
|---|---|---|
| C-01 | **Modèle A — session globale + retour hall.** Passer le portail Jouer lance UNE expédition serveur ; à `SCORING`, retour au hall + reset. | Un `MatchController` global suffit ; pas de multi-session simultanée (différée). |
| C-02 | **PREPARATION multijoueur dès maintenant.** Chrono d'attente visible + fenêtre de join ; `StartPad` maintenu = lancer plus tôt (`B-03`). | Set de **participants** posé dès cette tranche ; raffinement (invitations, salons) plus tard. |
| C-03 | **Budget de vies par map** (`R-GD-86`, amendement v2.4). Défaut **3**, attribut de la map. Mort réelle → respawn camp (−1 vie), 0 vie → spectateur. | Remplace le no-respawn strict (`D-51` supersede `D-02`). Solo/sans-soigneur jouable. |
| C-04 | **Relève BLESSÉ gratuite** (`R-GD-87`). Un allié/kit relève sans coûter de vie. | La coop (`R-GD-74`) prime ; seule une mort non évitée consomme une vie. |
| C-05 | **Retardataire renvoyé au hall** avec message si l'expédition est déjà en cours. | Join mid-run = hors périmètre ; on ne rejoint que pendant PREPARATION. |

## 2. Architecture — coordinateur `PlaySession`

**Nouveau service serveur `PlaySession`** : source unique du cycle de l'expédition Jouer. Il **réutilise**
tout l'existant (phases, Danger, score, états, gameplay v2.1) et **absorbe/remplace** `Session` (mode-lock
menu, obsolète) et `PlayLoop` (start + fin anticipée). Autorité serveur (`R-GD-19`).

Responsabilités : (a) état de session, (b) set de **participants**, (c) **chrono** de PREPARATION,
(d) **budget de vies** par joueur, (e) pilotage de `MatchController`, (f) retour au hall + reset.

```
IDLE ──(1er joueur entre par Portal_Jouer)──► PREPARATION
PREPARATION ──(chrono=0  OU  StartPad maintenu)──► EXPEDITION      [set participants VERROUILLÉ, R-CO-60]
EXPEDITION ──(Danger 5, déjà câblé)──► COLLAPSE ──(timer)──► SCORING
EXPEDITION/COLLAPSE ──(tous EXTRACTED/DEAD, MatchEndCore)──► SCORING
SCORING ──(délai/écran de fin)──► retour hall + reset ──► IDLE
```

- **`IDLE`** : hub normal, respawn au hall, portail Jouer ouvert.
- **Entrée Jouer** selon l'état : `IDLE`→démarre `PREPARATION` (participant #1) ; `PREPARATION`→rejoint
  (participant) ; sinon→**refusé**, renvoyé au hall + toast « Expédition en cours » (`C-05`).

## 3. PREPARATION multijoueur (`C-02`)

- 1er entrant → `PREPARATION`, **chrono** `PREP_COUNTDOWN` (défaut **30 s** `[À CALIBRER]`) diffusé au HUD.
- Chaque entrant pendant la fenêtre = **participant** (rejoint le camp `SpawnCamp`).
- **`StartPad` maintenu** (couture `StartPrompt`, tout participant) → **lancer plus tôt** (`B-03`).
- Passage `EXPEDITION` (chrono 0 **ou** pad) → **set de participants verrouillé**, tentative consommée
  au sens `R-CO-60` (même sans système de tentatives `RANKED` en tranche de base).

## 4. Vies, respawn, spectateur (`R-GD-86/87/16` amendés)

- **Budget** : lu au verrouillage EXPEDITION depuis l'**attribut `Lives`** de la map (défaut **3**). Par
  joueur, en course, non rechargeable.
- **Mort réelle** (BLESSÉ non relevé à la fin du timer, ou fatale) : le **butin porté tombe au sol**
  (`§12`, `DepositCore`/drop existant), puis :
  - **vies > 0** → **réapparition au camp** (`SpawnCamp`), `−1 vie`, retour `VIVANT` (barres réinitialisées).
  - **vies = 0** → **`SPECTATING`** définitif.
- **Relève BLESSÉ** (allié / kit `R-GD-48`) **avant** le timer → `VIVANT`, **aucune vie consommée** (`R-GD-87`).
- **No-respawn hors budget** : `CharacterAutoLoads = false` ; `LoadCharacter` **manuel** — spawn initial +
  respawn au **hall** pour les non-participants ; pour un **participant**, respawn **au camp** tant qu'il a
  des vies, **jamais** à 0 vie. La règle décidable « mort → respawn vs spectateur » est extraite en **cœur
  pur `LivesCore`** (testable : `LivesCore.onDeath(lives) -> ("RESPAWN"|"SPECTATE", livesRestant)`), la glue
  runtime restant mince (`⛔ ZÉRO DUPLICATION`).
- HUD : le compteur de **vies** rejoint les indicateurs (`R-GD-12` esprit — l'état est affiché en clair).

## 5. Extraction, score, retour hall

- **Extraction** (`R-GD-45/06`) : `ExtractPad` maintenu au camp → butin porté **versé au sécurisé**
  (`DepositService.secure`) → `PlayerStateService.extract()` (`EXTRACTED`) → figé + spectateur. Irréversible.
- **Fin anticipée** (`MatchEndCore`) : tous les participants `EXTRACTED`/`DEAD` → `SCORING` sans attendre.
- **SCORING** : `ScoreService` calcule **côté serveur** (`R-GD-07/08`), écran de fin (`Hud` existant, `§15`).
- **Retour hall** : après un délai (ou action « continuer »), `PlaySession` **téléporte les participants au
  hall** (réutilise la logique d'arrivée de `PortalService`, factorisée en helper partagé — `⛔ ZÉRO
  DUPLICATION`), **reset** vers `IDLE`, états/vies nettoyés, respawn hall rétabli.

## 6. Régime de code — réutilisé vs nouveau/modifié

**Réutilisé tel quel** : `MatchController`, `DangerDirector`, `CollapseSequencer`, `ScoreService`/`ScoreCore`,
`PlayerStateService`/`PlayerStateCore`, `ReviveService`, `Carry/Deposit/Stats/Sprint`,
`DamageService`/`DamageCore`, `MovementAuthority`, `ElevatorController`, `SpectatorController`,
`MatchEndCore`, `MapVisibility`, `MapProps`/`MapLoader` (couture `StartPad`/`SpawnCamp`/`ExtractPad`).

**Nouveau / modifié :**

| Élément | Changement |
|---|---|
| `Core/LivesCore` (pur) | **Nouveau.** Décision de mort (respawn vs spectateur) + décrément, testé. |
| `Declarations/LivesConfig` | **Nouveau.** Défaut de vies (3) + nom d'attribut de map `Lives` (source unique). |
| `server/PlaySession` | **Nouveau.** Coordinateur (état, participants, chrono, vies, retour hall). Absorbe `PlayLoop`. |
| `server/Session` | **Retiré/remplacé** par `PlaySession` (mode-lock menu obsolète). |
| `server/PortalService` | Demande à `PlaySession` l'**autorisation d'entrée** Jouer + notifie entrée/sortie ; helper d'arrivée partagé réutilisé pour le retour hall. |
| `server/PlayerStateService` | À la mort, délègue à `PlaySession`/`LivesCore` (respawn camp vs spectateur) au lieu d'un passage direct spectateur. |
| `server/ExtractionService` | En expédition : fige + spectateur (déjà prévu tranche 1). |
| `client/Hud` | Ajoute **chrono PREPARATION** + **compteur de vies**. |
| `Net` | Remotes : diffusion **chrono** PREPARATION et **vies** restantes. |
| `assets/maps/Jouer.rbxmx` | Attribut `Lives` (défaut 3) + couture `StartPad`/`ExtractPad` présente. |
| `README.md` | Catalogue de couture : attribut `Lives` documenté (contrat de noms). |
| `docs/EXPEDITION_CORE.md` | **Amendé v2.4** (fait) : `R-GD-16/86/87`, `D-51`, Annexe G. |

## 7. Hors périmètre (explicite)

Multi-session simultanée, matchmaking / `TeleportService` / serveurs réservés, join **mid-run**, tableaux
de score physiques (`R-GD-60`, SurfaceGui → T5), boussole & spectateur confortable (`R-GD-58` → T4),
`MonumentState` / vanne / événements transactionnels validés (MVP-1 → T3), tentatives / `RANKED` /
classements / persistance (Partie V), équilibrage fin du nombre de vies (« amélioré après selon les joueurs »).

## 8. Autorité & anti-triche

Score / butin / Danger / états / **vies** restent **strictement serveur** (`R-GD-08`, `R-RBX-11`, `R-GD-19`).
L'entrée Jouer et le `StartPad` sont des **demandes** client ; le serveur valide, verrouille, décide. Aucune
valeur d'état/score/vie n'est acceptée du client.

## 9. Tests & qualité

- **Cœur pur `LivesCore`** : tests +/− (respawn tant que vies>0, spectateur à 0, décrément, relève gratuite
  ne décrémente pas). Les 103 tests existants **inchangés** (aucune régression des cœurs purs).
- Orchestration runtime (`PlaySession`, chrono, retour hall) **jugée humaine en Studio**.
- `lune run tools/ci` **vert** (selene zones pures `deny` + stylua + tests + build darklua) avant chaque
  commit ; **un commit par tâche** ; citer les identifiants CORE dans le code.
- Pièges : rebuild après rename/delete (`darklua` n'efface pas sa sortie) ; live-sync = Rojo Disconnect/Connect
  si Studio garde l'ancien code ; ne pas reconstruire un visuel éditable en code (`R-RBX-15`).

## 10. Critère de sortie

Depuis le hall, passer le **portail Jouer** lance une **vraie partie** : PREPARATION (chrono + join) →
EXPEDITION (Danger 0→5, portage/dépôt, **budget de vies** avec respawn au camp puis spectateur à 0) →
extraction volontaire **ou** effondrement → **écran de score serveur** → **retour au hall** et reset, la
partie se terminant proprement quand tous les participants sont extraits ou perdus. Le hub et les autres
portails restent fonctionnels.
