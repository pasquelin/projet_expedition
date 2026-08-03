# Sas de préparation — map intermédiaire Hub → Prép → Map (design)

> **Date :** 2026-08-03 · **Statut :** design validé (brainstorming propriétaire). Source de vérité de
> design = `docs/EXPEDITION_CORE.md` **v2.4**. Ce document introduit une **map de préparation physique**
> entre le Hub et les maps de jeu. Il **re-cadre** `2026-08-03-mode-jouer-boucle-hub-design.md` : la phase
> PREPARATION (`§3.1`) n'est plus un *camp dans la map de jeu* mais un **sas physique traversé** ; la boucle
> EXPEDITION→COLLAPSE→SCORING de ce plan reste valable et se branchera **à l'arrivée sur la map de jeu**
> (tranche suivante).

## 0. Contexte & problème

Aujourd'hui (état 2026-08-03) : spawn au `Hub` ; 9 Model `Portal` (attribut `Destination`) câblés par
`HubPortals` — marcher sur le `Ground` → effet → `PortalService.teleport(player, Destination)` **directement**
vers `Workspace.Maps.<MapXX>`. Les maps de jeu sont du décor (aucun contenu, aucune boucle). La machine de
phases (`MatchController`) est dormante.

Le propriétaire veut une **étape de préparation** entre le Hub et la map de jeu : passer un portail du Hub
n'emmène plus *directement* sur la map, mais sur une **map de préparation intermédiaire** (style Hub, plus
petite). Là, le joueur sait vers quelle map il va, et **part après un compte à rebours OU une action GO**,
pour arriver enfin sur la map choisie où « la partie peut commencer ».

## 1. Décisions de brainstorming (arbitrées par le propriétaire)

