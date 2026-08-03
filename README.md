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

## 🔴 Développement live — CODE SEUL (Studio commande le monde)

**Le modèle :** Rojo ne synchronise **que le code** (`src/` → scripts). Le **monde** (cartes, UI,
agencement) t'appartient : tu le construis dans **ta place**, `Ctrl+S` le sauvegarde, **Rojo n'y touche
jamais**. Moi je pousse le **code en direct** (tu n'édites pas de script dans Studio).

```bash
./tools/dev        # (ou : bash tools/dev)
```
Puis dans Studio : plugin **Rojo → « Connect »**. Seuls apparaissent/se mettent à jour en direct :
`ServerScriptService.Server`, `ReplicatedStorage.Shared`, `StarterPlayerScripts.Client`.

`tools/dev` lance en tâche de fond : `rojo sourcemap --watch` + `darklua process --watch` (conversion auto
des requires `@Shared`) + `rojo serve dev.project.json`. **Ctrl-C** arrête tout.
Le **build complet** (cartes/UI incluses, pour la CI/publication) reste `lune run tools/build`.

### 🗺️ Cartes & visuel : « je te livre, tu insères »

Le code lit les cartes dans **`Workspace.Maps`** (par nom) et l'UI dans **`ReplicatedStorage.Assets.UI`**.
Comme le monde t'appartient, tu y déposes ces éléments **une fois** :

1. Je te livre un élément en **fichier `.rbxmx`** (`assets/maps/…`, `assets/ui/…`).
2. Dans Studio : clic droit sur `Workspace.Maps` (ou `ReplicatedStorage.Assets.UI`) → **« Insert from
   File… »** → choisis le `.rbxmx`. Il est maintenant **à toi** : tu le déplaces, l'édites, `Ctrl+S`.
3. Tant que tu **gardes les noms de couture** (catalogue ci-dessous), la logique se rebranche seule au Play.

> Sauvegarde ta place une fois (`Ctrl+S` → un `.rbxl` à toi) et rouvre **celle-là** — pas « New ». Ton
> monde y reste intact, le code arrive par-dessus via **Connect**.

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
| `SpawnCamp` | Point d'apparition au camp (mode Jouer) | `SpawnLocation` du camp. |
| `Portal_<Map>` | **Bloc portail** du hall (navigation physique) | Marcher dessus téléporte vers `Workspace.Maps.<Map>`. Ex. `Portal_Entrainement`, `Portal_Jouer`, `Portal_Score`, `Portal_Launch`. `<Map>` = **nom exact** d'une carte de `Workspace.Maps`. Lu par `PortalService`. |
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
