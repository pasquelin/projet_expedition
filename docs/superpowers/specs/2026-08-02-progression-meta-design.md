# Spec 7 — Progression méta (musée des reliques, camp personnel, cosmétiques)

> **Statut :** proposé · **Date :** 2026-08-02 · **Auteur :** préparation de session
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) (v2.0) — § 16, § 5, § 12, § 40
> **Rôle de ce document :** spec d'**exécution** de la progression méta. Il **verrouille
> l'architecture et les frontières** de la progression (`R-GD-62..65`, `R-GD-78`, `R-CO-66`)
> **dès maintenant**, alors même que l'**implémentation est reportée** hors de la première version
> jouable. Il ne redéfinit aucun design : il traduit les règles du doc en contraintes de code
> structurellement infranchissables.
> **Dépend de :** Spec 0 (Architecture & Fondations — toolchain, data-driven, autorité serveur,
> selene, jest-lua, DataStore) et Spec 6 (Bibliothèque & compétition — persistance, cycle,
> idempotence des écritures). **Hérite** de toutes leurs conventions sans les répéter.
> **Statut d'implémentation :** **reportée** (`R-GD-78`), **périmètre verrouillé** (ce document).

---

## 1. Objectif et cadrage

### 1.1 Ce qu'on verrouille (et ce qu'on ne construit pas encore)

`R-GD-78` place la progression méta **hors périmètre de la première version jouable** tout en
exigeant que **son périmètre soit figé dès maintenant** : elle « ne peut pas être conçue après coup
sans risquer de contredire `R-CO-66` ». Ce spec répond exactement à cette tension.

- Ce document **fige** : les axes autorisés (`R-GD-64`), le rôle pilier du musée des reliques
  (`R-GD-63`), la frontière économique (`R-CO-66`, `R-GD-65`), et surtout **la séparation
  architecturale** des données cosmétiques et des données de jeu (§ 4) qui rend `R-CO-66`
  *structurellement* inviolable.
- Ce document **ne demande pas** d'écrire le code de progression maintenant. Il définit des
  **coutures**, des **frontières de module**, un **schéma de DataStore** et une **suite de tests de
  non-régression** que la future implémentation devra remplir — sans jamais pouvoir déplacer la
  frontière.

> **Principe directeur (transposé de `R-GD-62`) :** la progression est **exclusivement cosmétique,
> honorifique ou de collection**. Elle **ne modifie jamais une capacité de jeu**. Ce spec fait de
> cet énoncé une propriété *vérifiée par le build*, pas une intention.

### 1.2 Axes autorisés — périmètre fermé (`R-GD-64`)

La progression méta est **fermée** aux neuf axes suivants, et à eux seuls. Toute extension future
passe par la procédure de modification du doc (§ 0.4), jamais par ajout silencieux.

| # | Axe | Nature | Origine |
|---|---|---|---|
| A1 | Musée des reliques et artefacts de collection | Collection (pilier) | `R-GD-63/64` |
| A2 | Décoration du camp personnel | Cosmétique | `R-GD-64` |
| A3 | Tenues d'explorateur | Cosmétique | `R-GD-64` |
| A4 | Skins de torche, de sac, de boussole | Cosmétique | `R-GD-64` |
| A5 | Titres liés aux exploits | Honorifique | `R-GD-64` |
| A6 | Journaux d'expédition | Collection / honorifique | `R-GD-64` |
| A7 | Effets visuels d'extraction | Cosmétique | `R-GD-64` |
| A8 | Badges saisonniers | Honorifique | `R-GD-64` |
| A9 | Archives des meilleures expéditions | Collection / honorifique | `R-GD-64` |

**Chaque axe est purement représentatif.** Aucun n'expose de statistique, de bonus, ni de donnée
consommée par le moteur. Les skins A4 (torche/sac/boussole) sont un piège classique : ils
**changent l'apparence** de l'objet, jamais sa portée, sa durée, son rayon d'éclairage utile, ni ce
que la boussole a le droit d'afficher (`R-GD-53`). Cette contrainte est encodée en § 6.

