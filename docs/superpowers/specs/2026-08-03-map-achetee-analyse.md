# Map achetée (`map.rbxl`) — analyse & cartographie des éléments

> **Date :** 2026-08-03 · **Statut :** analyse (aucun code). Le propriétaire a acheté un template de monde
> multi-zones (« pet simulator / tapping ») et veut l'adopter comme **monde d'Expedition** : `Spawn_Zone`
> = **hub** (spawn + score), les autres zones = **cartes d'expédition**, téléport par points du hub. Le
> **mobilier du template est conservé** pour l'instant (décor) ; ses fonctions seront ré-signifiées **plus
> tard**. Ce document fige **ce que chaque élément non utilisé pourrait devenir** côté Expedition — **sans
> l'implémenter**.

## 1. Structure du fichier

```
Workspace.Map
└── All Zones (Folder)
    ├── Spawn_Zone   → Spawn_Zone (Model)   = HUB (SpawnLocation + portails vers zones + tableaux)
    ├── Island_Zone, Spooky_Zone, Heaven_Zone, Jungle_Zone, Galactic Paradise_Zone,
    │   AlienTech_Zone, Ancient Ruins_Zone, Corrupted Volcano_Zone, Cyber City_Zone,
    │   Secret World_Zone, Magic_Zone, Samurai Land_Zone, Tiki Island_Zone   = 13 mondes thématisés
    └── (chaque zone : un `SpawnPoint`, parfois `Spawn`/`TeleportBack`)
```

- **~5592 MeshParts**, 1560 Models : monde riche, visuel de qualité.
- **Scripts du template retirés** (il ne reste que 2 `Animate`) → **la téléportation et toute logique sont
  à nous** (on garde `PortalService` et le gameplay v2.1).
- **1 seul `SpawnLocation`** (dans le hub), **4 `ProximityPrompt`** (tous des prompts d'achat de pets).

## 2. Éléments UTILISÉS (câblés à notre système)

| Élément du pack | Rôle Expedition | Réf CORE |
|---|---|---|
| `Spawn_Zone` (Model) | **Hub** : spawn, lieu social, tableaux de score | `R-GD-20` (zone sûre) |
| Models de zone dans le hub (`Ancient Ruins`, `Cyber City`, `Galaxy`, `Heaven`, `Magic`, `Samurai Land`, `Spooky`, `Tiki Island`…) | **Points de téléport** vers les cartes → notre couture `Portal_<Map>` | prototype hub v2.3 |
| Les 13 zones (`*_Zone`) | **Cartes d'expédition** (une par thème) | `R-GD-25` (thème), backlog thèmes |
| `SpawnPoint` de chaque zone | **Point d'arrivée** de la carte (notre `Arrivee`/`SpawnCamp`) | `PortalService` |
| `LiveLB`, `Top 1`/`Top 25` (Heaven) | **Tableau de score / classement** dans le hub | `R-GD-60`, `R-CO-26/27/36` |

## 3. Éléments NON UTILISÉS — mobilier du template, décor pour l'instant

> Colonne « Statut » : **DÉCOR** = laissé visible, inerte ; **⚠️ FRONTIÈRE** = si un jour codé, DOIT rester
> cosmétique/honorifique (`R-CO-66`, `R-GD-65` : aucun achat/boost ne modifie score, capacités,
> information ou classement) ; **HORS-THÈME** = concept pet-sim sans équivalent Expedition, à retirer à terme.

### 3.1 Progression & collection (ré-signifiables « méta », cosmétique)

| Élément | Sens pet-sim | Signification possible Expedition | Réf CORE | Statut |
|---|---|---|---|---|
| `RelicInventory` | inventaire de pets/reliques | **Musée des reliques** — expose le butin réellement rapporté (pilier méta) | `R-GD-63` | DÉCOR → fort candidat |
| `RelicUpgrader` | améliorer une relique | **Restauration/mise en valeur cosmétique** d'une relique du musée | `R-GD-62/64` | ⚠️ FRONTIÈRE |
| `Index` | index de pets | **Journal d'expédition / archives** (collection d'artefacts vus) | `R-GD-64` | DÉCOR |
| `Mastery` | maîtrise/niveaux | **Titres liés aux exploits** / maîtrise d'une carte | `R-GD-64`, `R-CO-27` | ⚠️ FRONTIÈRE |
| `Season 1`, `Season 2` | pass saisonnier | **Badges saisonniers** / rotation hebdo (Partie V) | `R-GD-64`, `R-CO-04` | ⚠️ FRONTIÈRE |
| `TotalGems`, `TotalClicks`, `TotalRebirths`, `TimePlayed` | stats de clics | **Stats de joueur** : valeur sécurisée cumulée, courses terminées, temps joué (jamais « clicks/rebirths ») | `R-GD-64` | DÉCOR |

### 3.2 Récompenses & coffres (cosmétique/honorifique uniquement)

| Élément | Sens pet-sim | Signification possible Expedition | Réf CORE | Statut |
|---|---|---|---|---|
| `Daily Rewards`, `DailyChest` | connexion quotidienne | **Récompense de connexion cosmétique** (skins, déco camp) | `R-CO-51`, `R-GD-64` | ⚠️ FRONTIÈRE |
| `GroupChest` | bonus groupe Roblox | **Récompense cosmétique** pour membres du groupe | `R-CO-51` | ⚠️ FRONTIÈRE |
| `VIPChest` | coffre gamepass | **Cosmétique VIP** (jamais avantage de jeu) | `R-CO-66` | ⚠️ FRONTIÈRE |

### 3.3 Boutiques & monétisation (⚠️ zone sensible)

