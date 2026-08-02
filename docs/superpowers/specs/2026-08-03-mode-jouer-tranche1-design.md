# Mode « Jouer » — Design & découpe (tranche 1 : squelette de boucle)

> **Date :** 2026-08-03 · **Statut :** design validé (brainstorming propriétaire). Source de vérité de
> design = `docs/EXPEDITION_CORE.md` (v2.2). Ce document découpe le mode « Jouer » en tranches livrables
> et **spécifie en détail la tranche 1**. Les tranches 2-5 sont esquissées (chacune aura son propre
> spec → plan quand on l'attaquera).

## 0. Contexte

Le bouton « Jouer » est aujourd'hui **désactivé** (`StartMenu.luau:38`). Tout le gameplay v2.1 tourne
dans le **bac à sable ENTRAÎNEMENT** (`Main.server` charge la carte au boot, respawn actif, banc de
test). Le squelette de phases existe (`MatchController` : `PREPARATION → EXPEDITION → COLLAPSE → SCORING`,
unidirectionnel, `R-GD-19`) mais rien ne l'anime au-delà de `PREPARATION`.

Le **mode « Jouer » = le vrai jeu** (`§3.1/3.2`) : boucle réelle sur une **carte distincte**,
**no-respawn** (`R-GD-16`), **extraction volontaire irréversible** (`R-GD-45`), **spectateur**
(`R-GD-58`), **mécanismes à géométrie**, **tableaux de score physiques** (`R-GD-60`), et à terme
**MVP-1** (brancher le validateur, `§22`, `§55`).

## 1. Décisions de brainstorming (arbitrées par le propriétaire)

| # | Décision | Implication |
|---|---|---|
| B-01 | **Un mode par session, choix au menu.** Respawn ON pour Entraînement, no-respawn pour Jouer. Changer de mode = rejoindre. | Pas de Teleport/serveurs réservés en tranche 1 ; le multi-mode simultané est différé. |
| B-02 | **Carte Jouer amorcée en `.rbxmx` écrit à la main** (greybox minimal), éditable ensuite à la souris (`R-RBX-15`, `R-AT-03`). | Pas de builder de carte en code (le visuel vit en asset). |
| B-03 | **`PREPARATION → EXPEDITION` = pad d'action maintenue OU timer de secours** (30 s). | Cohérent avec l'extraction maintenue (`R-GD-45`) et le point de consommation de tentative (`R-CO-60`). |
| B-04 | **Tranche 1 = bout-en-bout jouable**, spectateur **minimal** inclus. | Un livrable cohérent (vraie partie maigre) plutôt que des demi-tranches. |

## 2. Découpe en tranches (le mode « Jouer » complet)

1. **Squelette de boucle (CE SPEC)** — sélection de mode, carte Jouer minimale à la main, boucle de
   phases pilotée, no-respawn, extraction vraie, spectateur minimal.
2. **Vraie carte & topologie** — hub + 3-4 branches (`R-GD-26`), profondeur, **raccourci 1-sens**
   (`R-GD-28`), **puits DROP_ONLY** géométrique (`R-GD-29/30`), salle signature (`R-GD-67`).
3. **Mécanismes à géométrie + MVP-1** — `MonumentState` reflétant la carte, **vanne d'eau**
   (`WATER_LOW/HIGH`), **événements transactionnels validés** (`§22`), fermeture COLLAPSE « en arrière »
   (`R-GD-23`, `R-EN-23`).
4. **Spectateur confortable + boussole** (`R-GD-58`) — caméra libre sur coéquipiers, direction
   camp/blessé, quitter-et-relancer sans pénalité (`R-GD-59`).
5. **Tableaux de score physiques** (`R-GD-60`, SurfaceGui dans le camp).

> Ordre indicatif ; le propriétaire tranche la priorité entre deux tranches.

## 3. Tranche 1 — spécification

### 3.1 Architecture de sélection de mode

Le serveur **diffère le chargement** de la carte jusqu'au choix du mode :

```
Boot serveur → LOBBY (aucune carte de gameplay chargée)
     │
     │  client : menu (Entraînement | Jouer) → remote SelectMode(mode)
     ▼
Première sélection VALIDE → verrouille le mode du serveur (autorité serveur, R-GD-19)
     │
     ▼
LOADING → charge Entrainement.rbxmx OU Jouer.rbxmx + démarre le régime du mode
     │
     ▼
PREPARATION (camp) → …
```

- **Verrouillage** : la première sélection fixe le mode ; les joueurs suivants héritent du mode
  verrouillé (une session = un mode, B-01).
- **TRAINING** = comportement **actuel exact** (respawn actif, `DangerButtonPrompt`, banc de test) —
  déplacé derrière le bouton, **rien n'est cassé**.
- **PLAY** = régime no-respawn + boucle de phases + extraction→spectateur.
- **No-respawn propre** (`R-GD-16`) : `Players.CharacterAutoLoads = false`. Le personnage est chargé
  (`player:LoadCharacter()`) **après** que la carte est prête, au `SpawnLocation` du camp (sinon chute
  dans le vide). En PLAY, aucune recharge après mort/extraction ; en TRAINING, on recharge (banc de test).

> Cela pose proprement la base `LOBBY → LOADING → PREPARATION` du CORE (`§3.1`) sans introduire
> TeleportService (hors périmètre tranche 1).

### 3.2 Régime de code — réutilisé vs nouveau/modifié

**Réutilisé tel quel** (aucune duplication, `⛔ ZÉRO DUPLICATION`) : `CarryService` (`R-GD-82`),
`DepositService` (dépôt par zone `R-GD-85`), `StatsService`/`StatsCore` (`R-GD-83`), `SprintService`,
`ScoreService`/`ScoreCore` (`R-GD-07/08`), `MovementAuthority`, `DamageService` (chute → `R-GD-16/57`),
`PlayerStateService`/`PlayerStateCore` (états `§4.4`), `ReviveService` (`R-GD-17/48/74`),
`DangerDirector`/`DangerCore` (`R-GD-22/24`), `CollapseSequencer`, `ElevatorController`.

**Nouveau / modifié :**

| Élément | Changement |
|---|---|
| `Declarations/GameMode.luau` | **Nouveau.** Enum fermé `TRAINING` / `PLAY` (source unique des valeurs). |
| `Net` | **Nouveau remote** `SelectMode` (client→serveur), diffusion de mode si nécessaire. |
| `Main.server` | Boote en `LOBBY` ; sur `SelectMode`, charge la carte + démarre les services via **une seule liste** paramétrée par un flag `respawn` (pas deux séquences dupliquées). |
| `Models/MapLoader` | `load(parent, mapName)` **paramétré** (aujourd'hui codé en dur sur `Entrainement`, ligne 38). Nouveau cas de couture `StartPad` + `SpawnCamp`. |
| `Models/MapProps` | **Nouveau** `applyStartPad` (pose le `StartPrompt` maintenu). |
| `MatchController` | Déclencheur `PREPARATION→EXPEDITION` (pad `StartPrompt` maintenu **+** timer 30 s, B-03) ; **condition de fin anticipée** (tous `EXTRACTED`/`DEAD` → `SCORING`). NB : `COLLAPSE→SCORING` (timer) et `EXPEDITION→COLLAPSE` (Danger 5) existent déjà (`CollapseSequencer`, `DangerDirector`). |
| `ExtractionService` | En **PLAY** : appelle `PlayerStateService.extract()` + fige + bascule spectateur (aujourd'hui il ne fige pas, cf. commentaire l.3-5). En TRAINING : comportement actuel. |
| `SpectatorController` (client) | **Nouveau, minimal** : à `EXTRACTED`/`SPECTATING`, caméra libre + HUD `sécurisé`/`Danger` conservé. Enrichissement → tranche 4. |
| `assets/maps/Jouer.rbxmx` | **Nouveau**, écrit à la main, `Anchored` (`R-RBX-09`), éditable à la souris. |
| `README.md` | Catalogue de couture étendu (`StartPad`, `SpawnCamp`) — **contrat de noms obligatoire** (CLAUDE.md). |
| `atelier.project.json` | Monte aussi `Jouer.rbxmx` pour l'édition à la souris. |

### 3.3 Carte `Jouer.rbxmx` minimale (greybox)

Contenu minimal, tout `Anchored`, noms = contrat de couture :

| Instance | Nom | Rôle |
|---|---|---|
| `SpawnLocation` | `SpawnCamp` | Spawn au camp (zone sûre `R-GD-20`). |
| `Part` + `ProximityPrompt` | `StartPad` / `StartPrompt` | Lancer l'expédition (maintenu, B-03). |
| `Part` (zone) | `DepositPad` | Dépôt par zone (`R-GD-85`, couture existante → tag `DepositVolume`). |
| `Part` + prompt | `ExtractPad` / `ExtractPrompt` | Extraction volontaire (`R-GD-45`, couture existante). |
| Sol + murs greybox | libre | Camp + 2-3 salles avec une profondeur réelle (branche courte). |
| `Part` | `Loot_coin`, `Loot_gem` | Butin `LIGHT` (couture existante ; ids **valides de `LootTable`**). |
| `Part` | `Loot_statue` | Butin **`HEAVY`** (id `statue` de `LootTable`) — vérifie le portage + la décision « déposer ou repartir » (`R-GD-01`). |

> Pas de mécanisme à géométrie (vanne, puits, porte 1-sens) en tranche 1 : ils arrivent en T2/T3 avec le
> `MonumentState` et le validateur. La carte reste volontairement laide et courte (`R-GD-79` esprit P0).

### 3.4 Boucle de phases (PLAY)

```
PREPARATION (camp, spawn, briefing implicite)
   │  StartPrompt maintenu (n'importe quel joueur)  OU  timer 30 s écoulé   (B-03, R-GD-03)
   ▼
EXPEDITION (Danger 0→4 auto via DangerDirector, déjà câblé ; relique = impulsion R-GD-22)
   │  Danger atteint 5  (DangerDirector → MatchController.setPhase COLLAPSE, déjà câblé)
   ▼
COLLAPSE (timer 60-90 s [À CALIBRER], R-GD-23 esprit ; fermetures géométriques → T3)
   │  timer écoulé  →  tout joueur non EXTRACTED est perdu (DEAD)  (§3.2)
   ▼
SCORING (score serveur R-GD-07/08 ; PlayerStateService fige les ALIVE en DEAD avant ScoreService)
```

**Condition de fin anticipée** (`§3.2`) : dès que **tous** les joueurs sont `EXTRACTED` ou `DEAD`, on
passe directement à `SCORING` (ne pas attendre le timer). `MatchController` observe les changements
d'état joueur pour l'évaluer.

**Extraction** (`R-GD-45`, `R-GD-06`) : `ExtractPrompt` maintenu au camp → le butin porté est versé au
sécurisé (`DepositService.secure`) → `PlayerStateService.extract()` (`ALIVE → EXTRACTED`) → figé +
spectateur. Irréversible.

### 3.5 Spectateur minimal (`R-GD-58`, version pauvre)

À `EXTRACTED` ou `SPECTATING` (mort), côté client : caméra libre (ou fixe sur le camp), HUD conservant
**butin sécurisé** et **Danger** en temps réel. **Pas** de suivi confortable des coéquipiers, pas de
boussole, pas de « quitter et relancer » — c'est la **tranche 4**. But de la tranche 1 : que la mort et
l'extraction ne bloquent pas l'écran et que la partie puisse se terminer proprement.

### 3.6 Autorité & anti-triche

Tout ce qui touche score / butin / Danger / états reste **strictement serveur** (`R-GD-08`, `R-RBX-11`,
`R-GD-19`). `SelectMode` est une **demande** client ; le serveur valide et verrouille. Aucune valeur de
score/état n'est acceptée du client.

## 4. Ce que la tranche 1 ne fait PAS (explicite)

- Topologie hub+branches complète, salle signature, raccourci 1-sens, puits DROP_ONLY géométrique → T2.
- `MonumentState`, vanne d'eau, événements transactionnels **validés** (MVP-1), fermeture COLLAPSE
  « en arrière » réelle → T3.
- Spectateur confortable, boussole, quitter-et-relancer → T4.
- Tableaux de score physiques (SurfaceGui) → T5.
- Tentatives / `RANKED` / classements / persistance (Partie V) → hors mode « Jouer » de base.
- TeleportService / serveurs réservés / multi-mode simultané.

## 5. Tests & qualité

- **Cœurs purs inchangés** : aucune régression des 96 tests attendus ; la logique nouvelle (sélection de
  mode, transitions, fin de partie) est de l'orchestration runtime (jugée humaine en Studio).
- Si une règle décidable pure émerge (ex. évaluation « tous EXTRACTED/DEAD »), l'extraire en cœur pur
  testable plutôt que dans le service (`⛔ ZÉRO DUPLICATION`, cœur pur testé).
- `lune run tools/ci` **vert** (lint zones pures `deny` + stylua + tests + build darklua) avant chaque
  commit ; **un commit par tâche** ; citer les identifiants CORE dans le code.
- **Pièges** : rebuild après rename/delete (`darklua` n'efface pas sa sortie) ; fermer/rouvrir le `.rbxl`
  en Studio ; live-sync ne résout pas `@Shared` (passer par `lune run tools/build`) ; ne pas reconstruire
  le visuel en code (`R-RBX-15`).

## 6. Critère de sortie de la tranche 1

Depuis le menu, le bouton **« Jouer »** lance une **vraie partie** sur `Jouer.rbxmx` : spawn au camp →
lancement de l'expédition (pad ou timer) → portage/dépôt d'un butin (dont la statue `HEAVY`) → montée du
Danger → extraction volontaire **ou** effondrement → **écran de score serveur**, **sans respawn**, la
partie se terminant proprement quand tous les joueurs sont extraits ou perdus. Le mode **Entraînement**
reste inchangé derrière son bouton.
