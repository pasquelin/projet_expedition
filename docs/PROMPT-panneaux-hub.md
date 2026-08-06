# Prompt de session — LES PANNEAUX DU HUB : 10 tableaux, 10 scores

> À lire avec `CLAUDE.md`, `docs/EXPEDITION_CORE.md` (§10, §9, §6.2), `docs/ETAT-ET-SUITE.md` et
> `docs/PROMPT-scores.md` (le moteur ; ceci en est la vitrine).
> L'inventaire ci-dessous a été **mesuré dans la place**, pas supposé.

---

## 1. Ce qui existe (inventaire exact + géographie)

`Workspace.Maps.Hub.Boards` contient **10 panneaux du kit acheté**, groupés en trois zones. Chacun a un
`Text` (Part + `BillboardGui`) = le titre flottant, et une surface d'affichage. Les noms et titres
viennent du clicker à pets d'origine : **ils ne veulent rien dire pour Expedition**.

| Zone | Panneau | Position | Surface | Titre actuel |
|---|---|---|---|---|
| **Ouest, isolé** | `LiveLB` | (-632, -500) | `SurfaceGui` **Back** : `ScrollingFrame` + un **`Template`** complet (avatar `rbxthumb`, pseudo, texte d'action, image d'objet, rareté, heure) | « LIVE HATCHING BOARD » |
| **Centre-ouest, les 2 grands** | `GlobalTapBoost` | (-506, -488) | `SurfaceGui` Front + `Holder` (Frame) — **37 studs de haut** | aucun |
| | `GlobalLuckBoost` | (-552, -472) | idem — 29 studs | aucun |
| **Est, grappe « records »** | `TotalClicks` | (-472, -234) | `SurfaceGui` Front (50 px/stud) avec **4 `ScrollingFrame` : `Daily` / `Weekly` / `Monthly` / `AllTime`** | « Total Taps » |
| | `TotalRebirths` | (-450, -237) | `GUIHolder` **sans SurfaceGui** | « Total Rebirths » |
| | `TimePlayed` | (-429, -228) | idem | « Time Played » |
| | `PetPower` | (-412, -208) | idem | « Pet Power » |
| **Est, grappe voisine** | `SecretHatched` | (-500, -190) | idem | « Total Secrets Hatched » |
| | `RobuxSpent` | (-493, -169) | idem | « Total Robux Spent » |
| | `TotalGems` | (-476, -155) | idem | « Total Gems » |

