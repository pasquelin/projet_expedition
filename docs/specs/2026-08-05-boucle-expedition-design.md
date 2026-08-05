# Spec — Boucle d'expédition (le gros chantier) + dette

> **Statut** : design validé (brainstorming 2026-08-05). Source de vérité de design = `docs/EXPEDITION_CORE.md` ;
> ce spec en est une **déclinaison d'implémentation** et ne peut pas le contredire. Amendement CORE requis :
> voir §11 (validateur supprimé, pas archivé).
>
> **Specs jetables** (CORE §« Comment lire ») : une fois livré et coché dans la roadmap, ce fichier est
> historique — la vérité repasse dans le code + le CORE.

---

## 1. Objectif

Brancher la **vraie boucle de jeu** du CORE (§1.3) et **réaligner le code sur le CORE refondu** (retrait de
l'ancienne vision : COLLAPSE, effondrement, extraction individuelle, validateur). Après ce chantier, une partie
se joue **de bout en bout** et **testable au clavier dans Studio** :

```
HUB (social) → PRÉPARATION (équipe + rôles + GO) → EXPÉDITION (chrono · Danger · vies) → FIN (3 issues) → SCORING → HUB
```

Constat de départ (audit du 2026-08-05) : **la boucle n'est pas câblée**. `Main.server.luau` est un shell
bac-à-sable ; `PlayLoop`/`Session` sont orphelins ; `MatchController` reste en `LOBBY` ; `DangerDirector`
n'avance jamais (EXPEDITION jamais atteinte) ; `ExtractionService` fait de l'extraction **individuelle**
(supprimée par le CORE). Tout ce bloc a été bâti pour la vision d'origine.

---

## 2. Périmètre

**DANS** : dette/ménage · cycle de phases · Préparation + **choix de rôle** · chrono · Danger réaligné ·
**budget de vies** · portail de sortie · **fin 3 issues** + score · **config par map** · écran de fin ·
zone de score du Hub · **boussole** · **cross-platform (mobile/PC/console/TV)** transverse.

**HORS** (chantiers suivants, dépendances non prêtes) :
- **Effets profonds des rôles** liés à du contenu non construit (Scout ↔ pièges). *Le **choix** de rôle est
  dans le périmètre ; les effets sont câblés là où le système existe déjà (§6).*
- **Momentum (Élan)** — polish séparé.
- **Isolation par serveurs réservés** (Hub public ↔ serveur de match) — **brique 3**, après une boucle jouable.
- **Contenu** : pièges à agressivité croissante, mécanismes au-delà de l'ascenseur, reliques, peuplement
  des 12 mondes. (Le Danger tourne comme **ambiance/palier** ; les pièges eux-mêmes viendront après.)

---

## 3. Exigence transverse — Cross-platform (mobile · PC · console · TV)

**Le jeu doit être jouable et lisible sur tous les supports.** Cette exigence s'applique à **chaque** input et
**chaque** UI livrés ici. Non négociable, vérifié à chaque écran.

### 3.1 Inputs
- **Une seule couche d'action abstraite** (zéro duplication) : les actions de jeu (lâcher, sprint, valider,
  naviguer les menus) sont liées via `ContextActionService` / `UserInputService`, **jamais** en dur sur une
  seule touche. Chaque action DOIT avoir un binding **clavier + manette + tactile**.
- **Tactile (mobile)** : boutons à l'écran pour les actions sans équivalent physique (lâcher, sprint). Zones
  de tap **larges** ; respect des marges sûres.
- **Prises d'objets / mécanismes** : rester sur `ProximityPrompt` (déjà cross-platform clavier/manette/tactile).
- **Détection du support** : `UserInputService.TouchEnabled / GamepadEnabled / KeyboardEnabled` +
  `LastInputType` → **afficher le bon glyphe** d'invite (touche vs bouton manette vs tap). Pas de texte
  « appuie sur G » figé.

### 3.2 UI
- **Dimensionnement en `Scale`** (UDim2 Scale, jamais Offset seul) + `UIScale` / `UIAspectRatioConstraint` pour
  tenir de la montre au 4K TV. Texte : `TextScaled` borné par `UITextSizeConstraint`.
- **Zones sûres** : `GuiService:GetGuiInset()` + insets d'écran (encoches mobiles, overscan TV) — rien de vital
  dans les bords.
