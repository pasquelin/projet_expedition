# État courant & reprise

> **Fichier léger, écrasé à chaque session** (l'historique est dans git). À lire **en premier**, avec
> `CLAUDE.md`. Le « quoi fait / quoi reste » détaillé vit dans la roadmap du CORE
> (`docs/EXPEDITION_CORE.md` § PARTIE IV).

---

## Focus courant (2026-08-06)

**La boucle de jeu a été refondue et simplifiée.** Une carte = **trois objets** : on arrive sur le
`SpawnPoint`, on remplit le **coffre** (`ExtractionChest`), on s'en va par le **portail** (`Portal`).
Sortir rend **spectateur** de ceux qui restent ; le **dernier sorti termine la partie** ; rester dans la
carte quand le chrono atteint 00:00 = **échec, 0 point**. Tout le monde rentre au Hub avec un **récap**
qui reste affiché jusqu'à ce qu'on le ferme.

**Boucle complète** : HUB → **PRÉPARATION** (équipe, rôle, GO) → **EXPÉDITION** (chrono + Danger + vies +
coffre) → **fin** (extraction / anéantissement / chrono) → **SCORING** → **RETOUR HUB**, rejouable.
Brique 2 : un seul serveur pour tout le monde. L'isolation par serveurs réservés = brique 3.

---

## ⏭️ PROCHAINE SESSION — trois chantiers prêts, dans cet ordre

| # | Chantier | Prompt | Pourquoi cet ordre |
|---|---|---|---|
| 1 | **Amender le CORE** | (pas de prompt : `docs/EXPEDITION_CORE.md` §1.4, §3, §5, Annexe D) | Le code applique des décisions du propriétaire que le CORE **contredit encore** (il dit « extraction d'équipe, tous ensemble », « dépôt au camp », et range l'extraction individuelle parmi les mécaniques supprimées). Règle du projet : une décision qui contredit le CORE est **invalide** tant qu'il n'est pas amendé. Une heure de doc, et tout ce qui suit repart d'un document juste. |
| 2 | **Gestion du score** | `docs/PROMPT-scores.md` | `ScoreCore` existe, est testé, et n'est **appelé nulle part** ; **zéro `DataStore`** dans le dépôt → ni XP, ni Level, ni classement, rien ne survit à la partie. C'est le moteur dont dépend le reste. |
| 3 | **Tableaux du Hub** | `docs/PROMPT-panneaux-hub.md` | La vitrine : 10 panneaux `Board_*` + le **meilleur temps par monde** sur chaque portail. 4 panneaux sur 10 marchent sans persistance (phase 1), les autres attendent le chantier 2. |

**Contenu** (alternative si tu veux jouer avant de compter) : chaque monde n'a qu'**un seul `Loot_*`** et
**aucune `Orb_*`**. La boucle tourne, mais il n'y a presque rien à mettre dans le coffre.

---

## Fait dans la session « boucle de sortie » (2026-08-06)

- **Couture des cartes** : `SpawnCamp` supprimé — le `SpawnPoint` (invisible, **descendu au sol** : il
  flottait de ~10 studs, on arrivait en chute) est la couture UNIQUE du camp. Arrivée toujours **tournée
  vers le centre de la carte**. `ExtractionChest` (prefab coffre + `Ground` tagué `DepositVolume`) posé
  sur les 12 mondes et l'entraînement, **replacé à la main** par le propriétaire. `Portal` → sortie.
- **Serveur** : `ExitService` (ex-abandon) + `ExitCore` (pur, testé) ; `MatchEndCore` réécrit (fin quand
  la carte est vide) ; `MatchResolver` ne teste plus de zone ; `PlayerStateService.exit` (spectateur sans
  mort ni vie consommée) ; `PlayerState` **ciblé sur la game** (il fuitait à tout le serveur).
- **Client** : `CampRef` (source unique du camp), `SpectatorController` **suit les joueurs restants** et
  résout sa cible sur événement (il bouclait sur tous les joueurs 60×/s), récap dans **son propre
  ScreenGui** (il était enfermé dans le HUD, donc invisible au Hub).
- **Hub** : 10 panneaux renommés `Board_*` (surface unifiée `GUIHolder`) ; **les 12 mondes ont enfin un
  portail** (`Galaxy` et « Summer » étaient inertes — `Ground` hors du Model `Portal` ; `AlienTech` et
  `SecretWorld` créés).
- **Workflow** : les cartes **sortent du live-sync** (`dev.project.json`) — Rojo les écrasait à chaque
  re-sync. Sens unique désormais : Studio → `Ctrl+S` → `save-maps` → `assets/maps/`.

## Reste à faire (roadmap CORE PARTIE IV)

- **Effets des 4 rôles** (dépendent du contenu) ; **Momentum (Élan)**.
- **Contenu** : butin, orbes, pièges, mécanismes, **reliques**, peupler les 12 mondes.
- **Autour** : persistance, **Level/XP** (accès aux mondes), télémétrie, classements, musée.
- **BRIQUE 3** : Hub public + serveurs réservés (`TeleportService:ReserveServer`).
- **Dette technique** : `PortalService` pose encore le joueur **+5 studs en l'air** (on tombe en arrivant
  par un portail) alors qu'`ExpeditionStart` le pose au sol — deux chemins à fusionner ; `Chrono`/`Vies`
  ne sont posés sur **aucune** carte (tout tourne sur les défauts) ; `dev.project.json` recopie
  `build.project.json` ; `PrepFlow.departTo` refait à la main `MatchReturn.returnPlayer` ; pivots décalés
  (Hub, Map03, Map05, Map06) ; `map.rbxl` non versionné ; `CarryHud` sur l'ancien asset UI.

