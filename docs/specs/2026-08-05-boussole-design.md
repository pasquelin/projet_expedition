# Spec — Boussole (navigation, CORE §7)

> **Statut** : design validé (brainstorming 2026-08-05). Source de vérité de design = `docs/EXPEDITION_CORE.md`
> (§7 Navigation ; roadmap PARTIE IV « Boussole (joueurs + camp) », `R-GD-58`) ; ce spec en est une
> **déclinaison d'implémentation** et ne peut pas le contredire.
>
> **Spec jetable** (CORE §« Comment lire ») : une fois livré et coché dans la roadmap, ce fichier est
> historique — la vérité repasse dans le code + le CORE.

---

## 1. Objectif

Fournir la **boussole** du CORE §7 : un repère d'orientation à l'écran qui affiche **uniquement** la
**direction des coéquipiers** et la **direction du camp**. Pas de minimap, pas de topologie, pas
d'emplacement de butin — « rien d'autre ». Par extension du même principe : **pas de N/E/S/O** (ce serait
« autre chose » que joueurs + camp) et **pas de distance affichée** (direction seule).

Forme retenue (brainstorming) : **bandeau horizontal en bas-centre**. Le centre du ruban = « droit devant » ;
les marqueurs glissent horizontalement selon l'orientation de la caméra. Une cible située derrière le joueur
**colle au bord** du ruban (le camp reste toujours trouvable).

---

## 2. Contraintes & principes respectés