- **Navigation manette / TV (10-foot UI)** : tout élément interactif est `Selectable` ; un
  `GuiService.SelectedObject` par défaut et des `SelectionGroup` cohérents ; cibles **grandes**, focus visible.
  (Le menu actuel est déjà « validable clavier ET manette » — on **étend** ce standard à tout nouvel écran, on
  ne le réinvente pas.)
- **Un helper UI partagé** (source unique) porte ces règles (scale, safe-area, sélection manette) ; les écrans
  (Préparation, fin, boussole, HUD) le **réutilisent**. `UiTemplate.luau` existant = point de départ à étendre.

---

## 4. Dette / ménage (fondation — faite en premier)

| Action | Détail |
|---|---|
| **`GamePhase`** | réduit à **`PREPARATION \| EXPEDITION \| SCORING`** (Annexe A). Retire `LOBBY` (rôle rempli par Hub + Préparation), `LOADING` (→ écran client, pas une phase), `COLLAPSE` (effondrement supprimé). |
| **`PlayerStatus`** | retire `EXTRACTED` → `ALIVE \| DOWNED \| DEAD \| SPECTATING`. L'« arrivée au portail » = **set de match** (`atExit`), pas un état joueur. |
| **Supprimer (`git rm`)** | `CollapseSequencer.luau`, `PlayLoop.luau` (orphelin), `Session.luau` (mode-lock abandonné), `ExtractionService.luau` (extraction individuelle supprimée). Récupérables via git. |
| **Réaligner** | `MatchController` (retire `COLLAPSE`/`LOBBY`, démarre en `PREPARATION`) · `DangerDirector` (palier max = **reste au max**, ne passe plus en `COLLAPSE`) · `DangerConfig` / `MatchEndCore` / `PlayerStateCore` (retirent `COLLAPSE` / `EXTRACTED`). |
| **Supprimer le validateur** | `src/shared/Validator/`, `src/atelier/Harness/`, `tests/validator/`, `tests/support/MonumentBuilder.luau`, `Declarations` exclusifs au validateur (ex. `TraversalTable`) → **`git rm`**. Retirer de `tools/ci.luau` (`PURE_ZONES` + découverte de tests). **Vérifier** qu'aucune data supprimée n'est lue par le runtime avant de retirer. |
| **Amender le CORE** | roadmap + Annexe C/D : « validateur **archivé** » → « **supprimé** (récupérable via git) ». Voir §11. |
| **CI verte** | `lune run tools/ci` vert après la dette (avant d'ajouter du neuf). |

> **Règle** : ne rien supprimer sans vérifier ses lecteurs (`grep`) ; **une chose à la fois**, CI verte entre
> chaque étape (Règle absolue « non destructif », ETAT-ET-SUITE §Règles).

---

## 5. Cycle de match (`MatchController` réaligné)

- **Boot** du serveur de match → phase **`PREPARATION`**.
- **`PREPARATION → EXPEDITION`** : déclenché par **GO collectif** (tous les présents « prêts ») **ou** timer de
  secours. À cet instant : **snapshot de l'équipe** (joueurs présents) + **rôles figés** + lecture de la
  **config map** (§9) + départ vers le monde.
- **`EXPEDITION → SCORING`** : dès qu'**une** des 3 issues se déclenche (§8).
- Machine **unidirectionnelle** (aucune boucle, aucun respawn de partie). `MatchController` diffuse la phase
  aux clients (déjà fait via `Net "MatchPhase"`).

> En **brique 2** (serveur unique, Studio), ce serveur unique **est** le serveur de match ; le Hub est le point
> de départ. En **brique 3**, l'entrée de Préparation devient le point de `ReserveServer` + téléport d'équipe.

---

## 6. Préparation = équipe + rôles (le cœur du jeu)

- **Salle d'équipe privée** : l'équipe = les joueurs présents en Préparation (brique 2). C'est aussi la salle
  d'où un joueur **envoie des invitations** à le rejoindre (le système de party ; détail réseau = brique 3).
- **Choix de rôle** — nouveau `RoleService` (serveur, **source unique** de l'attribution) + UI (extension de
  `PrepHud`, **cross-platform §3**) :
  - 4 rôles `SCOUT \| CARRIER \| TECHNICIAN \| MEDIC`, **doublons autorisés**, on voit les choix des coéquipiers.
  - Rôle **figé au GO**, lisible en expédition.
- **Effets branchés dès maintenant** (là où le système existe — sinon effet différé, choix quand même actif) :
  - **Medic** : relève prioritaire / plus rapide (`ReviveService`).
  - **Carrier** : portage lourd moins coûteux en Endurance (`CarryService` / `StatsService`).
  - **Technician** : activation plus rapide des mécanismes (`ElevatorController`).
  - **Scout** : repérage des pièges → **différé** (pièges = contenu non construit).
- **Garde-fous CORE §2.3** : un rôle rend meilleur/plus rapide, **jamais le seul** à pouvoir agir ; aucun rôle
  requis pour finir ; jamais de buff permanent.

---

## 7. Systèmes d'expédition

- **Chrono** : attribut map `Chrono` (s). Décompte **serveur** ; diffusé au HUD ; à 0 → issue « Chrono écoulé ».
- **Danger** : `DangerDirector` existant, réaligné (§4) — tourne en `EXPEDITION`, monte avec le temps, palier
  max = reste au max. Ambiance déjà en place ; **les pièges eux-mêmes sont hors périmètre**.
- **Budget de vies** : attribut map `Vies` (défaut 3). Compteur **par joueur** (nouveau, dans
  `PlayerStateService` / cœur pur). Sur **mort réelle** :
  - `vies > 0` → **respawn au CAMP** (couture `CampSpawn`), **butin porté lâché là où on meurt** (récupérable,
    réutilise `CarryService`/drop existant), **`−1 vie`**.
  - `vies = 0` → **`SPECTATING`** (spectateur, `SpectatorController` client existant).
  - **BLESSÉ / relève inchangés** — la relève **ne coûte pas de vie** (CORE §2.2).
- **Camp** : zone sûre + dépôt (`DepositService` existant) + point de respawn.
- **Portail de sortie** : nouvelle couture `ExitPortal` (zone/volume) par monde.

---

## 8. Fin de partie — 3 issues (`MatchEndCore` réécrit, **cœur pur testé**)

| Issue | Déclencheur | Score |
|---|---|---|
| **Extraction** | tous les joueurs **`ALIVE`** simultanément dans la zone `ExitPortal` (set `atExit` de match couvre tous les vivants) | **butin du dépôt** |
| **Anéantissement** | tous les joueurs `SPECTATING` (vies épuisées) | **0** |
| **Chrono écoulé** | chrono → 0 | **0** |

- **Définition de « vivants »** pour l'extraction : joueurs `ALIVE`. Un joueur `DOWNED` (BLESSÉ) **bloque**
  l'extraction (on n'abandonne pas un blessé) jusqu'à sa résolution — relevé (`ALIVE`) ou mort réelle
  (respawn `ALIVE` au camp, ou `SPECTATING` si vies épuisées). `SPECTATING` et `DEAD` ne bloquent pas.
  Condition d'extraction : **aucun joueur `ALIVE`/`DOWNED` hors de `ExitPortal`**, et au moins un `ALIVE` dedans.
