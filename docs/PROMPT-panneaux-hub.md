# ORDRE DE TRAVAIL — Les tableaux de score du Hub (dev à lancer)

> À lire avec `CLAUDE.md`, `docs/EXPEDITION_CORE.md` (§10, §9, §6.2), `docs/ETAT-ET-SUITE.md` et
> `docs/PROMPT-scores.md` (le moteur ; ceci en est la vitrine).
> Les décisions de la partie 1 sont **actées par le propriétaire** : ne pas les rouvrir.
> Tout l'inventaire a été **mesuré dans la place**, pas supposé.

---

## 1. Décisions actées

- **Les 10 panneaux de `Hub.Boards` affichent tous un score** (répartition ci-dessous).
- **En plus : le meilleur temps PAR CARTE**, affiché sur le **portail de la carte** dans le Hub — chaque
  monde a sa spécialité, et le record se lit là où l'on choisit d'y aller.
- **Les titres sont réécrits par le CODE** depuis des clés de localisation (`Loc`) : rien à retaper dans
  Studio, et le Hub se traduit tout seul.
- **Aucun chiffre factice** : un tableau sans données affiche `—` et un sous-titre honnête.
- ⛔ **L'ENTRAÎNEMENT NE COMPTE NULLE PART.** Le CORE §11 la veut « non classée » : ses parties
  n'alimentent **aucun** tableau — ni le fil, ni les classements, ni les compteurs, ni les records par
  carte, ni les totaux personnels. Le jeu compte **12 mondes** (`Map01` … `Map12`).

---

## 2. Ce qu'il faut afficher (le quoi)

### 2.1 Les 10 panneaux de `Hub.Boards`

Chaque panneau a un `Text` (Part + `BillboardGui`) = titre flottant, et une surface d'affichage.

| Panneau | Position | Titre à poser | Contenu | Surface dispo |
|---|---|---|---|---|
| `Board_Feed` | ouest, isolé | **EXTRACTIONS EN DIRECT** | fil : `@Joueur a extrait 12 400` (succès) et `@Joueur n'est jamais ressorti` (échec, en rouge) | ✅ `ScrollingFrame` + **`Template`** de ligne complet (avatar `rbxthumb`, pseudo, texte, rareté, heure) |
| `Board_CommunityLoot` | centre-ouest, 37 studs | **BUTIN EXTRAIT PAR LA COMMUNAUTÉ** | compteur cumulé | ✅ `SurfaceGui` + `Holder` |
| `Board_ExtractionRate` | centre-ouest, 29 studs | **TAUX D'EXTRACTION** | % d'expéditions qui reviennent + nb d'échecs en sous-titre | ✅ idem |
| `Board_BestRuns` | est (records) | **MEILLEURES EXTRACTIONS** | top butin, onglets **Jour / Semaine / Mois / Tous temps** | ✅ **4 `ScrollingFrame` déjà nommés** `Daily`/`Weekly`/`Monthly`/`AllTime` |
| `Board_Buzzer` | est (records) | **SORTIE AU BUZZER** | l'extraction réussie avec le moins de secondes restantes | ❌ à créer |
| `Board_Runs` | est (records) | **EXPÉDITIONS MENÉES** | nb de parties terminées, toutes issues | ❌ |
| `Board_TeamOfDay` | est (records) | **ÉQUIPE DU JOUR** | les avatars de l'équipe au plus gros butin du jour | ❌ |
| `Board_MyLoot` | est (perso) | **TON BUTIN TOTAL** | cumul personnel | ❌ |
| `Board_MyBest` | est (perso) | **TON MEILLEUR RUN** | butin + carte + date | ❌ |
| `Board_MyRelics` | est (perso) | **TES RELIQUES** | reliques rapportées (CORE §6.2/§9) | ❌ |

**Panneaux personnels** : une `SurfaceGui` parentée au **`PlayerGui`** avec `Adornee` = la surface ne
s'affiche que pour **son** joueur. Chacun lit ses chiffres sur le même mur.

### 2.2 Les records PAR CARTE, sur les portails

Chaque portail du Hub porte un `BillboardGui` avec **deux `TextLabel`** : le nom du monde, et une
sous-ligne du kit (aujourd'hui `« (2.5K Rebirths) »`, vestige sans objet). Cette sous-ligne devient
**le record de la carte** :

```
        Ancient Ruins
   ⏱ 4:12 · @Joueur · 12 400
```

- **Le temps** = durée de l'expédition jusqu'à la sortie du dernier joueur (le plus court gagne).
- ⛔ Ne compter QUE les expéditions terminées en **EXTRACTION** : un run raté n'a pas de temps.
- ⛔ **12 mondes, pas 13** : `Map01` … `Map12`. La carte d'**Entraînement n'a pas de record** — le CORE
  §11 la veut « courte, **non classée** ». Son portail garde donc sa sous-ligne d'origine (ou un texte
  neutre), sans chiffre.