| # | Décision | Implication |
|---|---|---|
| P-01 | **Une seule map de prép partagée ; destination choisie au Hub.** Le portail du Hub porte déjà la destination (attribut `Destination`, ex. `Map08`) ; il emmène à L'UNIQUE map de prép, qui « sait » la destination via un état runtime par joueur. | Un seul asset `Preparation.rbxm` à créer, réutilisé par les 9 portails. Colle à « on sait vers quelle map on veut jouer ». |
| P-02 | **Groupes / party (« aller avec ses potes ») → différé** (« on verra après »). | Le flux est conçu **par joueur**, mais **forward-compatible** : la destination et le timer sont posés par joueur ; un futur coordinateur de session (`PlaySession`, plan `boucle-hub`) pourra regrouper sans réécrire le sas. |
| P-03 | **Départ = timer 60s OU pad GO.** Compte à rebours (60 s `[À CALIBRER]`) démarré à l'entrée, affiché au HUD ; maintenir le pad GO lance immédiatement. | Réutilise la **couture `StartPad`→`StartPrompt`** existante (`MapProps.applyStartPad`) — zéro nouveau nom de couture pour le pad. |
| P-04 | **Je bootstrap l'asset de prép via Lune, le propriétaire retouche.** L'asset doit être **correct** (petit sol style Hub + arche de sortie + pads + panneau), amélioré plus tard à la souris. | Tension assumée avec `R-RBX-15` (bootstrap ponctuel) : après génération, le **visuel vit dans l'asset**, éditable ; le code ne (re)construit plus la géométrie. |
| P-05 | **Périmètre = Approche A : le sas seul.** Arriver sur la map de jeu = y être (comme les zones aujourd'hui). La vraie boucle (Danger, budget de vies `R-GD-86`, score, retour Hub) reste le plan `boucle-hub`, branché **à l'arrivée** en tranche suivante. | Livrable petit, testable, incrémental ; ne bloque pas la coop future. |

## 2. Le flux (Approche A)

```
Hub  ──[Portal Ground, Destination="Map08"]──►  PrepFlow.enter(player, "Map08")
     · pending[player] = "Map08"                       (état runtime serveur, rien de baké)
     · téléporte vers Workspace.Maps.Preparation        (PortalService.teleport, RÉUTILISÉ)
     · (re)démarre le timer 60 s DU JOUEUR + diffuse au HUD "Destination : Samurai Land — 60 s"

Preparation  ── timer atteint 0  OU  StartPad (GoPad) maintenu ──►  PrepFlow.launch(player)
     · téléporte vers pending[player] ("Map08")  →  « la partie peut commencer »
     · pending[player] = nil
```

**Nature du sas = la phase PREPARATION rendue physique** (`§3.1`, `R-GD-03` esprit : brève, < 30 s de
latence utile avant de partir — ici bornée par le timer). Aucune règle de score/butin/Danger ne tourne dans
le sas ; c'est un lieu d'attente et de départ.

## 3. Comment la prép « sait » la destination

- **Serveur, autorité (`R-GD-19`)** : `PrepFlow` détient `pending: { [Player]: string }` (nom de map).
  Posé à l'entrée (`enter`), lu au départ (`launch`), nettoyé au départ et au `PlayerRemoving`.
- **Le client ne transmet aucune destination** : elle vient du portail Hub (couture `Destination`) via le
  serveur. Le client ne fait que *recevoir* l'affichage (HUD) et *demander* un départ anticipé (pad GO).
- **Affichage au HUD, pas sur un panneau physique partagé** : deux joueurs peuvent viser deux maps
  différentes dans le même sas physique. La destination réelle + le décompte sont donc **par joueur, au
  HUD** (privé). Le panneau physique `DestSign` reste **décoratif générique** (« PRÉPARATION »).

## 4. L'asset `Preparation.rbxm` — contrat de couture

Bootstrappé via Lune (`roblox.serializeModel`), **pivot centré sur la bounding-box** (règle CLAUDE.md :
jamais `(0,0,0)`), puis retouché à la souris par le propriétaire. Le code lit **par nom** (jamais figé) :

| Nom dans l'asset | Type | Rôle | Couture code |
|---|---|---|---|
| `SpawnPoint` | Part (ou SpawnLocation) | point d'arrivée depuis le Hub | lu par `PortalService.arrivalCFrame` (existant : `Arrivee`/`SpawnPoint`) |
| `StartPad` | Part | **le pad GO** — marcher/maintenir = partir tôt | couture existante `MapProps.applyStartPad` → prompt `StartPrompt` |
| `ExitArch` | Model | arche « portail de sortie » (visuel style Hub) | décoratif (aucune logique) |
| `DestSign` | Part | panneau générique « PRÉPARATION » | décoratif (la destination réelle est au HUD) |

Bootstrap « correct » attendu : sol ~60×60 `Anchored` (`R-RBX-09`), `SpawnPoint` au centre, `StartPad`
jaune visible, `ExitArch` (2 piliers + linteau) évoquant un portail, `DestSign` lisible, le tout dans un
`Model Preparation` avec `WorldPivotData` centré. Style à améliorer plus tard par le propriétaire.

> **`Preparation` est une carte comme les autres** : montée automatiquement (dossier
> `"Maps": {"$path": "assets/maps"}`), coutu­rée par la boucle d'activation de `Main.server`
> (`MapLoader.activate`), son `SpawnLocation` désactivé au runtime (spawn toujours au Hub).

## 5. Régime de code — réutilisé vs nouveau/modifié

**Réutilisé tel quel** : `PortalService.teleport` (déplacement + point d'arrivée), `MapProps.applyStartPad`
+ `MapLoader` (couture `StartPad`→`StartPrompt`), `MatchController` (inchangé, dormant), tout le gameplay
v2.1 (inchangé). **Aucune duplication de la logique de téléport ni de la couture du pad.**

**Nouveau / modifié :**

| Élément | Changement |
|---|---|
| `Declarations/PrepConfig` (pur) | **Nouveau.** Source unique : `MAP = "Preparation"`, `COUNTDOWN = 60` `[À CALIBRER]`. Zone pure (données seules, pas d'API Roblox). |
| `server/PrepFlow` | **Nouveau.** Coordinateur du sas : `pending` par joueur, timer par joueur (jeton anti-course), pad GO → départ, téléport (via `PortalService`). Autorité serveur. Runtime : require instance. |
| `server/HubPortals` | **1 point de changement** : `wireTouch` appelle `PrepFlow.enter(player, dest)` au lieu de `PortalService.teleport(player, dest)`. Le placement, l'effet, les cooldowns, l'attribut `Destination` : inchangés. `Galaxy`/`SpacePortal`/`EpicPortal` : toujours non câblés (pas d'attribut `Destination`), donc intouchés. |
| `shared/Net` | + event `PrepCountdown` (`{ dest: string, seconds: number }`) — déjà prévu par `boucle-hub`. `seconds = 0` ferme la fenêtre. |
| `client/Hud` | + `Hud.setCountdown(dest, seconds)` : affiche « Destination : <thème> — <n> s » dans le label de phase (piloté par nom, `R-RBX-15`) ; `seconds = 0` efface. Traduction `internal → theme` via `MapCatalog` (source unique). |
| `server/Main.server` | `PrepFlow.start()` dans la section navigation (après `HubPortals.setup()`). |
| `assets/maps/Preparation.rbxm` | **Nouveau** (bootstrap Lune). |
| `README.md` | Catalogue de couture : carte `Preparation` + `DestSign`/`ExitArch` (le `StartPad` y est déjà). |

## 6. Détail `PrepFlow` (comportement)

- `PrepFlow.enter(player, dest)` : `pending[player] = dest` ; `PortalService.teleport(player, PrepConfig.MAP)` ;
  `startCountdown(player, dest)`. Si le joueur ré-entre par un autre portail Hub avant de partir → écrase
  `pending` + réarme le timer (le jeton invalide l'ancien).
- `startCountdown(player, dest)` : jeton par joueur (`token[player] += 1`) ; boucle `task.spawn` qui diffuse
  `PrepCountdown {dest, seconds}` chaque seconde et, à 0 (si jeton toujours valide), appelle `launch(player)`.
  Un départ anticipé (GO) ou une nouvelle entrée invalide le jeton → l'ancien timer s'arrête.
- **Pad GO** : `ProximityPromptService.PromptTriggered` — si `prompt.Name == "StartPrompt"` et le joueur a un
  `pending`, `launch(player)`. (Réutilise la couture ; le prompt est posé par `MapProps.applyStartPad`.)
- `PrepFlow.launch(player)` : garde `pending[player]` non nil ; invalide le jeton ; `PrepCountdown {dest, 0}` ;
  `PortalService.teleport(player, pending[player])` ; `pending[player] = nil`. Idempotent (double-clic sûr).
- `PlayerRemoving` : nettoie `pending`/`token`.

> **Forward-compat (P-02)** : le sas ne connaît que des joueurs individuels ; un futur `PlaySession`
> (plan `boucle-hub`) pourra encapsuler `enter/launch` pour regrouper des participants **sans** modifier ce
> module. Le timer par joueur devient alors un timer par groupe — même API.

## 7. Autorité & anti-triche

Destination, timer, départ : **strictement serveur** (`R-GD-19`, `R-RBX-11`). Le pad GO est une **demande**
(prompt) ; le serveur décide et téléporte. Aucune destination n'est acceptée du client.

## 8. Hors périmètre (explicite → tranche suivante)

Danger/EXPEDITION/COLLAPSE/SCORING, **budget de vies** (`R-GD-86/87`), score serveur, **retour Hub** & reset,
**groupes / party** (« on verra après »), panneau destination **physique** par joueur, portail retour prép→Hub,
soin/amélioration du visuel de la prép (le bootstrap est « correct », le propriétaire polit après). Tout cela
est couvert par `2026-08-03-mode-jouer-boucle-hub-design.md` (loop) et se branche **à l'arrivée** sur la map.

## 9. Tests & qualité

- **Cœur pur** : `PrepConfig` est une simple table de données (pas de logique décisionnelle → pas de test
  unitaire dédié ; il n'y a pas de branche à couvrir). Aucune régression des 103/106 tests existants.
- **Orchestration runtime** (`PrepFlow`, timer, HUD, téléport) : **jugée humaine en Studio** (`./tools/dev`
  + Rojo Connect + Play) — pas de test unitaire (API Roblox), mais un critère de vérification explicite.
- `lune run tools/ci` **vert** (selene par zone pure `deny` + stylua --check + tests + build darklua) avant
  chaque commit ; **un commit par tâche** ; citer les identifiants CORE dans le code.
- Pièges : rebuild après ajout d'asset (`darklua` n'efface pas sa sortie) ; live-sync = Rojo Disconnect/
  Connect si Studio garde l'ancien code ; **pivot centré** sur le nouvel asset (sinon gizmo décalé en
  édition) ; ne pas reconstruire de visuel éditable en code après le bootstrap (`R-RBX-15`).

## 10. Critère de sortie

Depuis le Hub, marcher sur un portail (ex. Samurai Land / `Map08`) **n'emmène plus directement sur la map**
mais sur la **map de préparation** ; le HUD affiche « Destination : Samurai Land » + un compte à rebours de
60 s ; à 0 **ou** en maintenant le pad GO, le joueur est téléporté sur `Map08` où il peut se déplacer. Les 9
portails du Hub passent tous par le sas ; `Galaxy`/`SpacePortal`/`EpicPortal` restent intouchés ; le reste
du hub fonctionne.