- Le score = **total du dépôt** (`SecuredStore` / `ScoreService`), **compté seulement à l'extraction** (CORE §1.4).
- Un mort définitif (spectateur) **ne met pas** l'équipe à 0 : les **vivants** qui sortent valident le score.
- `MatchEndCore` = **fonction pure** `resolve(statuses, atExit, chronoLeft) -> issue?` → testable exhaustivement
  sous Lune (remplace la logique `allResolved`/EXTRACTED actuelle).

---

## 9. Config par map (couture par **attribut**)

Attributs posés sur le Model de la carte (édités par le propriétaire, lus en code au départ d'EXPEDITION —
**jamais figés dans une valeur en dur**, zéro duplication) :

| Attribut | Rôle | Défaut |
|---|---|---|
| `Chrono` | durée de partie (s) | `[À CALIBRER]` |
| `Vies` | budget de vies / joueur | `3` |
| `TeamSize` | cap de joueurs admis | `[À CALIBRER]` |

Une `Declaration` (cœur pur) lit/valide ces attributs avec des défauts sûrs. **Ajoutés au catalogue
`README.md` § « Éditer une carte ».**

---

## 10. UI (toutes **cross-platform §3**)

- **Écran de fin** (SCORING) : **issue** + **score en grand**, puis le détail (CORE §10). Navigable manette/TV,
  lisible mobile.