- **`R-EN-09`** (la géométrie n'est pas la source de vérité) : la trigonométrie de projection vit dans un
  **cœur pur** testé ; la coquille runtime ne fait que lire des positions et positionner des Frames.
- **Zéro duplication** (règle absolue #4) : le calcul a **une seule source** (`CompassCore`) ; la pastille
  d'icône (aujourd'hui `buildBadge` local à `Hud`) est **extraite dans un helper client partagé** et
  réutilisée par le HUD et la boussole.
- **Une seule source de données camp** : `MatchSession.campCFrame` (déjà calculé à l'armement). Aucune
  recomputation côté client.
- **Autorité serveur** : le camp est diffusé par le serveur (le client ne « devine » pas la position du camp).
- **Tout en `Scale`** (responsive), cohérent avec le HUD reconstruit en code.
- **Enums/config fermés** : tous les réglages dans `Config` (bloc unique `Config.Compass`).

---

## 3. Architecture (découpage)

### 3.1 `src/shared/Core/CompassCore.luau` — ZONE PURE (testée)

Pure, déterministe, sans API Roblox. Convertit un relèvement en position sur le ruban.

```
type Marker = { x: number, clamped: boolean }
-- x     : position sur le ruban, 0 = bord gauche, 0.5 = centre (droit devant), 1 = bord droit
-- clamped : true si la cible est hors du champ visible (marqueur épinglé au bord)

CompassCore.markerX(cameraYaw: number, targetBearing: number, fovRad: number): Marker
```

- `cameraYaw` : cap de la caméra (radians), angle du regard dans le plan XZ.
- `targetBearing` : cap absolu vers la cible (radians), calculé côté runtime depuis les positions XZ.
- `fovRad` : largeur angulaire totale du ruban (radians). Défaut ≈ π (180°).
- Calcul : `rel = wrap(targetBearing - cameraYaw)` ramené dans `[-π, π]` ; `x = 0.5 + rel / fovRad` ;
  si `|rel| > fovRad/2` → `clamped = true` et `x` **borné** à `[0, 1]`.
- Détail signe/repère : documenté dans le fichier ; la seule exigence testée est la **cohérence**
  (droit devant → 0.5 ; à droite → x croît ; pile derrière → colle à un bord ; symétrie gauche/droite).

> La conversion « position monde → `cameraYaw` / `targetBearing` » (qui dépend de `Vector3`/caméra Roblox)
> vit dans la coquille, PAS dans le cœur pur (garde-fou zone pure : pas d'`Instance`, pas de `Vector3`).
> Le cœur ne reçoit que des nombres.

### 3.2 `src/client/Compass.luau` — coquille runtime

- `Compass.init()` : crée le ScreenGui + la bande + s'abonne aux remotes ; branché depuis `Gameplay.client`
  (comme `Hud.init()`).
- Boucle `RunService.RenderStepped` : pour chaque cible (camp + chaque coéquipier présent), calcule le cap
  absolu depuis les positions XZ, appelle `CompassCore.markerX`, repositionne le marqueur (`UDim2` en Scale
  sur X). Cap caméra = orientation de `Workspace.CurrentCamera` projetée sur XZ.
- Cibles :
  - **Camp** : position reçue par le remote `Camp` (voir §4). Marqueur distinct (pastille + icône `CAMP`,
    repli couleur tant que l'asset n'est pas fourni).
  - **Coéquipiers** : `Players:GetPlayers()` moins le local ; chacun ayant un `HumanoidRootPart` dans le
    monde. Couleur = **couleur de rôle** (map `userId → role` alimentée par le remote `PlayerRole` existant ;
    repli couleur neutre si aucun rôle).
- **Visibilité** : ScreenGui activé **uniquement en `EXPEDITION`** (écoute `MatchPhase`, même logique que
  `Hud`). Masqué en PREPARATION/SCORING/HUB.
- Nettoyage : marqueur d'un joueur retiré (Players.PlayerRemoving / plus de character) supprimé ; à la sortie
  d'expédition, position camp oubliée.

### 3.3 `src/client/UiTemplate.luau` — helper partagé (extraction)

Extraire `buildBadge(parent, iconId, color) → Frame` (pastille ronde : fond teinté + contour + icône blanche
teintée, repli pastille si `iconId == ""`) depuis `Hud.luau` vers `UiTemplate`. Brancher `Hud` dessus
(supprime la fonction locale) et l'utiliser dans `Compass`. **Comportement visuel du HUD inchangé.**

---

## 4. Touche serveur (minimale)

- **`Net`** : ajouter le remote **`Camp`** au registre (`{ cf: CFrame }` — les `CFrame` sont sérialisables
  par RemoteEvent). Commentaire : « position du camp de l'expédition en cours (boussole, CORE §7) ».
- **`MatchSession.arm`** : après avoir fixé `campCFrame`, `Net.event("Camp"):FireAllClients({ cf = campCFrame })`.
  Une seule source (le camp déjà calculé). À `disarm`, rien à faire côté serveur (le client oublie sur
  `MatchPhase` ≠ EXPEDITION).

> **Limite brique 2 assumée** : un joueur rejoignant en pleine expédition ne recevra pas l'événement `Camp`
> (diffusé une fois à l'armement, quand toute l'équipe est présente). Hors-scope tant qu'on est en brique 2
> (un seul serveur, équipe photographiée au lancement). La brique 3 (serveurs réservés) rendra ce cas
> naturellement correct ; sinon, re-diffusion `PlayerAdded` triviale à ajouter plus tard.

---

## 5. Config (bloc unique `Config.Compass`)

```
Compass = {
    fovDegrees = 180,          -- largeur angulaire totale du ruban
    band = {                   -- bande, en Scale (bas-centre)
        anchor = ...,          -- AnchorPoint (0.5, 1)
        position = ...,        -- ~ (0.5, 0.97)
        size = ...,            -- ~ (0.34, 0.045)
    },
    markerScale = ...,         -- taille des marqueurs (Scale de la hauteur de bande)
    neutralColor = { r, g, b },-- couleur de repli d'un coéquipier sans rôle
}
```

Plus **`Config.Icons.CAMP`** (nouvelle clé, `""` par défaut → repli pastille, comme les 7 autres icônes du
HUD en attente d'asset IDs). Couleurs en RGB, lues côté client via `UiTemplate.color3`.

---

## 6. Tests (`tests/cores/CompassCore.spec.luau`)

Cœur pur → frktest sous Lune. Cas :

1. **Droit devant** : `markerX(yaw, yaw, π)` → `x = 0.5`, `clamped = false`.
2. **À droite (~+45°)** : `x > 0.5`, `clamped = false` ; symétrique à gauche → `x < 0.5`.
3. **Bord du champ (±90° pour fov = 180°)** : `x` ≈ 0 / 1, non clampé (juste à la limite).
4. **Pile derrière (±180°)** : `clamped = true`, `x` borné (0 ou 1).
5. **Wrap** : un `targetBearing` hors `[-π, π]` (ex. `yaw + 3π/2`) donne le même résultat que son équivalent
   ramené — pas de débordement.
6. **Symétrie** : `+θ` et `−θ` donnent des `x` symétriques autour de 0.5.

CI (`lune run tools/ci`) verte avant commit ; `stylua` d'abord.

---

## 7. Hors-scope (explicite)

- Pas de N/E/S/O, pas de distance, pas d'altitude, pas d'indicateur de butin/relique (CORE §7 « rien d'autre »).
- Pas de re-diffusion camp aux joueurs rejoignant en cours (limite brique 2, §4).
- Pas d'icône camp finale (repli pastille tant que l'asset ID n'est pas fourni — lot « icônes » séparé).

---

## 8. Livrable & Definition of Done

- `CompassCore` pur + specs vertes ; `Compass.luau` branché ; `UiTemplate.buildBadge` extrait et réutilisé
  par `Hud` (HUD visuellement inchangé) ; remote `Camp` + `Config.Compass`/`Icons.CAMP`.
- `lune run tools/ci` **verte**. Testé en Studio (dév live) : en expédition, le marqueur camp pointe le camp
  quand on tourne, colle au bord quand le camp est derrière ; les coéquipiers apparaissent à leur teinte de
  rôle et suivent leurs déplacements ; rien ne s'affiche hors expédition.
- Roadmap CORE PARTIE IV : cocher « Boussole (joueurs + camp) ». Un commit par tâche.