---

## Prérequis contenu PAR CARTE (couture — cf. `README.md` § « Éditer une carte »)

Chaque monde (`Map01`..`Map12`) **et la carte d'entraînement**, **trois objets** (décision propriétaire, §1.4 amendé) : **`SpawnPoint`** AU SOL (arrivée +
respawn + boussole + spectateur ; `Config.CAMP_SEAM`), un **`Portal`** `Destination="Hub"` = **LA SORTIE**
(y entrer → spectateur des restants ; le dernier sorti termine la partie ; encore dedans à 00:00 → échec,
0 point), un **`ExtractionChest`** = **le coffre qu'on remplit** (son `Ground` porte le tag `DepositVolume`).
Plus les attributs **`Chrono`** (secondes) et **`Vies`** sur le Model de la carte. Défauts : chrono 600 s,
vies 3.

⚠️ **Contenu encore vide** : chaque carte de match n'a qu'**un seul `Loot_*`** et **aucune `Orb_*`**.

✅ **Fait (les 12 mondes `Map01`..`Map12` + la carte d'entraînement)** : `SpawnPoint` descendu AU SOL (il flottait de
~10 studs → on arrivait en chute) et devenu la couture UNIQUE du camp (`SpawnCamp` supprimé) ; arrivée toujours
**tournée vers le centre de la carte** ; `ExtractionChest` (coffre visible, 20 studs) posé au sol à 226–341 studs
du camp, sur un sol marchable, dégagé et **entouré de géométrie** (filtre anti-mer : la première passe avait posé
des zones invisibles en pleine eau), puis REPLACÉS À LA MAIN par le propriétaire ; `Portal`→Hub à 16 studs du
camp. Reste PAR CARTE : le contenu (butin/orbes) et les attributs `Chrono`/`Vies`.

---

## ⏱️ À TESTER EN JEU (la boucle de sortie n'a été validée QUE côté serveur)

Vérifié en playtest, **ne pas re-tester** : dépôt au coffre → butin dans `g.secured` ; sortie par le portail
→ `SPECTATING` + marqué sorti ; issue `EXTRACTION` avec le butin conservé ; retour au Hub, game détruite,
caméra rendue au joueur. Le reste demande un œil humain.