Deux panneaux sont **déjà bâtis** pour ce qu'on veut : `TotalClicks` (classement à 4 périodes) et
`LiveLB` (fil d'actualité avec gabarit de ligne). Six n'ont qu'un socle. Aucun code ne lit `Boards`
aujourd'hui (`grep` : 0 occurrence dans `src/`).

---

## 2. La proposition : 10 panneaux, 10 scores

L'idée directrice vient du CORE §1.2 : la tension du jeu, c'est **« on pousse ou on sort ? »**. Les
tableaux les plus intéressants sont ceux qui **dramatisent ce choix** — pas ceux qui empilent des
compteurs. Et la géographie du Hub tombe bien : on traverse **la communauté**, puis **les records**,
puis **soi-même**.

### A. Le fil — `LiveLB` → **« EXTRACTIONS EN DIRECT »**
Une ligne à chaque fin de partie, sur le serveur : avatar + pseudo + résultat + heure.
- succès : « **@Joueur** a extrait **12 400** » ;
- échec : « **@Joueur** n'est **jamais ressorti** » (ligne rouge).
Afficher **aussi les échecs** est ce qui rend le tableau vivant : on lit la difficulté du jeu en passant.
Le gabarit `Template` a déjà tout (avatar, pseudo, texte, rareté = à recycler en couleur de résultat, heure).

### B. Les deux grands panneaux — la communauté
- `GlobalTapBoost` (le plus haut) → **« BUTIN EXTRAIT PAR LA COMMUNAUTÉ »** : un compteur cumulé qui
  monte à chaque extraction. C'est le chiffre « on construit quelque chose ensemble ».
- `GlobalLuckBoost` → **« TAUX D'EXTRACTION »** : le pourcentage d'expéditions qui reviennent, avec le
  compte des échecs en sous-titre. C'est le chiffre « ce jeu est dur », et il bouge tous les jours.

### C. La grappe « RECORDS » (est)
- `TotalClicks` (4 périodes) → **« MEILLEURES EXTRACTIONS »** : le top des plus gros butins extraits,
  onglets **Jour / Semaine / Mois / Tous temps**. C'est le classement compétitif du CORE §10.
- `TimePlayed` → **« SORTIE AU BUZZER »** : l'extraction réussie avec le **moins de secondes restantes**
  au chrono. Célèbre exactement le joueur qui a poussé trop loin et s'en est sorti.
- `TotalRebirths` → **« EXPÉDITIONS MENÉES »** : le nombre de parties terminées, toutes issues confondues.
- `PetPower` → **« ÉQUIPE DU JOUR »** : les avatars de l'équipe qui a extrait le plus gros butin
  aujourd'hui. Le jeu est coopératif — un tableau doit récompenser une **équipe**, pas un solo.

### D. La grappe « TOI » (est, voisine) — panneaux **personnels**
Techniquement : une `SurfaceGui` parentée au **`PlayerGui`** avec `Adornee` = la surface du panneau n'est
vue que par **son** joueur. Chacun lit donc ses propres chiffres sur le même mur.
- `TotalGems` → **« TON BUTIN TOTAL »** (cumul de tout ce que tu as extrait).
- `RobuxSpent` → **« TON MEILLEUR RUN »** (butin + carte + date).
- `SecretHatched` → **« TES RELIQUES »** (CORE §6.2/§9 — la vitrine du musée, le « pilier » de la méta).

---

## 3. Ce que chaque panneau exige comme données

⚠️ **Il n'y a aucune persistance dans le dépôt** (`grep DataStore` sur `src/` : 0 résultat).

| Panneau | Source | Marche AUJOURD'HUI ? |
|---|---|---|
| `LiveLB` (fil) | événements de fin de partie du serveur courant | ✅ oui, rien d'autre à faire |
| `GlobalLuckBoost` (taux) | compteur en mémoire du serveur | ✅ oui (« depuis l'ouverture du serveur ») |
| `TotalRebirths` (parties) | idem | ✅ oui |
| `TimePlayed` (buzzer) | idem | ✅ oui |
| `GlobalTapBoost` (cumul communauté) | `DataStore` incrémental | ❌ |
| `TotalClicks` (classement 4 périodes) | `OrderedDataStore` × 4 | ❌ |
| `PetPower` (équipe du jour) | `DataStore` du jour | ❌ |
| `TotalGems`, `RobuxSpent`, `SecretHatched` (personnels) | profil joueur persistant | ❌ |

→ **4 panneaux sur 10 fonctionnent immédiatement.** Les 6 autres attendent `docs/PROMPT-scores.md`
étape B (persistance).
**Recommandation : faire la phase 1 (les 4) d'abord** — le Hub s'anime tout de suite, les gabarits du kit
sont validés en vrai, et rien n'est jeté : les mêmes vues se rebranchent ensuite sur les vraies données.
En attendant, les 6 autres affichent **« — »** avec un sous-titre honnête (« bientôt »), ⛔ jamais des
chiffres factices.

---

## 4. Les titres : à changer par le CODE, pas à la main

Les titres actuels sont du texte anglais figé dans l'asset. Le projet a une localisation (`Loc`,
`Languages/fr|en`) : chaque panneau doit recevoir son titre depuis une **clé**, posée au chargement.
Conséquence pratique : **tu n'as rien à retaper dans Studio**, et le Hub se traduit tout seul.
Le `TextLabel` du `BillboardGui` existe déjà dans chaque panneau — on écrit dedans, on n'en crée pas.

---

## 5. À trancher avec le propriétaire

1. **La répartition ci-dessus te convient-elle ?** Notamment : les 3 panneaux personnels (grappe est) et
   « ÉQUIPE DU JOUR » sur `PetPower`.
2. **Renommer les modèles ?** `Board_Feed`, `Board_BestRuns`, `Board_MyLoot`… serait cohérent avec la
   convention du dépôt (`Loot_<id>`, `Orb_<KIND>`, `Portal_<Map>`) et rendrait l'Explorer lisible. Mais
   c'est **10 renommages à la souris**, côté propriétaire. À défaut : une table de correspondance en
   données, avec des noms de kit qui resteront mensongers pour toujours. **Renommer est recommandé.**
3. **Le fil montre-t-il les échecs ?** Je le recommande (c'est ce qui donne du relief), mais ça expose
   publiquement les défaites.
4. **Périmètre du « taux d'extraction »** : depuis l'ouverture du serveur (simple, ✅ tout de suite) ou
   global tous serveurs (exige la persistance) ?

---

## 6. Plan proposé (TDD, ⛔ zéro duplication, kit obligatoire)

**Phase 1 — la couture et les 4 panneaux qui marchent déjà**
- `src/shared/Declarations/Boards.luau` (zone PURE) : pour chaque panneau, sa **clé de stat**, son **type
  d'affichage** (`FEED` / `RANKING` / `VALUE` / `TEAM` / `PERSONAL`), sa **clé de titre** (`Loc`), son
  **format** (nombre, pourcentage, durée).
- La couture se pose par nom **via `MapLoader`/`MapProps`**, comme tout le reste — ⛔ ne pas inventer un
  second mécanisme de reconnaissance. **Ajouter la ligne au catalogue du `README.md`** (règle `CLAUDE.md`).
- `BoardService` (serveur, autorité) : s'abonne à la fin de partie — `ScoreService` **émet déjà** le récap,
  s'y brancher plutôt que recompter — agrège en mémoire, diffuse aux clients du Hub.
- Les règles d'agrégation (taux, record, buzzer) vont dans un **cœur pur testé**, pas dans le service.
- Rendu : remplir le `Template` de `LiveLB` et les `ScrollingFrame` de `TotalClicks` **tels quels** ;
  pour les surfaces manquantes, `Theme`/`UiTemplate` uniquement (typo `FredokaOne` + contour, comme le kit).

**Phase 2 — les 6 panneaux persistants**, une fois `PROMPT-scores.md` étape B faite.

**Vérification** : `multiplayer_playtest` 2 clients → finir une partie → la ligne apparaît dans le fil, le
taux et les compteurs bougent. Puis `stylua` + `lune run tools/ci` verte.

---

## 7. Pièges de ce dépôt (coûteux si oubliés)

- **Le Hub n'est plus live-syncé** : il vit dans `map.rbxl`. Une modif côté fichier n'apparaît **pas**
  dans la place (la pousser via le MCP `import_rbxm`, ou rouvrir la place) ; dans l'autre sens **`Ctrl+S`
  suffit**, `save-maps --watch` réécrit `assets/maps/Hub.rbxm` tout seul.
- **Un agent ne peut pas faire `Ctrl+S`** : toute édition faite dans Studio est perdue au rechargement
  tant que le propriétaire n'a pas sauvegardé.
- **Rojo se déconnecte à chaque `Play`** : reconnecter avant de conclure quoi que ce soit d'un test.
- **⛔ GUI custom interdite** : tout vient du kit via `Theme`/`UiTemplate`. Ici l'essentiel du travail
  visuel est **déjà fait dans les panneaux** — le réflexe doit être de **remplir les gabarits**.
- `rbxthumb://type=AvatarBust&id=<userId>` est déjà utilisé par le gabarit de `LiveLB` : c'est la bonne
  façon d'afficher un avatar, sans appel HTTP.
- Le Hub porte un **pivot décalé de 43 studs** (antérieur) : ne pas s'appuyer sur `GetPivot()` pour
  positionner quoi que ce soit dedans.

---

## 8. Dépendance à ne pas oublier

Ces tableaux **montrent** ; ils ne produisent rien. Tant que `docs/PROMPT-scores.md` n'est pas fait :
`ScoreCore` reste débranché (le total affiché est le butin brut, sans morts ni bonus), il n'y a ni XP ni
Level, et rien ne survit à la partie. **6 panneaux sur 10 resteront donc à « — » — c'est acceptable si
c'est assumé, pas si on l'oublie en route.**
