# PROJET EXPEDITION

Jeu d'extraction coopératif **Roblox / Luau**.

Ce README explique **comment éditer une carte** à la souris.

## Deux couches : visuel éditable vs logique

Le **visuel** retouchable (cartes, props, UI) vit en assets `.rbxmx` éditables à la souris dans Studio
(`assets/`). La **logique** vit en code (`src/`). La frontière entre les deux, c'est le **nom** (et les
tags) : au chargement, le code lit les instances par leur nom et y (ré)applique la couche de jeu (tags,
attributs, prompts). **Un asset ne porte que du visuel.** Le propriétaire édite l'asset, le code lit la
couture — ni l'un ne casse l'autre.

```
assets/                VISUEL éditable            src/                  LOGIQUE (code)
├── maps/   → cartes (Workspace.Maps)   ←nom→    ├── shared/Models/MapLoader   active (sur place) + couture
├── models/ → prefabs de props                   ├── shared/Models/MapProps    (ré)applique par nom
└── ui/     → écrans [à venir]                    └── server/*Service           lisent tags/attributs/prompts
```

---

## 🔴 Développement live (une place, tout apparaît tout seul)

```bash
./tools/dev        # (ou : bash tools/dev)
```
Puis dans Studio : plugin **Rojo → « Connect »**. Le **code** se met à jour en direct
(`ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayerScripts.Client`), ainsi que les
props/UI/Lighting (`ReplicatedStorage.Assets`). **Aucun import manuel.**

`tools/dev` = `rojo sourcemap --watch` + `darklua process --watch` (conversion auto des `@Shared`) +
`rojo serve dev.project.json` + `save-maps --watch`. **Ctrl-C** arrête tout.

### 🗺️ Les cartes : elles t'appartiennent, rien ne les écrase

⛔ **`Workspace.Maps` n'est PAS live-syncé** (`dev.project.json` ne le sert pas). C'est volontaire : Rojo
ne pousse que fichiers → Studio, donc tant qu'il servait les cartes, il **effaçait** toute retouche faite
dans la place (à la souris ou par un agent via le MCP) au premier re-sync.

Le seul sens qui circule est donc **Studio → fichiers** : tu édites une carte à la souris, tu fais
**`Ctrl+S`**, et `save-maps --watch` (lancé par `tools/dev`) réécrit **toutes** les `assets/maps/*.rbxm`
d'un coup — pour git, le build et la publication. Plus besoin de « Save to File » carte par carte.

> **Quand JE modifie une carte** (fichier `.rbxm`), elle n'apparaît **pas** toute seule : je la pousse dans
> ta place via le **MCP Roblox Studio** (import direct), ou tu rouvres la place. `build.project.json`, lui,
> garde les cartes : c'est l'arbre du **build publiable** (`lune run tools/build`, CI).

### 📛 Catalogue des objets — la couture (à respecter)

**Une carte de match = trois objets** : un `SpawnPoint` (on arrive et on respawne dessus), un `Portal` (on
en sort), un `ExtractionChest` (on le remplit). Tout le reste est du décor.

Le loader reconnaît un objet **par son nom**. Tant que tu respectes ces noms, la logique se rebranche
seule (tu peux tout déplacer, dupliquer, recolorier à la souris). Un objet nommé hors catalogue est
traité comme du **décor** (aucune couture).

