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

## 🔴 Développement live (une seule place, tout visible, zéro build manuel)

Une **seule commande**, une **seule place** ouverte **une seule fois** — tout apparaît dans l'Explorer et
se met à jour **en direct** (plus de `lune run tools/build`, plus de fermer/rouvrir un `.rbxl`).

```bash
./tools/dev        # (ou : bash tools/dev)
```
Puis dans Studio : plugin **Rojo → « Connect »**. Tu vois alors, live-synced :
- **toutes les cartes posées côte à côte DANS LE MONDE 3D** (`Workspace.Maps` : `Entrainement`, `Jouer`,
  + toute carte générée, chacune dans sa « voie » en X) — visibles et éditables directement à la souris.
- **l'UI** (`ReplicatedStorage.Assets.UI`), **les props** (`Assets.Models`), **et tous les scripts**.
- Toute création/modif de fichier (asset ou script) apparaît **immédiatement**, sans rien fermer.

> Au **Play**, le jeu active la carte du mode choisi (spawn à son camp) ; les autres cartes restent des
> décors inertes à côté. Pour ajouter une carte : je la génère dans `assets/maps/` (voie X suivante) →
> elle surgit dans `Workspace.Maps`.

`tools/dev` lance en tâche de fond : `rojo sourcemap --watch` + `darklua process --watch` (conversion
automatique des requires `@Shared`, tu n'y touches jamais) + `rojo serve build.project.json`. **Ctrl-C**
arrête tout. (`lune run tools/build` ne sert plus qu'à la CI et à la publication — jamais à la main.)

### ✏️ Éditer une carte (dans la place live)

1. **Édite** à la souris (déplace des murs, ajoute/duplique des objets, change des couleurs…).
2. **Persiste** : clic droit sur le model de la carte → **« Save to File… »** → **écrase** le
   `.rbxmx` correspondant (ex. `assets/maps/Entrainement.rbxmx`). Rojo synchronise **fichiers → Studio**,
   donc une édition faite à la souris n'est enregistrée que par « Save to File ».
3. C'est tout : le fichier changé se re-synchronise, la logique se rebranche par les noms (ci-dessous).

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
| `SpawnCamp` | Point d'apparition au camp (mode Jouer) | `SpawnLocation` du camp ; no-respawn (`R-GD-16`) une fois l'expédition lancée. |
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
