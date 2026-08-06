# État courant & reprise

> **Fichier léger, écrasé à chaque session** (l'historique est dans git). Le **« quoi fait / quoi reste »**
> détaillé vit dans la **roadmap** du CORE : `docs/EXPEDITION_CORE.md` § PARTIE IV. À lire en premier avec
> `CLAUDE.md`.

---

## Focus courant (2026-08-05)

**La vraie boucle de jeu est branchée et jouable de bout en bout**, et l'UI a été refondue (façon jeu vidéo).
La **prochaine étape immédiate** = fournir les **7 asset IDs d'icônes** du HUD (voir plus bas). Ensuite :
calibrage feel + items de roadmap restants (zone de score Hub, boussole, effets des rôles, contenu).

**Boucle en place** : HUB → **PRÉPARATION** (salle d'équipe, choix de rôle, GO) → **EXPÉDITION** (chrono +
Danger + budget de vies) → **FIN 3 issues** (extraction `ExitPortal` d'équipe / anéantissement / chrono) →
**SCORING** (écran de fin) → **RETOUR HUB** (`MatchReturn`), rejouable. En **brique 2** : un seul serveur pour
tout le monde (Hub/prép/expédition = cartes de `Workspace.Maps` + téléports). L'isolation par serveurs
réservés = **brique 3** (à venir). Réf. `docs/specs/2026-08-05-boucle-expedition-design.md`.

---

## ⏭️ PROCHAINE ÉTAPE — icônes du HUD

Le HUD attend **7 asset IDs** (pastilles de couleur en repli tant que vides). Le propriétaire importe dans
**Studio → Asset Manager → Images → Add** les variantes **« White 256px »** de `assets/icons/` :

| Stat | Fichier (`assets/icons/…`) |
|---|---|
| VIE | `Main/Heart/256px/Heart White 256px.png` |
| ENDURANCE | `Player/Arm/256px/Arm White 256px.png` |
| VITESSE | `Main/Lighting/256px/Lighting White 256px.png` |
| DANGER | `Player/Skull/256px/Skull White 256px.png` |
| KITS | `Item/Potion/256px/Potion White 256px.png` |
| SECURED | `Item/Chest/256px/Chest White 256px.png` |
| CHRONO | `Item/Clock/256px/Clock White 256px.png` |

Puis remplir `src/shared/Declarations/Config.luau` → **`Config.Icons`** au format `"rbxassetid://<id>"`.
Ensuite : ajuster tailles/positions du HUD au playtest (tout est en `Scale`).

---

## Déjà en place (cette session)

- **Serveur** : `MatchSession` (état de partie), `MatchResolver` (fin 3 issues, `MatchEndCore` pur testé),
  `ExpeditionStart` (placement camp + intro), `MatchReturn` (retour Hub), `RoleService` (choix de rôle).
  **Budget de vies** (respawn au camp via les `SpawnLocation` du monde, drop au sol, spectateur à 0 vie) ;
  gel d'intro = attribut **`Frozen`** (contrôles bloqués, gravité active — plus de flottement) ; score =
  dépôt si EXTRACTION, sinon 0.
- **Dette faite** : validateur + orphelins (`PlayLoop`/`Session`/`ExtractionService`/`CollapseSequencer`)
  **supprimés** ; enums nettoyés (`GamePhase` = PREPARATION/EXPEDITION/SCORING ; plus d'`EXTRACTED`/
  `COLLAPSE`) ; **CORE amendé**.
- **Config UNIQUE** : `src/shared/Declarations/Config.luau` (Prep/Expedition/Roles/Ui/Carry/Danger/Health/
  Movement/Stats/Lives/**Icons**). Couleurs en RGB → client via `UiTemplate.color3`.
- **UI** : `PrepHud` (4 cartes de rôle épurées + boutons Invite/Change habillés du kit `ItemShopUI`, focus
  manette **sur-mesure**, **reset entre parties**, bascule menu manette = **Triangle/ButtonY**) ;
  `ExpeditionIntro` (caméra descente + décompte **3-2-1 synchro**, handoff doux au GO) ; **HUD reconstruit
  EN CODE**, responsive, **façon jeu vidéo** (3 barres en ligne top-centre + pastilles d'icônes teintées,
  chrono dessous, puces Danger/Kits/Sécurisé ; barres **animées**). `ChronoHud` fusionné dans `Hud`.

## Reste à faire (roadmap CORE PARTIE IV)

- **Zone de score du Hub** (panneau) ; **boussole** (joueurs + camp).
- **Effets des 4 rôles** (dépendent du contenu : pièges/mécanismes) ; **Momentum (Élan)**.
- **Contenu** : pièges à agressivité croissante, mécanismes (pont/vanne/levier), **reliques**, peupler les
  12 mondes.
- **Autour** : stats/télémétrie + persistance, **Level/XP** (accès mondes), classements, musée.
- **BRIQUE 3** : Hub public + **serveurs réservés** par équipe (`TeleportService:ReserveServer`).
- **Divers** : `CarryHud` encore sur l'ancien asset UI ; `assets/ui/Hud.rbxmx` obsolète (supprimable).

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