- **Zone de score du Hub** : panneau au Hub affichant le dernier score (mémoire serveur en brique 2 ;
  DataStore en brique 3).
- **Boussole** (HUD client) : indicateurs de **direction vers coéquipiers + camp** **uniquement** (CORE §7 —
  pas de topologie, pas de butin). Positionnée en zone sûre, scale-based ; le serveur/replication fournit les
  positions (camp = position connue de la couture ; coéquipiers = personnages répliqués).

---

## 11. Coutures & noms (contrat propriétaire ↔ code — `README.md`)

Nouvelles coutures à **ajouter au catalogue `README.md`** (sinon l'édition casse sans erreur visible) :

| Nom / attribut | Reconnu par | Sens |
|---|---|---|
| `ExitPortal` | résolution de fin (§8) | zone de sortie du monde |
| `SpawnCamp` | budget de vies (§7) — **couture existante** (déjà lue par `SpectatorController`) | point de respawn au camp |
| attr `Chrono` / `Vies` / `TeamSize` | config map (§9) | réglages de la carte |

---

## 12. Amendement du CORE (obligatoire dans ce chantier)

Le CORE dit aujourd'hui « validateur **archivé**, pas supprimé » (roadmap « Dette/ménage » + Annexe C + Annexe D).
Décision propriétaire du 2026-08-05 : **on supprime** (récupérable via git). À amender **dans le même chantier** :

- Roadmap : « Archiver le code du validateur (hors build, non supprimé) » → « **Supprimer** le validateur
  (récupérable via git) » — puis **cocher**.
- Annexe C / D : remplacer « code **archivé**, pas supprimé » → « **supprimé**, récupérable via git ».
- Cocher les items livrés de la roadmap (Portail de sortie, boucle, 3 issues, config map, zone de score,
  boussole, budget de vies, rôles) au fur et à mesure.

---

## 13. Tests

- **Cœurs purs sous Lune (TDD)** : `MatchEndCore` (3 issues, exhaustif), budget de vies (compteur/transitions),
  lecture config map, score. `--!strict`, déterministe, `std = expedition-pure`.
- **Runtime jugé en Studio** (CLAUDE.md) : UI Préparation + rôles, respawn camp + drop, boussole, écran de fin,
  **et le cross-platform** (tester tactile via l'émulateur mobile de Studio, manette, clavier).
- **`lune run tools/ci` vert** à chaque commit ; `stylua` avant.

---

## 14. Découpage d'implémentation (phasé — détaillé par writing-plans)

0. **Dette** : supprimer orphelins + validateur, nettoyer enums, réaligner services, amender CORE, **CI verte**.
1. **Squelette de cycle** : `MatchController` recâblé (démarre PREPARATION), `Main` pilote le cycle, issues creuses.
2. **Fondation cross-platform** : couche d'inputs abstraite + helper UI (scale/safe-area/sélection manette),
   réutilisés partout ensuite.
3. **Préparation + rôles** : `RoleService`, UI de choix de rôle (cross-platform), GO collectif.
4. **Systèmes d'expédition** : chrono, Danger réaligné, **budget de vies** (respawn camp / drop / spectateur).
5. **Portail de sortie + fin 3 issues** : `MatchEndCore` réécrit + score.
6. **Config par map** (attributs) + coutures `README`.
7. **UI de fin** + **zone de score Hub**.
8. **Boussole** (cross-platform).

---

## 15. Risques / points ouverts

- **Test cross-platform réel** : le tactile/manette se juge en Studio (émulateur) et idéalement sur device — à
  garder à l'œil, c'est la contrainte la plus facile à laisser déraper.
- **Boussole** : le suivi des coéquipiers à distance dépend de la réplication des personnages (OK en serveur
  unique ; à revalider en brique 3).
- **Zone de score du Hub** : en brique 2 elle est en mémoire serveur (se perd au restart) — normal, DataStore
  en brique 3.
- **`TeamSize`** : simple cap/attribut en brique 2 ; prend son vrai sens (capacité du serveur réservé) en brique 3.
- **Frontière brique 2 → 3** : garder la logique de match **indépendante du transport** (téléport) pour que
  l'emballage serveurs-réservés n'oblige à réécrire ni le cycle ni la résolution de fin.