### 1.3 Ce qui reste à l'humain

Conformément à Spec 0 § 1.3 : la production des **assets** cosmétiques (meshes, textures, VFX,
icônes) est un rôle humain. Le code ne fournit que la **couture** greybox (Spec 0 § 6) et le
**catalogue data-driven** vide/placeholder que l'art viendra remplir.

---

## 2. Objectif & périmètre techniques

### 2.1 Dans le périmètre de ce spec

1. Le **schéma de données** cosmétique/collection et sa **séparation stricte** d'avec les données de
   jeu (§ 4).
2. Le **catalogue data-driven** des axes A1–A9 dans `Declarations/` (§ 4.4).
3. Le **musée des reliques** : modèle, source de vérité de traçabilité, couture d'exposition (§ 3).
4. La **persistance** : un unique DataStore de progression méta, idempotent (§ 5).
5. La **frontière économique verrouillée** et son **garde-fou architectural** (§ 6).
6. Le **plan de tests** de non-altération (§ 7).
7. L'**ordre de construction interne** et sa position en dernier bloc (§ 8).

### 2.2 Hors périmètre (explicite)

- Toute **économie / monnaie / boutique / pub** : n'existe pas et n'est pas conçue ici. `R-CO-66`
  est verrouillée *avant* l'économie, précisément pour qu'aucun de ces systèmes ne puisse naître du
  mauvais côté de la frontière.
- Le **gameplay de partie** (Parties I–IV), la **compétition** (Spec 6) : consommés en lecture
  seule comme sources d'événements, jamais modifiés.
- La **production d'assets** finaux (rôle humain, § 1.3).
- L'**implémentation runtime effective** : reportée (`R-GD-78`). Ce spec en fige le contrat.

---

## 3. Le musée des reliques — pilier de la progression (§ 16, `R-GD-63`)

### 3.1 Principe

`R-GD-63` — **Le musée des reliques est le pilier de la progression.** Le joueur expose, dans son
**camp personnel**, les objets qu'il a **réellement rapportés** — *pas une monnaie abstraite*.

La conséquence de conception est décisive et guide toute l'architecture du musée :

> Le musée est une **projection d'événements de jeu réels**, jamais un solde. On n'« achète » pas
> une pièce de musée, on ne la « débloque » pas contre des points : elle **existe parce qu'une
> extraction réelle a eu lieu**. Le musée transforme le butin en trace et donne rétroactivement du
> sens à chaque décision d'extraction (§ 16).

### 3.2 Traçabilité vers les extractions réelles

La règle « réellement rapportées » impose une **chaîne de traçabilité vérifiable serveur**, jamais
une valeur déclarée par le client. Le seul fait générateur admissible est un objet qui a atteint
l'état **`SÉCURISÉ`** (§ 12) au cours d'une partie, c.-à-d. déposé au camp de partie ou versé au
butin sécurisé lors d'une extraction (`R-GD-06`, `R-GD-07`).

Le **fait générateur d'une entrée de musée** est un `RelicSecuredEvent` émis **par le serveur de
partie** (autorité, Spec 0 P5, `R-RBX-11`) au moment où une relique/artefact éligible passe
`SÉCURISÉ`. Il porte au minimum :

| Champ | Type | Rôle |
|---|---|---|
| `courseId` | `string` | Identifiant de course unique (`R-CO-56`) — clé d'idempotence |
| `playerId` | `number` (UserId) | Propriétaire de la trace |
| `relicId` | `string` (enum objet, § 12) | Quel artefact (référence au catalogue de butin) |
| `mapId` / `mapVersion` | `string` | D'où il vient (snapshot immuable, `R-CO-57`) |
| `securedAtUtc` | `number` | Horodatage serveur |
| `resultKind` | enum | Contexte d'extraction (`R-GD-06`, § 3.3) — honorifique seulement |