| Nom / préfixe | Rôle | Détails |
|---|---|---|
| `Loot_<id>` | Objet de butin à porter (`R-GD-82`) | `<id>` ∈ `coin`, `gem`, `vase`, `statue`, `relic` (définis dans `LootTable`). Le loader applique classe/poids/valeur + un `CarryPrompt`. `statue` = `HEAVY` (deux mains). Un `<id>` inconnu est **ignoré**. |
| `Orb_<KIND>` | Consommable ramassé au contact (`R-GD-84`) | `<KIND>` ∈ `SPEED`, `ENDURANCE`. Reçoit le tag `ResourceOrb` + attributs. |
| `DepositPad` | Zone de **dépôt** (`R-GD-85`) | Reçoit le tag `DepositVolume` : marcher dessus sécurise l'objet porté. Livré dans le prefab **`Assets.Models.DepositPoint`** (un coffre + sa zone) — pose le prefab au camp, rien à configurer. |
| `ElevatorCar` | Cabine d'ascenseur (`T-03`) | Attributs `LowY` / `HighY` (bornes basse/haute) + un `ElevatorPrompt`. |
| `SpawnPoint` | **CAMP** d'un monde — l'objet unique du point d'arrivée (`Config.Expedition.CAMP_SEAM`) | `BasePart` **invisible, POSÉE AU SOL** (le perso apparaît dessus, pas 10 studs au-dessus). Sert à TOUT : arrivée par portail (`PortalService`), arrivée en expédition et respawn au camp (`ExpeditionStart`), marqueur camp de la boussole, cadrage du spectateur. On arrive toujours **tourné vers le centre de la carte** (`PortalService.facing`) — jamais le nez au mur. ⛔ un seul par carte, et **pas de `SpawnCamp`** (fusionné ici). |
| `SpawnLocation`(s) | Répartition de l'équipe au camp (facultatif) | S'il y en a, `ExpeditionStart` répartit l'équipe (jusqu'à 4) dessus **au lieu** du `SpawnPoint` — ajouter des spawns = plus de points d'arrivée. Tous désactivés au runtime sauf celui du Hub (`Main.server`) : aucun spawn parasite. |
| attr `Chrono` *(sur la carte)* | Durée de la partie en secondes (config par map, CORE §8) | Attribut posé sur le **Model de la carte** (`Workspace.Maps.<Map>`). Lu par `ExpeditionStart` au départ de l'expédition ; défaut `600` si absent. |
| `ExtractionChest` *(Model)* | **Le coffre** — là où on met le butin (CORE §3/§5) | Prefab **`Assets.Models.ExtractionChest`** : un gros coffre (20 studs, la taille d'un portail) + son enfant **`Ground`** (`BasePart`) = la zone. Y entrer en portant un objet le **sécurise** (autant de fois qu'on veut) : c'est le score de l'équipe. Le `Ground` reçoit le tag `DepositVolume` (`MapLoader`), lu par `DepositService`. Même contrat qu'un `Portal` (un Model, un `Ground`) et même lecteur (`PortalScan.groundOf`) : changer le visuel ne touche aucune logique. Sans lui, impossible de marquer des points sur la carte. |
| attr `Vies` *(sur la carte)* | Budget de vies par joueur (config par map, CORE §2.2/§8) | Attribut sur le **Model de la carte**. À la mort : respawn au camp (`SpawnPoint`) tant qu'il en reste, sinon spectateur. Lu par `ExpeditionStart` ; défaut `3` si absent. |
| `Portal_<Map>` | **Bloc portail** du hall (navigation physique) | Reçoit un **prompt « PortalPrompt »** (action **carré** manette / **E** clavier, pression) + un **label flottant** (= le nom de la map). Le presser téléporte vers `Workspace.Maps.<Map>`. Ex. `Portal_Entrainement`, `Portal_Jouer`, `Portal_Score`, `Portal_Launch`. `<Map>` = **nom exact** d'une carte. Lu par `PortalService`. |
| `Portal` *(Model)* | **Portail à effet** — sens donné par son attribut `Destination` | `Model` nommé `Portal` (prefab `Assets.Models.Portal`) + attribut **`Destination`** (nom exact d'une carte, ou `@CHOISI` en prépa) + enfant **`Ground`** (`BasePart`, le déclencheur : on marche dessus). Attribut optionnel `PortalColor` (Color3). Lecteur unique : `PortalScan`. **Trois consommateurs selon la carte où il est posé** — dans le **Hub** : entrée dans le sas de préparation (`HubPortals`) ; dans **`Preparation`** : `@CHOISI` = « je suis prêt », `Hub` = retour direct (`PrepFlow`) ; dans une **carte de match** : `Destination = "Hub"` = **LA SORTIE** — y entrer met fin à TON expédition : tu deviens **spectateur** de ceux qui restent, sans malus, et le **dernier sorti termine la partie** (tout le monde rentre au Hub avec le récap). Rester dans la carte quand le chrono atteint 00:00 = **échec, 0 point**. Lu par `ExitService` (§1.4 amendé). |
| `Arrivee` | Point d'arrivée d'une carte (facultatif) | Où l'on atterrit en arrivant par un portail. Sinon : le `SpawnLocation` de la carte, sinon son pivot. |
| *(tout autre nom)* | Décor / structure | Sol, murs, plateformes, rampes, panneaux… **nommage libre**, aucune couture. |

### Règles à respecter

- **Garde les noms du catalogue** — c'est par le nom que le code rebranche la logique.
- **Les `<id>` de `Loot_` doivent exister** dans `LootTable` (sinon l'objet est ignoré).
- **Tout reste `Anchored`** (`R-RBX-09`) — la géométrie statique ne tombe pas.

### Exemples

- **Déplacer un mur** : clique-glisse. Aucune conséquence logique.
- **Ajouter une gemme** : duplique un `Loot_coin` (Ctrl+D), renomme-le **`Loot_gem`**, place-le. Le
  loader applique automatiquement les données de « gem ».
- **Ajouter une orbe de vitesse** : duplique un `Orb_SPEED`, place-le.
- **Nouvel objet visuel** : glisse un prefab de `assets/models/` (palette), renomme-le `Loot_<id>`.

> ⚠️ **Ce catalogue doit rester à jour.** Tout nouvel objet de couture (nouveau préfixe/nom reconnu par
> un loader ou un service) **doit** être ajouté à cette table.