- `MapCatalog` est la **source unique** du lien `internal` (Map01…) ↔ `theme` (nom affiché) ↔ `hubModel`
  (le modèle-portail dans le Hub) : s'en servir, ⛔ ne pas réécrire cette correspondance.

> ✅ **Corrigé avant cette session** : les **12 mondes** ont désormais leur portail (plus celui de
> l'Entraînement, `Tiki Island`) (`Galaxy`→Map04 et le
> portail « Summer » réparés — leur `Ground` pendait hors d'un Model `Portal`, donc `PortalScan` ne les
> voyait pas ; `AlienTech`→Map05 et `SecretWorld`→Map12 créés aux coins libres de la place). Les deux
> nouveaux portails n'ont **pas de libellé flottant** : c'est cette session qui posera tous les titres
> depuis `MapCatalog` + `Loc`, y compris pour remplacer les libellés anglais du kit.

---

## 3. Ce qu'il faut écrire (le comment)

Respecter les deux régimes du dépôt : **règles dans un cœur pur testé**, **runtime qui ne fait que lire
et diffuser**, **autorité serveur** (R-GD-19), **⛔ zéro duplication**, **⛔ GUI du kit obligatoire**.

**a) `src/shared/Declarations/Boards.luau`** (zone PURE — pas d'API Roblox)
La table qui dit, pour chaque panneau : sa **clé de stat**, son **type d'affichage**
(`FEED` / `RANKING` / `VALUE` / `TEAM` / `PERSONAL`), sa **clé de titre** (`Loc`) et son **format**
(nombre, pourcentage, durée `mm:ss`). C'est le seul endroit où l'on décide « ce panneau montre ça ».

**b) `src/shared/Core/BoardsCore.luau`** (zone PURE, testé)
Les règles d'agrégation, sans Roblox : insertion dans un classement borné (top N), calcul du taux
d'extraction, « le record est-il battu ? », tri des records par carte, format `mm:ss`.
→ `tests/cores/boards.spec.luau`.

**c) `src/server/BoardService.luau`** (runtime, autorité)
S'abonne à la **fin de partie** — `ScoreService` **émet déjà** le récap (`Games.fireToGame("Score", …)`) :
s'y brancher, ⛔ ne pas recompter le score. Agrège via `BoardsCore`, garde l'état en mémoire, diffuse aux
clients. Un seul remote pour tous les tableaux (payload = les stats changées), cadence ≤ 1 Hz.

**d) `src/client/Boards.luau`** (rendu, lecture seule)
Remplit les gabarits **existants** : le `Template` de `LiveLB`, les 4 `ScrollingFrame` de `TotalClicks`.
Pour les 6 surfaces manquantes, crée le `SurfaceGui` via `Theme`/`UiTemplate` uniquement (typo
`FredokaOne` + contour noir, comme le kit). Écrit les titres depuis `Loc`.
Les 3 panneaux personnels se rendent dans le `PlayerGui` avec `Adornee`.