**Sens unique de la dépendance :** le gameplay **émet** cet événement ; la progression méta le
**consomme**. La progression méta n'écrit **jamais** vers le gameplay, le score, ou la compétition.
Cette direction est une frontière de module (§ 4.3), pas une convention.

### 3.3 Modèle du musée

Le musée d'un joueur est une **collection append-only d'entrées** dérivées des
`RelicSecuredEvent`. Chaque entrée est **immuable** une fois écrite (aligné sur l'immuabilité des
snapshots, `R-CO-57`). L'agencement d'exposition (quel artefact sur quel socle du camp personnel)
est une donnée **cosmétique séparée** (§ 4.4, axe A2), qui **référence** les entrées par id mais
ne peut ni en créer ni en falsifier.

- Une entrée ne peut **jamais** être créée sans un `RelicSecuredEvent` correspondant et vérifié.
- Le musée est **strictement personnel** et **non compétitif** : il n'entre dans aucun classement,
  aucun score officiel (`R-GD-65`, `R-CO-66`). Les « archives des meilleures expéditions » (A9) et
  les « titres » (A5) sont honorifiques : ils *affichent* des faits, ils ne *pondèrent* rien.
- La complétion du musée **ne débloque aucune capacité**. Au mieux, elle débloque d'**autres
  cosmétiques** (un titre, un socle décoratif) — toujours à l'intérieur des axes A1–A9.

### 3.4 Camp personnel vs camp de partie

Le doc emploie « camp » à deux endroits qu'il ne faut pas confondre :

- Le **camp de partie** (§ 5) — zone sûre d'une expédition, lieu du dépôt définitif et de
  l'extraction. **Gameplay.** Il est la source des `RelicSecuredEvent`.
- Le **camp personnel** (§ 16, `R-GD-63`) — espace persistant, hors partie, propre au joueur, qui
  **accueille le musée** et la décoration (A2). **Progression méta.**

Le camp personnel **consomme** les traces produites au camp de partie ; il n'a aucune influence en
retour sur une partie.

---

## 4. Architecture — séparation STRICTE données cosmétiques / données de jeu

> C'est le cœur du spec. `R-CO-66` et `R-GD-65` ne sont pas défendues par de la vigilance humaine
> mais par une **impossibilité de compilation/lint/test** : les données cosmétiques et les données
> de jeu vivent dans des mondes qui **ne peuvent pas se lire l'un l'autre** dans le sens interdit.

### 4.1 Deux domaines de données disjoints