| Élément | Sens pet-sim | Signification possible Expedition | Réf CORE | Statut |
|---|---|---|---|---|
| `RobuxShop`, `RobuxSpent` | achats Robux | **Boutique cosmétique** (tenues, skins de torche/boussole) — **jamais** score/capacité | `R-CO-52/66` | ⚠️ FRONTIÈRE |
| `PotionShop`, `Upgrades` | potions/upgrades de puissance | **Aucun équivalent** direct : un « upgrade de puissance » viole la frontière économique | `R-CO-66`, `R-GD-65` | ⚠️ FRONTIÈRE (à requalifier ou retirer) |
| `GlobalLuckBoost`, `GlobalTapBoost`, `Uncommon`, `Basic` | boosts globaux / raretés | **Aucun boost de capacité admissible.** Au mieux : événement cosmétique global. « Basic/Uncommon » = raretés décoratives | `R-GD-65`, `R-CO-53` | ⚠️ FRONTIÈRE |
| `GlobalGalaxyCoinsBoost` (AlienTech) | boost de monnaie | idem — pas de monnaie de puissance | `R-CO-66` | ⚠️ FRONTIÈRE |

### 3.4 Pets & œufs (hors-thème)

| Élément | Sens pet-sim | Signification possible Expedition | Réf CORE | Statut |
|---|---|---|---|---|
| `Eggs`, `Hero Egg`, `Lunar Egg`, `Galaxy Egg`, `SecretHatched`, `x5Hatch` | éclosion de pets | **Aucun** : Expedition n'a pas de pets. Éventuellement « caisses cosmétiques » à éclore | `R-GD-49/62` | HORS-THÈME |
| `Robux Spawn Egg` | œuf payant Robux | **À retirer** (monétisation d'un système hors-thème) | `R-CO-66` | HORS-THÈME |
| `PetAdventure`, `PetPower`, `Hero Egg` | compagnons/puissance | **Aucun** : pas de compagnon qui modifie une capacité (contredit `R-GD-49/51`) | `R-GD-49/51/65` | HORS-THÈME |

### 3.5 Décor pur (à garder tel quel)

| Élément | Statut |
|---|---|
| `Bank` | DÉCOR (pourrait évoquer le **dépôt sécurisé** `R-GD-07`, mais le dépôt se fait au camp — bâtiment décoratif) |
| `Carnival`, `Summer`, `Jurassic` (mondes) | DÉCOR / futurs thèmes de carte |
| `decore`, `Model`, `Part`, `SkyParticles`, `Meshes/*rock*`, `Spawn1..5`, `StarSpawnPoint` | DÉCOR pur |

## 4. Rappel de garde-fou (à ne jamais oublier en ré-signifiant ce mobilier)

`R-CO-66` (frontière économique, **tous modes**) : **aucun** achat, monnaie ou récompense ne DOIT jamais
modifier un score/classement, accorder une tentative, franchir une arête, contourner un mécanisme, révéler
une information, ni modifier une capacité de déplacement/portage/survie/endurance. `R-GD-62` : la méta est
**exclusivement cosmétique, honorifique ou de collection**. Tout `⚠️ FRONTIÈRE` ci-dessus n'est admissible
que dans ce cadre.

## 5. Nommage final (interne ↔ thème affiché)

Extraction faite en `.rbxm` binaire (`assets/maps/`, montés `Workspace.Maps`). Nom interne = fichier ;
le thème affiché (portail) sera piloté par une table de code (`Declarations`, à créer à l'étape code).

| Interne | Zone du pack | Thème affiché | | Interne | Zone du pack | Thème affiché |
|---|---|---|---|---|---|---|
| `Hub` | Spawn_Zone | Hub | | `Map06` | Heaven_Zone | Heaven |
| `Entrainement` | Tiki Island_Zone | Entraînement | | `Map07` | Magic_Zone | Magic |
| `Map01` | Ancient Ruins_Zone | Ancient Ruins | | `Map08` | Samurai Land_Zone | Samurai Land |
| `Map02` | Corrupted Volcano_Zone | Corrupted Volcano | | `Map09` | Spooky_Zone | Spooky |
| `Map03` | Cyber City_Zone | Cyber City | | `Map10` | Jungle_Zone | Jungle |
| `Map04` | Galactic Paradise_Zone | Galactic Paradise | | `Map11` | Island_Zone | Island |
| `Map05` | AlienTech_Zone | AlienTech | | `Map12` | Secret World_Zone | Secret World |

## 6. Arborescence (état après nettoyage)

```
assets/maps/    → Workspace.Maps : Hub, Entrainement, Map01..Map12  (14 .rbxm ; UN seul dossier)
assets/lighting/→ Lighting (service) : Atmosphere, Bloom, ColorCorrection, DepthOfField, SunRays
                  + réglages du pack ($properties : Ambient .27, Brightness 3, FogEnd 100000)
```
Anciennes maps (`Launch/Jouer/Score`) supprimées ; contenu de jeu d'`Entrainement` (greybox v2.1) préservé
dans l'historique git pour transplant futur dans la zone Tiki.

## 7. Suite (hors de ce document)

- **Studio** : supprimer le `Workspace.Map` importé (doublon) + reconnecter Rojo → arbo propre.
- Table `Declarations` interne→thème + re-brancher `PortalService`/navigation + plan « boucle Jouer/hub » sur ces zones.
- Placer le contenu de jeu dans `Entrainement` (Tiki) puis les autres zones.
- Adapter le CORE §7 (thème unique → monde multi-thèmes pré-acheté : à trancher vs `R-GD-25`/`D-06`).