**e) Couture**
Les panneaux se reconnaissent **par leur nom**, via `MapLoader`/`MapProps` comme tout le reste du dépôt —
⛔ ne pas inventer un second mécanisme. **Ajouter la ligne au catalogue du `README.md`** (règle `CLAUDE.md` :
une couture non documentée casse l'édition sans erreur visible).

---

## 4. Phasage : ce qui marche aujourd'hui, ce qui attend

Il n'y a **aucune persistance** dans le dépôt (`grep DataStore` sur `src/` : 0 résultat).

| Phase | Panneaux | Dépendance |
|---|---|---|
| **1 — tout de suite** | `LiveLB` (fil) · `GlobalLuckBoost` (taux) · `TotalRebirths` (parties) · `TimePlayed` (buzzer) · **records par carte** (portails) | mémoire du serveur courant, rien d'autre |
| **2 — après persistance** | `TotalClicks` (4 périodes, `OrderedDataStore`) · `GlobalTapBoost` (cumul) · `PetPower` (équipe du jour) · les 3 panneaux personnels | `docs/PROMPT-scores.md` étape B |

**Faire la phase 1 en entier avant de toucher à la phase 2.** Le Hub s'anime immédiatement, les gabarits
du kit sont validés en vrai, et rien n'est jeté : les mêmes vues se rebranchent sur les vraies données.
En phase 1, les panneaux de phase 2 affichent `—` + « bientôt ».

> Nuance à assumer : en phase 1, les records (dont ceux par carte) valent **« depuis l'ouverture du
> serveur »**. C'est honnête si le sous-titre le dit ; ça devient un mensonge si on l'oublie.

---

## 5. Contrat de données (à fixer une fois, réutilisé partout)

Un **run terminé sur un MONDE** produit un enregistrement unique, source de tous les tableaux. Un run
d'Entraînement n'en produit **aucun** (filtre à appliquer une seule fois, à l'émission — ⛔ pas dans chaque
tableau) :

```
{ mapInternal, issue, loot, seconds, deaths, players = { {userId, name} }, at }
```

- `seconds` = durée réelle de l'expédition (chrono initial − restant), **seulement si `issue == EXTRACTION`** ;
- `players` = le roster de la game (pour « équipe du jour » et le fil) ;
- `at` = horodatage serveur (pour l'heure du fil et les agrégats jour/semaine).

⛔ Chaque tableau **dérive** de cet enregistrement : aucun ne recalcule le score, aucun ne relit la game.

---

## 6. Marche à suivre

1. Lire `docs/EXPEDITION_CORE.md` §10 et `docs/ETAT-ET-SUITE.md` (état + pièges) — **avant de coder**.
2. `Boards.luau` (données) + `BoardsCore.luau` + **ses tests** — TDD, rouge d'abord.
3. `BoardService` branché sur la fin de partie ; vérifier au playtest que l'enregistrement tombe.
4. Rendu : `LiveLB` d'abord (le gabarit existe, c'est le plus gratifiant), puis le taux, puis les records
   par carte sur les portails, puis les deux compteurs.
5. `README.md` : la ligne de couture. `ETAT-ET-SUITE.md` : l'état.
6. `stylua src/ tests/ tools/` puis **`lune run tools/ci` verte**. Un commit par étape.
7. Vérification : `multiplayer_playtest` 2 clients → finir une partie → la ligne apparaît dans le fil, le
   taux bouge, le record du portail se met à jour.

---

## 7. Pièges de ce dépôt (coûteux si oubliés)

- **Le Hub n'est plus live-syncé** : il vit dans `map.rbxl`. Une modif côté fichier n'apparaît **pas** dans
  la place (la pousser via le MCP `import_rbxm`, ou rouvrir la place) ; dans l'autre sens **`Ctrl+S`
  suffit**, `save-maps --watch` réécrit `assets/maps/Hub.rbxm` tout seul.
- **Un agent ne peut pas faire `Ctrl+S`** : toute édition faite dans Studio est perdue au rechargement
  tant que le propriétaire n'a pas sauvegardé.
- **Rojo se déconnecte à chaque `Play`** : reconnecter avant de conclure quoi que ce soit d'un test
  (c'est arrivé deux fois en session, dont une où le code testé n'avait jamais été synchronisé).
- **⛔ GUI custom interdite** : tout vient du kit via `Theme`/`UiTemplate`. Ici l'essentiel du visuel est
  **déjà fait** — le réflexe doit être de **remplir les gabarits**, pas d'en dessiner.
- `rbxthumb://type=AvatarBust&id=<userId>` : déjà utilisé par le gabarit de `LiveLB`, c'est la bonne façon
  d'afficher un avatar (aucun appel HTTP).
- Le Hub porte un **pivot décalé de 43 studs** (antérieur) : ne pas s'appuyer sur `GetPivot()` pour y
  positionner quoi que ce soit.

---

## 8. Décisions restées ouvertes (à poser au propriétaire en début de session)

1. **La sous-ligne des portails** portera aussi l'**XP requise** quand le gating arrivera (CORE §9,
   `PROMPT-scores.md` étape C) : deux lignes empilées, ou alternance record / condition d'accès ?
2. **Le fil montre-t-il les échecs ?** Recommandé (c'est ce qui donne du relief), mais ça expose
   publiquement les défaites.
3. **Le record par carte est-il le temps seul, ou temps + butin ?** Deux spécialités possibles par monde
   (le plus rapide / le plus riche) — la sous-ligne peut alterner.

---

## 9. Dépendance à ne pas oublier

Ces tableaux **montrent** ; ils ne produisent rien. Tant que `docs/PROMPT-scores.md` n'est pas fait :
`ScoreCore` reste débranché (le total affiché est le butin brut, sans morts ni bonus), il n'y a ni XP ni
Level, rien ne survit à la partie. La phase 2 en dépend entièrement.
