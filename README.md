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
Puis dans Studio : plugin **Rojo → « Connect »**. **Tout apparaît et se met à jour en direct** — le code
(`ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayerScripts.Client`) **et** les
cartes/UI (`Workspace.Maps`, `ReplicatedStorage.Assets`), livrés depuis `assets/`. **Aucun import manuel.**

`tools/dev` = `rojo sourcemap --watch` + `darklua process --watch` (conversion auto des `@Shared`) +
`rojo serve build.project.json`. **Ctrl-C** arrête tout.

### 🗺️ Cartes & visuel : « je te livre → ça surgit »

Je génère les cartes/props/UI en **fichiers** dans `assets/` → ils **apparaissent tout seuls** dans ta
place (le code les lit par nom : `Workspace.Maps.<Nom>`, `Assets.UI.<Écran>`).

Grâce à **`$ignoreUnknownInstances`** (dans `build.project.json`), **tout ce que TU ajoutes** dans la place
(déco, blocs, un Baseplate supprimé, de nouveaux objets) **PERSISTE** (`Ctrl+S`) et **n'est jamais
écrasé**. Seules les cartes/écrans **que je livre** se re-synchronisent depuis leurs fichiers.

> Pour **retoucher une carte que j'ai livrée** de façon permanente : soit tu me le dis (je mets le fichier
> à jour → ça re-surgit), soit **clic droit sur la carte → « Save to File »** pour écraser son `.rbxmx`.
> Sauvegarde ta place une fois (`Ctrl+S`) et **rouvre celle-là** (pas « New ») pour garder tes ajouts.

### 📛 Catalogue des objets — la couture (à respecter)

Le loader reconnaît un objet **par son nom**. Tant que tu respectes ces noms, la logique se rebranche
seule (tu peux tout déplacer, dupliquer, recolorier à la souris). Un objet nommé hors catalogue est
traité comme du **décor** (aucune couture).

| Nom / préfixe | Rôle | Détails |
|---|---|---|
| `Loot_<id>` | Objet de butin à porter (`R-GD-82`) | `<id>` ∈ `coin`, `gem`, `vase`, `statue`, `relic` (définis dans `LootTable`). Le loader applique classe/poids/valeur + un `CarryPrompt`. `statue` = `HEAVY` (deux mains). Un `<id>` inconnu est **ignoré**. |
| `Orb_<KIND>` | Consommable ramassé au contact (`R-GD-84`) | `<KIND>` ∈ `SPEED`, `ENDURANCE`. Reçoit le tag `ResourceOrb` + attributs. |
| `DepositPad` | Zone de dépôt (`R-GD-85`) | Reçoit le tag `DepositVolume` : marcher dessus sécurise l'objet porté. |
| `ExtractPad` | Zone d'extraction (`R-GD-45`) | Reçoit un `ExtractPrompt` (maintenir pour s'extraire). |
| `ElevatorCar` | Cabine d'ascenseur (`T-03`) | Attributs `LowY` / `HighY` (bornes basse/haute) + un `ElevatorPrompt`. |
| `StartPad` | Pad « Lancer l'expédition » (mode Jouer, `B-03`) | Reçoit un `StartPrompt` (maintenir pour lancer PREPARATION -> EXPEDITION). |
| `SpawnCamp` | **Camp** d'un monde : arrivée en expédition + (à venir) respawn | `BasePart`/`SpawnLocation` du camp. Au lancement, `ExpeditionStart` y place l'équipe (caméra qui descend + 3-2-1) ; `SpectatorController` y cadre le spectateur. Repli sur `Arrivee`/`SpawnLocation`/pivot si absent. |
| attr `Chrono` *(sur la carte)* | Durée de la partie en secondes (config par map, CORE §8) | Attribut posé sur le **Model de la carte** (`Workspace.Maps.<Map>`). Lu par `ExpeditionStart` au départ de l'expédition ; défaut `600` si absent. |
| `ExitPortal` | **Portail de sortie** d'un monde (extraction d'équipe, CORE §1.4) | `BasePart` (zone). Quand **tous les vivants** de l'équipe y sont ensemble (aucun blessé), la partie se termine en **succès** (score = dépôt). Lu par `MatchResolver`. |
| attr `Vies` *(sur la carte)* | Budget de vies par joueur (config par map, CORE §2.2/§8) | Attribut sur le **Model de la carte**. À la mort : respawn au `SpawnCamp` tant qu'il en reste, sinon spectateur. Lu par `ExpeditionStart` ; défaut `3` si absent. |
| `Portal_<Map>` | **Bloc portail** du hall (navigation physique) | Reçoit un **prompt « PortalPrompt »** (action **carré** manette / **E** clavier, pression) + un **label flottant** (= le nom de la map). Le presser téléporte vers `Workspace.Maps.<Map>`. Ex. `Portal_Entrainement`, `Portal_Jouer`, `Portal_Score`, `Portal_Launch`. `<Map>` = **nom exact** d'une carte. Lu par `PortalService`. |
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