**Avant de tester** : plugin Rojo → **Connect** (il se déconnecte à chaque `Play` — sinon tu testes du code
périmé, c'est arrivé deux fois).

| # | À vérifier | Comment | Attendu |
|---|---|---|---|
| 1 | **Le récap au Hub** | Entrer en expédition, sortir par le portail | L'écran de fin s'affiche, **reste affiché après le retour au Hub**, et se ferme à la croix **ou au Rond manette** |
| 2 | **Arrivée au camp** | Lancer une expédition | On apparaît **au sol** (pas de chute) et **tourné vers le centre de la carte**, pas face à un mur |
| 3 | **Arrivée par portail** ⚠️ | Passer par le sas de préparation | On tombe encore de ~5 studs — **bug connu** (`ARRIVAL_LIFT`), à corriger |
| 4 | **Remplir le coffre** | Ramasser un `Loot_*`, marcher dans le coffre | Le butin sécurisé monte dans le HUD, l'objet disparaît |
| 5 | **Spectateur** | `multiplayer_playtest` 2 clients : l'un sort, l'autre reste | Le sorti suit **le joueur resté**, et bascule sur le camp quand il n'y a plus personne |
| 6 | **Le dernier sorti clôt** | 2 clients : les deux sortent | La partie se termine **au 2ᵉ**, pas au 1ᵉʳ |
| 7 | **Échec au chrono** | Poser l'attribut `Chrono = 60` sur une carte dans Studio, rester dedans | À 00:00 : **échec, 0 point** même si le coffre est plein |
| 8 | **Placement du portail** | Regarder où il est (16 studs du camp) | Est-il **trop près** ? On peut sortir par accident en arrivant — à juger |

---

## Workflow

```bash
export PATH="$HOME/.rokit/bin:$PATH"     # si outils introuvables
./tools/dev                              # DÉV LIVE (défaut) : watch + rojo serve → Studio « Connect »
```

- Valider : `stylua src/ tests/ tools/` puis **`lune run tools/ci`** (doit rester VERTE). Un commit par tâche.
- **NE PAS** lancer `lune run tools/build` pendant que `./tools/dev` tourne (il efface `.build/processed`).

## Règles absolues (le propriétaire y tient)

1. **Édition en MODE ÉDITION** : toute modif visuelle **bakée dans l'asset**, jamais runtime-only.
2. **Non destructif** : backup + confirmer avant tout destructif ; **une chose à la fois**, vérifier en Studio.
3. **Ne pas toucher** `Galaxy` / `SpacePortal` / `EpicPortal`.
4. **⛔ ZÉRO duplication** : un réglage/valeur = une seule source (`Config`, un cœur pur, un helper).
5. Ne pas gaspiller de tokens : agir quand l'info suffit ; **proposer avant** de générer un asset lourd.

## Pièges (à connaître)

- **⚠️ Rojo/darklua désync (récurrent)** : AJOUTER/SUPPRIMER des fichiers désynchronise `darklua --watch` →
  Studio garde un script périmé (« X is not a valid member », perso ancré, portails morts…). **Correctif :
  plugin Rojo → Disconnect puis Connect** (repull frais) ; si insuffisant, relancer `./tools/dev`. Les
  éditions de fichiers EXISTANTS se syncent seules.
- **Icônes** : Roblox n'affiche que des `rbxassetid` (uploadés) — pas de PNG local ; `assets/icons/` n'est pas
  monté dans l'arbre. D'où l'étape « asset IDs » ci-dessus.
- **Manette PS5** : `ButtonSelect`/Options sont réservés par Roblox (absorbés) → on utilise **Triangle (ButtonY)**.
- Lune : n'écrase pas un `WorldPivot` déjà posé (rebuild fresh) ; `serializeModel(m, true)` = XML.