| | Domaine **Jeu** (existant, Specs 1–6) | Domaine **Méta** (ce spec) |
|---|---|---|
| Contenu | `MonumentState`, capacités, score, Danger, tentatives, classements | Musée, décoration, tenues, skins, titres, journaux, VFX, badges, archives |
| Autorité | Serveur de partie (`R-RBX-11`) | Serveur méta (lecture d'événements, écriture cosmétique) |
| Effet sur une partie | **Décisif** | **Nul, par construction** |
| Stores | OrderedDataStore de classements, snapshots, historiques (Spec 6) | **1 seul** DataStore méta (§ 5) |
| Dépendance | Ne connaît pas le domaine Méta | Consomme des **événements** du domaine Jeu, en lecture seule |

**Règle de dépendance unidirectionnelle (verrouillée) :**

```
   Domaine Jeu  ──émet RelicSecuredEvent──►  Domaine Méta
   Domaine Jeu  ◄───────── RIEN ──────────   Domaine Méta
```

Le domaine Méta **importe** des *types* et des *ids* du domaine Jeu (pour nommer un `relicId`), mais
n'appelle **aucune** fonction qui mute l'état de jeu, le score, ou la compétition. L'inverse est
absolu : **aucun module du domaine Jeu n'importe quoi que ce soit du domaine Méta.**

### 4.2 Emplacement dans l'arborescence (Spec 0 § 4)

Le domaine Méta est un sous-arbre isolé, jamais mélangé au code de partie :

```
src/
├── shared/
│   ├── Declarations/
│   │   └── Meta/                    # ★ catalogue cosmétique data-driven (§ 4.4) — DONNÉES PURES
│   │       ├── CosmeticCatalog.luau #   A2..A8 : entrées cosmétiques (id, axe, asset ref)
│   │       ├── MetaAxes.luau        #   enum fermé des 9 axes A1..A9 (R-GD-64)
│   │       └── MuseumSchema.luau    #   forme d'une entrée de musée (immuable)
│   └── Types/
│       └── Meta.luau                # types du domaine Méta (aucun type de capacité)
├── server/
│   └── Meta/                        # serveur méta : consomme RelicSecuredEvent, persiste
│       ├── MetaStore.luau           #   accès DataStore méta (§ 5)
│       ├── MuseumService.luau       #   ajoute entrées à partir d'événements vérifiés
│       └── CosmeticService.luau     #   déblocage/équipement cosmétique (A2..A8)
└── client/
    └── Meta/                        # présentation du camp personnel, musée, vestiaire (aucune autorité)
```

Le **contrat d'événement** `RelicSecuredEvent` est déclaré côté domaine Jeu (source), pas côté Méta.
Le domaine Méta ne fait que s'y abonner.

### 4.3 La frontière rendue structurellement inviolable

Trois garde-fous cumulés, du plus déclaratif au plus testé :

1. **Interdiction d'import (frontière de module).** Le domaine Jeu ne référence jamais
   `shared/Declarations/Meta/`, `Types/Meta`, ni `server/Meta/`. Un test de graphe de dépendances
   (§ 7, `MT-01`) échoue si un `require` franchit la frontière dans le sens interdit. C'est
   l'équivalent, pour cette frontière, de ce que selene fait pour la pureté (Spec 0 § 5).

2. **Surface d'écriture nulle vers le jeu.** Le domaine Méta n'a **aucune** référence aux modules
   qui écrivent un score, une tentative, un `MonumentState`, une capacité, une entrée de classement.
   `CosmeticService` et `MuseumService` n'exposent que des opérations dont le **type de retour** est
   cosmétique/honorifique (`void`, `MuseumEntry`, `CosmeticUnlock`) — jamais un effet de jeu.
   Un cosmétique ne peut pas produire un type que le moteur consomme, parce qu'il n'en importe pas
   le type.

3. **Séparation physique du stockage.** Les cosmétiques vivent dans **un DataStore distinct** (§ 5),
   jamais dans les stores de score/tentatives/classements (Spec 6). Une écriture cosmétique ne peut
   pas, même par erreur de clé, atteindre un store compétitif.

> Formulé autrement : pour qu'un cosmétique modifie une capacité, il faudrait qu'un module Méta
> importe un module Jeu mutateur — ce que `MT-01` interdit — **et** qu'il en obtienne le type — ce
> qu'il ne peut pas — **et** qu'il écrive dans un store de jeu — ce que la séparation des stores
> empêche. Les trois barrières sont indépendantes ; violer `R-CO-66` demande de casser les trois.

### 4.4 Catalogue data-driven (P3, Spec 0 § 4.1)

Conformément à P3, **aucune** mécanique cosmétique n'est codée en conditions dispersées : tout est
en données typées dans `Declarations/Meta/`.

- `MetaAxes.luau` — enum **fermé** des axes A1..A9 (`R-GD-64`). Ajouter un axe = éditer cette
  déclaration *et* passer la procédure de modification du doc.
- `CosmeticCatalog.luau` — chaque cosmétique = `{ id, axe, assetRef, unlockRule }` où :
  - `assetRef` pointe vers un **greybox placeholder** au départ (Spec 0 § 6), remplaçable par un
    `MeshId`/VFX final sans toucher la logique ;
  - `unlockRule` est **purement descriptif** (« musée contient la relique X », « badge saison N »)
    et **ne référence aucune donnée de capacité ou de score officiel**. Un lint de forme (§ 7,
    `MT-05`) rejette toute `unlockRule` qui citerait un champ de score/capacité.
- `MuseumSchema.luau` — forme immuable d'une `MuseumEntry` (§ 3.2/3.3).

Toutes les valeurs `[À CALIBRER]` (nombre de socles, seuils de badges saisonniers) vivent ici.

---

## 5. Persistance (DataStore progression méta)

### 5.1 Un seul store (§ 40.1)

`R-CO` § 40.1 alloue explicitement **`+ progression méta = 1 DataStore`** dans la volumétrie des
~25 stores. Ce spec s'y tient : **un unique DataStore** pour tout le domaine Méta (musée + tous les
cosmétiques d'un joueur), clé par `UserId`. Pas d'OrderedDataStore (le musée n'est pas classé,
`R-GD-65`).

- **Clé :** `player/{UserId}`.
- **Valeur :** document versionné `{ schemaVersion, museum: MuseumEntry[], cosmetics: {...}, layout: {...} }`.
- **Lecture :** au chargement du joueur ; le camp personnel se reconstruit depuis ce document.
- **Écriture :** `UpdateAsync` (read-modify-write) pour rester correct en cas de sessions
  multiples, jamais `SetAsync` aveugle.

### 5.2 Idempotence (`R-CO-56`, hérité de Spec 6)

Toute écriture de progression est **idempotente** et **porte le `courseId`** du fait générateur :

- Ajout d'entrée de musée : l'entrée est indexée par `courseId + relicId`. Rejouer le même
  `RelicSecuredEvent` (retry réseau, double émission, reprise après crash) **n'ajoute pas de
  doublon**. C'est le même contrat d'idempotence que les écritures de classement (`R-CO-56`),
  appliqué au musée.
- Déblocage cosmétique : idempotent par `cosmeticId` (posséder deux fois n'a pas de sens).
- Aucune écriture méta n'est faite pendant une partie en cours ; elles suivent la fin de course,
  cohérentes avec `R-CO-55` (écritures en fin de course) côté domaine Jeu.

### 5.3 Immuabilité et intégrité

- Une `MuseumEntry` écrite est **immuable** (`R-CO-57`, transposé) : on n'édite jamais une trace,
  on n'en ajoute que de nouvelles. Le `layout` (agencement décoratif) est, lui, mutable — c'est du
  cosmétique A2.
- Le document méta ne contient **aucun** champ lu par le moteur de jeu : le schéma lui-même est une
  barrière (un score n'a pas d'endroit où être stocké côté méta).

---

## 6. Frontière économique verrouillée (`R-CO-66`, `R-GD-65`)

### 6.1 Ce qui est interdit — liste exhaustive

`R-CO-66` (« frontière économique générale, tous modes confondus ») et `R-GD-65` interdisent que
**quelque élément de progression méta que ce soit** (cosmétique, honorifique, collection, et *a
fortiori* tout futur achat/monnaie/pub qui n'existe pas encore) puisse :

| # | Interdit | Origine |
|---|---|---|
| I1 | Modifier un **score** ou un **classement** | `R-CO-66`, `R-GD-65`, `R-CO-52` |
| I2 | Accorder ou **recharger une tentative** | `R-CO-66` |
| I3 | Permettre de **franchir une arête non traversable** | `R-CO-66`, `R-GD-41` |
| I4 | **Contourner** un mécanisme, un verrou ou un puzzle | `R-CO-66` |
| I5 | **Révéler une information** non gratuite (murs, topologie, butin, coéquipiers au-delà de la boussole) | `R-CO-66`, `R-GD-53/54` |
| I6 | Modifier la **vitesse** de déplacement | `R-GD-65`, `R-CO-66` |
| I7 | Modifier le **saut** | `R-GD-65` |
| I8 | Modifier la **santé** / survie | `R-GD-65`, `R-CO-66` |
| I9 | Modifier la **capacité de portage** | `R-GD-65`, `R-CO-66` |
| I10 | Modifier l'**endurance** | `R-GD-65`, `R-CO-66` |
| I11 | Modifier l'**information disponible** (portée boussole incluse) | `R-GD-65`, `R-CO-66` |

Cas concrets à surveiller, car trompeurs :

- **Skin de torche (A4)** : change le modèle/la couleur, **jamais** le rayon utile d'éclairage ni
  la durée. L'éclairage effectif reste une donnée de jeu, hors catalogue cosmétique. → I11/I8.
- **Skin de boussole (A4)** : change l'habillage, **jamais** ce que la boussole affiche (`R-GD-53`).
  → I5/I11.
- **Skin de sac (A4)** : change l'apparence, **jamais** la capacité de portage. → I9.
- **Musée « complet » / titre prestigieux (A1/A5)** : n'accorde **aucun** bonus de score, tentative,
  ni capacité ; débloque au plus d'autres cosmétiques. → I1/I2.
- **Effet visuel d'extraction (A7)** : purement visuel, ne change pas la canalisation ~3 s
  (`R-GD-45`) ni le résultat. → I1/I8.

### 6.2 Garde-fou architectural (rappel opérationnel)

La frontière n'est pas défendue par relecture mais par les trois barrières indépendantes de § 4.3
(interdiction d'import + surface d'écriture nulle + séparation des stores), plus le lint de forme
sur `unlockRule` (§ 4.4). Un test dédié couvre chaque interdit I1–I11 (§ 7).

> Justification (doc § 40) : « Cette frontière est verrouillée **avant** que l'économie n'existe,
> parce qu'elle est impossible à rétablir après coup. » C'est aussi pourquoi ce spec est écrit
> maintenant bien que l'implémentation soit reportée (`R-GD-78`).

---

## 7. Plan de tests — aucun cosmétique ne peut altérer une capacité ou un score

Tests jest-lua exécutés par Lune (Spec 0 § 10). Même en implémentation reportée, ces tests sont
écrits en premier (TDD) et servent de **cahier des charges exécutable** de la frontière. `VC-54`
(≥ 1 test positif et 1 négatif) est la ligne de base.

| ID | Test | Nature | Vérifie |
|---|---|---|---|
| `MT-01` | Graphe de dépendances : aucun `require` du domaine Jeu vers `Meta/`, et aucun `require` de `Meta/` vers un module Jeu **mutateur** | Structurel (échoue le build) | § 4.3 barrière 1 |
| `MT-02` | Types : `CosmeticService`/`MuseumService` n'exposent aucun type de retour du domaine Jeu (score, capacité, `MonumentState`, tentative) | Statique / contrat | § 4.3 barrière 2 |
| `MT-03` | Stores : une écriture cosmétique ne touche que le store méta ; les stores de score/tentatives/classements ne sont jamais ouverts par `Meta/` | Isolation (doublure DataStore) | § 4.3 barrière 3, § 5.1 |
| `MT-04` | Idempotence : rejouer un `RelicSecuredEvent` (même `courseId+relicId`) n'ajoute pas d'entrée en double | Comportement | § 5.2, `R-CO-56` |
| `MT-05` | Lint de forme : toute `unlockRule` citant un champ de score/capacité est rejetée | Data / lint | § 4.4 |
| `MT-06` | Traçabilité : aucune `MuseumEntry` ne peut être créée sans `RelicSecuredEvent` serveur vérifié (une entrée « fabriquée client » est refusée) | Autorité serveur | § 3.2, `R-RBX-11` |
| `MT-07` | **Non-altération capacités** — pour chaque interdit I6–I11 : équiper n'importe quel cosmétique laisse vitesse/saut/santé/portage/endurance/information **inchangés** | Propriété (paramétré par I6..I11) | `R-GD-65` |
| `MT-08` | **Non-altération score/tentative** — pour I1/I2 : posséder/équiper des cosmétiques, compléter le musée, ne change ni score calculé ni compteur de tentatives | Propriété | `R-CO-66`, `R-GD-65` |
| `MT-09` | **Non-contournement** — I3/I4/I5 : aucun cosmétique n'expose d'API franchissant une arête, contournant un verrou, ou étendant l'information (boussole) | Propriété | `R-CO-66`, `R-GD-53/54` |
| `MT-10` | Axes fermés : tout cosmétique du catalogue appartient à A1–A9 ; un axe hors enum échoue | Data | `R-GD-64` |

`MT-07`/`MT-08`/`MT-09` sont des **tests de propriété** : ils bouclent sur l'ensemble complet du
catalogue (et sur des cosmétiques factices adverses) et prouvent l'invariance des grandeurs de jeu.
Ce sont eux qui transforment `R-GD-65`/`R-CO-66` en propriété vérifiée.

Le script `tools/ci.luau` (Spec 0 § 10) intègre `MT-01`/`MT-05`/`MT-10` comme garde-fous de build
(structurels/data), au même titre que la pureté selene.

---

## 8. Ordre de construction interne — et pourquoi c'est le dernier bloc

`R-GD-78` place la progression méta **hors de la première version jouable** : elle est le **bloc 7**
de la roadmap maître (Spec 0 § 8), construit **en dernier**. Raisons :

1. **Elle dépend de faits produits par le jeu.** Sans partie réelle (Specs 2–3), pas de
   `RelicSecuredEvent`, donc rien à tracer (§ 3.2). Le musée est une projection de gameplay
   existant.
2. **Elle dépend de la persistance de Spec 6.** Le DataStore méta réutilise le contrat
   d'idempotence et de fin de course de la bibliothèque/compétition (`R-CO-55/56/57`).
3. **Elle est sans risque pour le reste.** Étant en cul-de-sac de dépendances (personne ne
   l'importe, § 4.3), la retarder ne bloque aucun autre bloc. La reporter est donc le choix à
   moindre risque.
4. **Son périmètre doit néanmoins être figé tôt** (`R-GD-78`, § 40) — d'où ce spec, écrit
   maintenant, qui verrouille la frontière avant que quoi que ce soit d'exploitable n'existe.

**Ordre interne recommandé, quand le bloc démarrera :**

1. `Declarations/Meta/` (enum axes, schéma musée, catalogue placeholder) + `Types/Meta`.
2. Tests structurels/data `MT-01`, `MT-02`, `MT-05`, `MT-10` (frontière avant tout code de service).
3. Contrat d'événement `RelicSecuredEvent` côté domaine Jeu + abonnement Méta ; test `MT-06`.
4. `MetaStore` + idempotence ; tests `MT-03`, `MT-04`.
5. `MuseumService` puis `CosmeticService` ; tests de propriété `MT-07`, `MT-08`, `MT-09`.
6. Présentation `client/Meta/` (camp personnel, musée, vestiaire) sur couture greybox.

Les cosmétiques restent en **greybox placeholder** (Spec 0 § 6) jusqu'à livraison des assets
humains, sans jamais retoucher la logique.

---

## 9. Dépendances

- **Spec 0 — Architecture & Fondations :** toolchain rokit, structure `src/`, data-driven P3,
  autorité serveur P5, selene, jest-lua/Lune, couture greybox § 6.
- **Spec 6 — Bibliothèque & compétition :** modèle de persistance DataStore, cycle de fin de course,
  idempotence des écritures (`R-CO-55/56/57`), volumétrie § 40.1 (le « +1 » méta).
- **Specs 2–3 — `P0`/`MVP-1` :** émetteurs des faits de jeu (passage `SÉCURISÉ`, extraction) d'où
  naît le `RelicSecuredEvent`. Consommés en lecture seule.
- **Dépendance humaine :** production des **assets** cosmétiques (§ 1.3), playtest de rétention.

---

## 10. Décisions de ce spec

| ID | Décision | Justification |
|---|---|---|
| `S7-01` | Progression méta **fermée** aux 9 axes A1–A9 ; extension seulement via procédure doc | `R-GD-64`, périmètre verrouillé (`R-GD-78`) |
| `S7-02` | Deux domaines de données **disjoints** (Jeu / Méta), dépendance **unidirectionnelle** Jeu → Méta | Rend `R-CO-66`/`R-GD-65` structurel, pas déclaratif |
| `S7-03` | Frontière défendue par **trois barrières indépendantes** (import interdit + surface d'écriture nulle + stores séparés) + lint `unlockRule` | Violer `R-CO-66` exigerait de casser les trois |
| `S7-04` | Musée = **projection d'événements réels** (`RelicSecuredEvent`, autorité serveur), jamais une monnaie ni une entrée client | `R-GD-63`, `R-RBX-11` |
| `S7-05` | Fait générateur unique = objet passé **`SÉCURISÉ`** en partie réelle | Traçabilité vers extractions réelles (§ 12, `R-GD-07`) |
| `S7-06` | **1 seul** DataStore méta, clé `UserId`, `UpdateAsync`, jamais d'OrderedDataStore | § 40.1, musée non classé (`R-GD-65`) |
| `S7-07` | Écritures **idempotentes** par `courseId (+relicId / +cosmeticId)`, entrées de musée **immuables** | `R-CO-56/57` |
| `S7-08` | Skins (torche/sac/boussole) = **apparence uniquement** ; les grandeurs utiles restent données de jeu hors catalogue | I6–I11, `R-GD-65` |
| `S7-09` | Tests de **propriété** `MT-07/08/09` prouvant l'invariance des capacités/score sur tout le catalogue | Transforme `R-CO-66`/`R-GD-65` en propriété vérifiée |
| `S7-10` | Bloc construit **en dernier** (roadmap 7), périmètre figé **maintenant** | `R-GD-78`, cul-de-sac de dépendances |

---

## 11. Critères de sortie

Le bloc Progression méta sera « fini » (quand son implémentation démarrera) lorsque, sur une machine
vierge après `rokit install` / `wally install` :

1. L'arborescence `src/**/Meta/` du § 4.2 existe avec modules squelettes typés et en-têtes de
   traçabilité (Spec 0 § 9) citant `R-GD-62..65`, `R-GD-78`, `R-CO-66`.
2. `Declarations/Meta/` contient le catalogue data-driven (axes A1–A9 fermés, schéma de musée,
   entrées placeholder greybox) — `MT-10` vert.
3. Les **trois barrières** sont en place et prouvées : `MT-01` (imports), `MT-02` (types),
   `MT-03` (stores) verts ; `MT-05` (lint `unlockRule`) intégré à `tools/ci`.
4. La traçabilité est prouvée : `MT-06` (pas d'entrée sans événement serveur) et `MT-04`
   (idempotence) verts.
5. Les **tests de propriété de frontière** `MT-07`, `MT-08`, `MT-09` sont verts pour la totalité du
   catalogue et pour des cosmétiques adverses factices — aucune grandeur de jeu (I1–I11) n'est
   altérée.
6. `lune run tools/ci` (selene + stylua --check + jest-lua) est **vert**, y compris les garde-fous
   structurels/data de la frontière.
7. Le camp personnel `client/Meta/` reconstruit musée + décoration depuis le DataStore méta, sur
   assets **greybox** remplaçables sans toucher la logique.

**Critère de sortie de *ce document* (périmètre verrouillé, implémentation reportée) :** le présent
spec fige axes, musée, séparation, persistance, frontière et tests, sans exiger d'écrire le code
maintenant — satisfaisant `R-GD-78` (« périmètre verrouillé dès maintenant, conception impossible
après coup sans contredire `R-CO-66` »).
