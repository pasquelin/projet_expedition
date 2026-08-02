# Spec 6 — Bibliothèque & Compétition

> **Statut :** proposé · **Date :** 2026-08-02 · **Auteur :** préparation de session
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) (v2.0) — Partie V, § 34-40, § 3.4, § 29, règles `R-CO-xx`.
> **Rôle de ce document :** spec d'**exécution** du bloc 6 de la roadmap maître (Spec 0, § 8) : modes
> `FREE` / `RANKED`, tentatives, score serveur, majorant anti-triche, classements, cycle UTC,
> persistance DataStore. Il ne **redéfinit aucun** point de design — il décrit **comment** implémenter
> proprement les règles déjà figées, avec services serveur, schémas DataStore, idempotence, tests et
> critères de sortie vérifiables par machine.
> **Dépend de :**
> - **Spec 0 — Architecture & Fondations** : toolchain rokit, `Declarations/` data-driven
>   (`ScoreConstants.luau`), structure `src/{shared,server,client}`, autorité serveur (P5), selene,
>   jest-lua via Lune.
> - **Spec 3 — `MVP-1` runtime (§ 55)** : `MonumentState`, `StateReducer`, phases de partie
>   (`§ 3.1`), événements transactionnels, fin de partie / résultats (`§ 3.2-3.3`). Ce spec **consomme**
>   l'état serveur final d'une course ; il ne le produit pas.
> - **Spec 4 — `MVP-2` atelier / publication (§ 56, § 29)** : snapshot immuable versionné, calcul de
>   `maxExtractableValue` **à la publication**, métadonnées `(mapId, version, seed, generatorVersion,
>   schemaVersion)`. Ce spec **charge et lit** ces artefacts ; il ne les génère pas.

---

## 1. Objectif et cadrage

Ce spec transforme les règles `R-CO-xx` de la Partie V en **services serveur** et en **schémas de
persistance** exécutables clé en main. Il couvre exclusivement la couche « compétition et
bibliothèque » : tout ce qui se passe *entre* la fin d'une course (état serveur produit par Spec 3)
et l'affichage d'un classement ou d'une récompense.

### 1.1 Ce qui est dans le périmètre (§ 57.1, ligne « Compétition » + « Bibliothèque »)

- **Deux modes** : `FREE` (bibliothèque entière, tentatives illimitées, aucun classement) et
  `RANKED` (10 cartes de la rotation, pool de 30 tentatives, classement complet).
- **Bibliothèque cumulative** de cartes publiées, jamais remplacée (`R-CO-77`).
- **Rotation hebdomadaire** de 10 cartes, bascule lundi 08:00 UTC (`R-CO-04/06`).
- **Tentatives** : pool de 30, max 3 par carte et catégorie, consommation, remboursements à liste
  fermée (`§ 36`).
- **Score serveur** : formule unique (`§ 3.4`), calcul exclusivement serveur (`R-GD-08`, `R-CO-42`).
- **Majorant extractible** comme signal anti-triche primaire (`§ 37.1`).
- **Classements** par `(mapId, version)` et par catégorie `SOLO` / `SQUAD`, barème de points continu,
  score hebdomadaire, vue centrée joueur (`§ 38`).
- **Éligibilité** (présence 70 %) et intégrité (`§ 39`).
- **Persistance** : ~25 DataStore, `OrderedDataStore` pour les classements, snapshots immuables,
  écritures idempotentes, clôture ordonnée, purge à 12 semaines (`§ 40`).
- **Frontière économique** verrouillée : récompenses cosmétiques / honorifiques uniquement (`§ 40`).

### 1.2 Hors périmètre

- Génération, validation hors ligne, calcul de `maxExtractableValue` → **Spec 4**.
- `MonumentState`, `StateReducer`, événements transactionnels, calcul du butin sécurisé et du
  résultat de partie → **Spec 3** (ce spec consomme leur sortie).
- Musée des reliques / cosmétiques (progression méta) → **Spec 7** (`§ 16`, périmètre verrouillé,
  implémentation la plus tardive). Ce spec réserve seulement **1 DataStore** `meta_progression`
  (§ 40.1) et n'y écrit pas de contenu méta.
- Matchmaking avancé, Director de difficulté → hors V1 (`§ 57.2`).

### 1.3 Position dans l'ordre de construction du doc

Le doc (`§ 58`) place ce bloc en étapes **14 → 16** : Bibliothèque & cycle (14), Score serveur &
majorant (15), Classements & clôture (16). Ce spec les traite ensemble car ils partagent la couche de
persistance et le cycle UTC. Il vient **après** le runtime (Spec 3) et l'atelier (Spec 4) : sans
snapshot publié et sans état de course, il n'a rien à lire.

---

## 2. Modes `FREE` / `RANKED` (§ 34, `R-CO-02/03`)

`R-CO-77` — Le jeu expose une **bibliothèque cumulative** ; elle s'enrichit, n'est jamais remplacée.

| Dimension | `FREE` (défaut, `R-CO-02`) | `RANKED` (`R-CO-03`) |
|---|---|---|
| Cartes disponibles | Toute la bibliothèque (toutes versions jouables) | Les 10 cartes de la rotation courante uniquement |
| Tentatives | Illimitées | Pool de 30 / semaine, max 3 par `(carte, catégorie)` (`R-CO-10`) |
| Score calculé | Oui (même formule, `R-CO-17`) | Oui |
| Classement | **Aucun** — `FREE` n'alimente jamais un classement officiel (`R-CO-47`) | Complet, par `(mapId, version)` et catégorie |
| Point de consommation d'une tentative | N/A | Début de la phase `EXPEDITION` (`R-CO-60`) |
| Entrée sans tentative | Toujours autorisée | **Refusée** ; l'escouade peut basculer la même carte en `FREE` (`R-CO-76`) |
| Classement masqué avant 1ʳᵉ tentative | N/A | Oui (`R-CO-69`) |
| Cartes retirées de la rotation | Restent jouables (`R-CO-50`) | Retirées immédiatement (`R-CO-09`) |

**Point d'exécution.** Le mode est un paramètre de session de partie décidé au `LOBBY` (Spec 3). Le
service `MatchModeService` (serveur) porte l'enum `Mode = "FREE" | "RANKED"` et **gate** l'entrée
`RANKED` via `AttemptService` (§ 5). Le score est calculé dans **les deux** modes par le même
`ScoreService` (§ 6) — c'est la garantie `R-CO-17` que la formule est unique ; seule la **soumission
au classement** diffère (`R-CO-47` : `FREE` ne soumet jamais).

**Décision d'exécution.** Comme `FREE` et `RANKED` partagent la formule, ils partagent aussi le
`ScoreService` et le calcul du majorant ; le mode ne conditionne que la **destination** du résultat
(classement ou néant). Cela évite deux chemins de score qui divergeraient (`S6-01`).

---

## 3. Cycle hebdomadaire (§ 35)

### 3.1 Règles couvertes

| Règle | Contenu | Traduction d'exécution |
|---|---|---|
| `R-CO-04` | 10 cartes composent la rotation classée | `RotationRecord.mapRefs` a exactement 10 entrées |
| `R-CO-05` | Couvre plusieurs archétypes | Vérifié à la **construction** de la rotation (input humain / atelier), assert au chargement |
| `R-CO-06` | Rotation le **lundi 08:00 UTC** | `CycleClock.nextRotationEpoch()` |
| `R-CO-72` | **Toute** logique de cycle en UTC : fermeture, gel, publication, récompenses, décompte des tentatives | Aucune API `os.date` locale côté serveur ; uniquement `os.time()` (epoch UTC) + arithmétique |
| `R-CO-73` | Le client convertit en local **pour l'affichage seulement** | Conversion faite dans `src/client`, jamais renvoyée au serveur |
| `R-CO-08` | Une version en rotation est immuable | La rotation référence `(mapId, version)`, jamais « la dernière version » |
| `R-CO-09` | Carte défaillante → retirée du classé, classement annulé | `RotationService.retireMap(mapId)` |
| `R-CO-70` | Après retrait, plafond hebdo = **9 000** pour tous, sans redistribution | `weeklyCap` recalculé = `1000 × cartesActives` |
| `R-CO-78` | La rotation DOIT mêler cartes nouvelles et anciennes | Contrainte de composition, vérifiée au chargement (assert : ≥ 1 nouvelle **et** ≥ 1 ancienne) |

### 3.2 `CycleClock` — horloge UTC stricte (`R-CO-72`)

Module serveur pur (testable hors Studio) qui ne dépend que d'un `nowEpoch: number` injecté
(`os.time()` en production, valeur fixe en test).

```lua
-- src/server/Competition/CycleClock.luau  (implémente R-CO-06, R-CO-72, R-CO-73)
export type WeekId = string  -- "2026-W31", dérivé en UTC

-- Lundi 08:00 UTC de la semaine ISO contenant `epoch`.
function CycleClock.rotationStartEpoch(epoch: number): number
function CycleClock.nextRotationEpoch(epoch: number): number
function CycleClock.weekId(epoch: number): WeekId          -- clé de partitionnement des stores
function CycleClock.freezeWindowStart(epoch: number): number -- clôture − fenêtre de gel (§ 3.3)
```

- **Ancrage.** `08:00 UTC` = `28800` secondes après minuit UTC. Le lundi est le jour ISO 1.
  `rotationStartEpoch` soustrait `(isoWeekday-1)` jours + l'offset intra-journée, tout en secondes,
  sans jamais consulter le fuseau de la machine.
- **`weekId`** est la **clé de partitionnement temporel** de tous les stores hebdomadaires
  (classements généraux, ledger joueur). Deux semaines ne se mélangent jamais.
- **Interdit** : `os.date("*t")` sans argument (renvoie l'heure locale). On n'utilise que
  `os.time()` (epoch UTC) et de l'arithmétique. Un test de conversion UTC (§ 12) verrouille ce point.

### 3.3 Séquence de bascule

À `nextRotationEpoch`, un serveur unique (élu par verrou DataStore, § 10.6) exécute la **clôture
ordonnée** `R-CO-48` (détaillée en § 10.5), puis publie la nouvelle `RotationRecord`. La rotation
n'est jamais reconstruite par les serveurs de partie : ils la **lisent** au démarrage
(`R-CO-57` : snapshot chargé une fois).

---

## 4. Tentatives (§ 36)

### 4.1 Règles couvertes

| Règle | Contenu |
|---|---|
| `R-CO-10` | Pool de **30** `[À CALIBRER]` / semaine, plafond **3 par carte et par catégorie** |
| `R-CO-11` | Seul le **meilleur score valide** est conservé |
| `R-CO-60` | Point de consommation : quand tous les joueurs ont chargé et que `EXPEDITION` commence |
| `R-CO-61` | En escouade, chaque membre a une tentative ; **toutes consommées simultanément** |
| `R-CO-74` | Remboursement — **liste fermée** (voir ci-dessous) |
| `R-CO-75` | **Aucun** remboursement (voir ci-dessous) |
| `R-CO-76` | Sans tentative : entrée `RANKED` refusée, `FREE` possible |
| `R-CO-13` | Les tentatives ne sont **jamais** achetables ni rechargeables |

### 4.2 `AttemptService` (serveur, autorité)

Compteur porté par le **ledger joueur** hebdomadaire (§ 10.3), jamais côté client. Structure du solde :

```lua
export type AttemptLedger = {
  weekId: WeekId,
  poolTotal: number,          -- 30 [À CALIBRER], lu depuis Declarations/CompetitionConstants
  poolConsumed: number,       -- ≤ poolTotal
  perMapCategory: { [string]: number },  -- clé "mapId|version|SOLO", plafond 3 (R-CO-10)
}
```

**Consommation (`R-CO-60`, `R-CO-61`).** Déclenchée par un unique appel serveur au **passage en
`EXPEDITION`** (transition d'état émise par Spec 3), pas à l'entrée du lobby ni au chargement :

```
onExpeditionStart(run):
  assert mode == RANKED
  pour chaque joueur p de l'escouade:                 -- R-CO-61 : tous en même temps
     assert canConsume(p, mapRef, category)           -- solde > 0 ET perMapCategory < 3
  transaction atomique (UpdateAsync sur chaque ledger):
     poolConsumed += 1 ; perMapCategory[key] += 1
  attacher run.attemptTxId (idempotence, R-CO-56)
```

L'atomicité « toutes ou aucune » : si un membre échoue le contrôle, **aucune** tentative n'est
consommée et la course ne démarre pas en `RANKED` (elle peut retomber en `FREE`, `R-CO-76`). La
consommation porte un `attemptTxId` unique dérivé du `runId` pour rester **idempotente** si la
transition `EXPEDITION` est rejouée (reconnexion serveur juste après le début).

**Gate d'entrée (`R-CO-76`).** `AttemptService.canEnterRanked(player, mapRef, category)` renvoie
`false` si `poolConsumed >= poolTotal` **ou** `perMapCategory[key] >= 3`. Le `LOBBY` (Spec 3) appelle
ce gate avant d'autoriser le lancement `RANKED` ; l'UI propose alors `FREE`.

### 4.3 Remboursements (`R-CO-74` / `R-CO-75`)

Liste **fermée**, encodée en données (`Declarations/RefundPolicy.luau`) — jamais une heuristique :

```lua
-- RefundPolicy.luau  (R-CO-74 / R-CO-75)
REFUNDABLE = {           -- R-CO-74 : remboursé
  SERVER_CRASH        = true,   -- plantage serveur
  MAP_LOAD_FAILURE    = true,   -- échec de chargement de la carte
  ROBLOX_SESSION_CLOSE= true,   -- fermeture par Roblox AVANT le début de EXPEDITION
  OFFICIAL_INVALIDATION = true, -- erreur serveur invalidant officiellement la course
}
NON_REFUNDABLE = {       -- R-CO-75 : jamais remboursé (documenté pour rejet explicite)
  VOLUNTARY_DISCONNECT, QUICK_DEATH, BAD_SQUAD_COMP, MAP_TOO_HARD, ABANDON_AFTER_START,
}
```

`AttemptService.refund(runId, reason)` :
- rejette si `reason ∉ REFUNDABLE` (assert, `VC-10` : entrée malformée) ;
- crédite via `UpdateAsync` idempotent porté par `refundTxId = runId .. ":refund"` — un double appel
  ne rembourse jamais deux fois ;
- `ROBLOX_SESSION_CLOSE` n'est remboursable **que** si la fermeture précède le point de consommation
  `EXPEDITION` (avant, aucune tentative n'a été consommée : rien à rembourser ; le drapeau sert au
  cas limite « consommée puis fermée dans la même transition »).

**`R-CO-13` par construction.** Aucune API n'existe pour créditer le pool en dehors de `refund` (liste
fermée) et de la **remise à zéro hebdomadaire** (nouveau `weekId` → nouveau ledger). Pas de produit
développeur, pas de passerelle Marketplace touchant les tentatives. Vérifié par revue et par
l'absence de tout chemin d'écriture `poolTotal`/`poolConsumed` hors de ces deux points (`S6-02`).

---

## 5. Score serveur & équité (§ 37, § 3.4)

### 5.1 Formule (`R-GD-07`, `R-GD-08`, `R-CO-17`)

Le score est calculé **exclusivement serveur** (`R-GD-08`, `R-CO-42`) à partir de l'état de course
final produit par Spec 3 — **jamais** d'une valeur transmise par le client.

```
Score =   Σ valeur(butin sécurisé)
        + Σ bonus(reliques sécurisées)
        + secrets_découverts   × VAL_SECRET
        + temps_restant_s      × COEFF_TEMPS
        + bonus_résultat
        + bonus_coopération
        − morts                × MALUS_MORT
        − pièges_déclenchés    × MALUS_PIEGE
```

Toutes les constantes vivent dans `Declarations/ScoreConstants.luau` (Spec 0, § 4.1) — **aucune valeur
en dur** dans le service :

| Constante | Valeur de départ `[À CALIBRER]` |
|---|---|
| `VAL_SECRET` | 4 000 |
| `COEFF_TEMPS` | 20 / s restante |
| `MALUS_MORT` | 3 000 |
| `MALUS_PIEGE` | 500 |
| `BONUS_PARFAIT` | ×1,25 (multiplicatif, résultat) |
| `BONUS_HEROIQUE` | +6 000 (additif, résultat) |

`R-GD-61` — **Plafond du bonus de temps.** `temps_restant_s × COEFF_TEMPS` est écrêté à **10 %** du
score typique d'une course réussie `[À CALIBRER]` (`BONUS_TEMPS_CAP_RATIO` dans `ScoreConstants`). Le
`ScoreService` applique l'écrêtage **avant** somme finale et expose, dans la télémétrie, le fait que
le plafond a mordu — pour la vérification d'équilibrage exigée par `R-GD-61`.

### 5.2 `ScoreService` (module pur)

```lua
-- src/server/Competition/ScoreService.luau  (R-GD-07/08, R-CO-17/42)
export type RunOutcome = {          -- fourni par Spec 3 (état serveur final, autoritaire)
  securedLootValue: number,
  securedRelicBonus: number,
  secretsFound: number,
  timeRemainingSec: number,
  result: "PERFECT" | "NORMAL" | "HEROIC" | "DEFEAT",
  coopBonus: number,
  deaths: number,
  trapsTriggered: number,
}
function ScoreService.compute(outcome: RunOutcome, k: ScoreConstants): number
```

- **Fonction pure** (mêmes entrées → même score, bit pour bit), testable en isolation via jest-lua
  sans instancier une seule `Part` — cohérent avec la doctrine de test de Spec 0.
- `result` mappe les bonus : `PERFECT` → ×`BONUS_PARFAIT`, `HEROIC` → +`BONUS_HEROIQUE`, `DEFEAT` →
  aucun bonus de temps/survie/résultat mais le **butin déjà sécurisé compte** (`R-GD-46`).
- `R-GD-47` — le score doit être **strictement positif** pour que la course soit « terminée » et
  classée. Un score ≤ 0 → non classé, points = 0 (`R-CO-30`, ligne « sans butin sécurisé »).
- **Aucun `bonus de difficulté`** (`R-CO-18`), **aucun malus sur les kits de réanimation**
  (`R-CO-19`) : ces termes n'existent tout simplement pas dans la formule — vérifié par test négatif.

### 5.3 Équité (`R-CO-24`, `R-CO-25`, `R-CO-20`)

- L'équité exigée est celle des **conditions initiales**, pas le déterminisme d'exécution
  (`R-CO-24`) : structure, mécanismes, verrous, états initiaux, pièges, spawns, butin
  (emplacement/classe/valeur), courbe de Danger, catalogue d'événements — tout cela provient du
  **snapshot immuable** (Spec 4), donc identique pour tous les joueurs d'une même `(mapId, version)`.
- `R-CO-25` — **Aucun tirage aléatoire n'affecte la valeur ni la présence du butin.** La valeur du
  butin sécurisé lue par `ScoreService` provient de la `LootTable` (Declarations) appliquée au
  snapshot, jamais d'un `Random` runtime. Garde-fou : le calcul de `securedLootValue` en amont
  (Spec 3) n'utilise aucune source aléatoire ; ce spec en hérite.
- `R-CO-20` — **Départage à score égal par horodatage serveur de soumission**, le plus ancien
  l'emportant. Chaque soumission porte `submittedAtEpoch` (UTC). Comme `OrderedDataStore` ne trie que
  sur un entier, le départage est implémenté au **calcul des rangs** (§ 7.4), pas dans le store.

---

## 6. Majorant extractible — anti-triche (§ 37.1)

### 6.1 Rôle

| Règle | Contenu |
|---|---|
| `R-CO-21` | Chaque carte expose `maxExtractableValue`, calculée **à la publication** (Spec 4) |
| `R-CO-22` | C'est un **majorant**, pas un optimum : somme des valeurs de tout butin possédant, dans **au moins un état atteignable**, une route d'extraction valide |
| `R-CO-23` | Tout score > majorant + bonus maximaux est **automatiquement rejeté** — meilleur signal anti-triche : exact, serveur, incontournable |

Ce spec **ne calcule pas** `maxExtractableValue` (c'est le validateur/atelier, Spec 4). Il le **lit**
dans le snapshot chargé (`R-AT-17` liste `maxExtractableValue` parmi les métadonnées de version) et
l'utilise comme borne de rejet.

### 6.2 `IntegrityGuard.checkUpperBound`

```lua
-- src/server/Competition/IntegrityGuard.luau  (R-CO-23, R-CO-42, R-CO-44)
function IntegrityGuard.maxAdmissibleScore(snapshot, k: ScoreConstants): number
  -- = maxExtractableValue
  --   + maxSecrets × VAL_SECRET            (secrets déclarés dans le snapshot)
  --   + BONUS_TEMPS_CAP (plafond §5.1)
  --   + bonus de résultat maximal (PERFECT: appliqué au majorant ; HEROIC: +BONUS_HEROIQUE)
  --   + coopBonus maximal théorique
  --   (aucun malus : ils ne peuvent qu'abaisser un score)

function IntegrityGuard.reject(score, snapshot, k): boolean  -- score > maxAdmissibleScore
```

- **Rejet automatique** (`R-CO-23`) : tout score au-dessus de ce plafond est refusé **avant** toute
  écriture DataStore. Un score rejeté n'entre jamais au classement et déclenche un signalement.
- `R-CO-44` — **Signalement du plancher physique.** Toute course d'une durée inférieure au plancher
  physique calculé (temps minimal théorique d'extraction, dérivé du snapshot par Spec 4 ou estimé)
  est **signalée** — pas rejetée d'office, mais marquée pour revue (`flagged = true` dans la
  télémétrie, § 8.3).
- Le majorant est un **plafond**, pas une cible : un score légitime est en pratique bien en dessous.
  Le rejet ne mord que sur les scores impossibles (butin injecté, temps négatif, valeur gonflée).

---

## 7. Classements (§ 38)

### 7.1 Règles couvertes

| Règle | Contenu |
|---|---|
| `R-CO-26` | Un classement par carte, par catégorie, attaché à `(mapId, version)` |
| `R-CO-27` | Le 1ᵉʳ reçoit le titre **champion de carte** |
| `R-CO-28` | Les scores bruts **ne sont jamais additionnés entre cartes** |
| `R-CO-30` | Barème **continu** (table ci-dessous) |
| `R-CO-62` | Barème simulé sur 20 / 100 / 1 000 / 10 000 joueurs avant verrouillage |
| `R-CO-31` | Score hebdo = Σ points sur les 10 cartes ; plafond 10 000, plancher participation complète 1 000 |
| `R-CO-32` | Les 10 cartes comptent ; une carte non jouée = 0 |
| `R-CO-33` | Catégories V1 : `SOLO` et `SQUAD` (2 à 4) |
| `R-CO-36` | Classement **centré sur le joueur** |
| `R-CO-63` / `R-CO-67` | La composition d'escouade est un **record secondaire**, attribut de course, jamais un classement |
| `R-CO-34` | Un joueur peut changer de coéquipiers librement |
| `R-CO-35` | Chaque tentative enregistre : participants, catégorie, score, `(mapId, version)`, `generatorVersion`, durée, horodatage, événements notables |
| `R-CO-45` | Télémétrie des **20 meilleures courses** par carte et catégorie, conservée jusqu'à l'archivage |
| `R-CO-46` | Un score invalidé après publication est retiré et le classement recalculé |

### 7.2 Barème de points — table exacte (`R-CO-30`)

Encodée en données dans `Declarations/PointsScale.luau`. Barème **continu** (pas par paliers) :

```
Rang 1 à 10 — table fixe :
  1er : 1000   2e : 950   3e : 910   4e : 875   5e : 845
  6e :  820    7e : 800   8e : 785   9e : 770  10e : 760

Rang 11 à N, si N > 11 :
  p      = (rang - 11) / (N - 11)
  points = 100 + 660 × (1 - p)^1.6

Cas particulier N = 11 : rang 11 = 760
Carte terminée mais mal classée : jamais moins de 100
Carte non tentée, ou sans butin sécurisé : 0
```

- **Raccord exactement continu** (`R-CO-30`) : au rang 11, `p = 0` ⇒ `points = 100 + 660 = 760`,
  identique à la 10ᵉ place de la table fixe. Un test de continuité (§ 12) verrouille l'égalité
  `pointsForRank(11, N) == 760` pour tout `N ≥ 11`.
- **Arrondi** : `math.round` sur le résultat continu (points entiers). Décision `S6-03`.
- `pointsForRank(rank, N)` est **pure** et testée sur les frontières (rang 1, 10, 11, N, `N = 11`).

### 7.3 Score hebdomadaire (`R-CO-31/32`)

```
scoreHebdo(player) = Σ  pointsForRank(rang(player, mapᵢ, cat), Nᵢ)   pour i = 1..10
```

- Une carte **non jouée** rapporte 0 (`R-CO-32`) — aucune ligne dans le ledger pour cette carte.
- **Plafond 10 000** = 10 cartes × 1 000 pts max. **Plancher de participation complète 1 000**
  (`R-CO-31`) : un joueur qui a joué et terminé les 10 cartes ne descend jamais sous 1 000 (10 × 100
  minimum garanti par carte terminée).
- `R-CO-70` — Si une carte est **retirée**, le plafond passe à **9 000** (9 × 1 000), sans
  redistribution : `weeklyCap = 1000 × cartesActives`. Aucune carte ne « récupère » les points de la
  carte retirée.
- **Jamais d'addition de scores bruts** (`R-CO-28`) : on additionne des **points de classement**, pas
  des scores. Le score hebdo est calculé **à la clôture** (§ 10.5), car `pointsForRank` dépend du
  rang et de `N`, connus seulement une fois le classement gelé.

### 7.4 Calcul des rangs & départage

- Le classement brut d'une `(mapId, version, catégorie)` vit dans un **`OrderedDataStore`** (§ 10.2),
  qui trie sur l'entier « meilleur score valide » de chaque joueur.
- **Départage `R-CO-20`** (horodatage serveur, plus ancien gagne) : `OrderedDataStore` ne trie que sur
  l'entier score. Le départage est appliqué au moment du **calcul des points à la clôture** : à score
  égal, on lit `submittedAtEpoch` (stocké dans le ledger joueur, § 10.3) et on ordonne les ex æquo par
  epoch croissant. Décision `S6-04`.
- **Vue centrée joueur (`R-CO-36`)** : en cours de semaine, le client demande via `LeaderboardService`
  un extrait `GetSortedAsync` autour du joueur (voisins ± k) plutôt que le classement entier — chaque
  joueur reçoit **son** score et ses points. `R-CO-69` : ce panneau reste **masqué** tant que le
  joueur n'a pas fait sa 1ʳᵉ tentative sur la carte (`perMapCategory[key] == 0` ⇒ panneau caché).

### 7.5 Escouade = record secondaire (`R-CO-63/67`)

La composition d'escouade est un **attribut de course** enregistré dans la télémétrie (`R-CO-35`),
**jamais** un classement cumulé (`R-CO-63`) ni un store dédié (`R-CO-67`). Un joueur change de
coéquipiers librement (`R-CO-34`) ; le classement `SQUAD` classe des **joueurs** (score de course
attribué à chaque éligible), pas des équipes.

---

## 8. Éligibilité & intégrité (§ 39)

### 8.1 Règles couvertes

| Règle | Contenu |
|---|---|
| `R-CO-64` | **Le score est un attribut de la course, pas du joueur.** Une course → un score, attribué à chaque **éligible** |
| `R-CO-37` | Éligible si : présent à l'entrée · présent ≥ **70 %** `[À CALIBRER]` de la durée · état serveur final complet · aucun signal d'exploitation |
| `R-CO-38` | La contribution n'est **jamais** évaluée par kills / trésors portés / dégâts |
| `R-CO-39` | Une déconnexion n'est **pas** une faute |
| `R-CO-65` | Un joueur déconnecté **au-delà** du seuil de présence reste éligible |
| `R-CO-40` | Un free-rider occasionnel est un coût accepté |
| `R-CO-42` | Score calculé et soumis **exclusivement par le serveur** |
| `R-CO-47` | Les scores `FREE` n'alimentent **jamais** un classement |

### 8.2 `EligibilityService`

```lua
-- src/server/Competition/EligibilityService.luau  (R-CO-37/64/65)
export type Presence = { joinedAtEpoch: number, presentSeconds: number, wasPresentAtEntry: boolean }
function EligibilityService.isEligible(p: Presence, runDurationSec: number, k): boolean
  -- présent à l'entrée ET presentSeconds / runDurationSec >= PRESENCE_MIN_RATIO (0.70 [À CALIBRER])
  -- ET état final complet ET aucun signal d'exploitation
```

- **Présence, pas contribution** (`R-CO-38/64`) : l'éligibilité mesure uniquement le **temps de
  présence** et l'entrée. On ne compte **jamais** kills, trésors portés ni dégâts. `presentSeconds`
  est accumulé serveur pendant la partie (Spec 3 fournit les timestamps de connexion/déconnexion).
- **Déconnexion (`R-CO-39/65`)** : une déconnexion produit deux effets **déjà** couverts — le joueur
  n'est pas extrait (donc son butin porté ne compte pas) et son `presentSeconds` cesse de croître. Un
  joueur déconnecté **au-delà** du seuil de 70 % **reste éligible** (`R-CO-65`) et reçoit le score de
  la course. Aucune pénalité additionnelle (`R-CO-39`).
- `PRESENCE_MIN_RATIO = 0.70 [À CALIBRER]` dans `Declarations/CompetitionConstants.luau`.

### 8.3 Attribution & signalements

- **Attribution (`R-CO-64`)** : à la fin de course, `ScoreService.compute` produit **un** score. Pour
  chaque joueur `p` avec `isEligible(p) == true`, on écrit ce score dans le classement `(mapId,
  version, catégorie)` — vue centrée joueur (`R-CO-36`).
- **`R-CO-47`** : si `mode == FREE`, aucune écriture de classement, jamais. Gate dur dans
  `LeaderboardService.submit`.
- **Signalements (`R-CO-44`)** : durée sous plancher physique → `flagged`. **Score rejeté par le
  majorant (`R-CO-23`)** → rejet dur + signalement. `R-CO-45` : la télémétrie des **20 meilleures
  courses** par `(carte, catégorie)` est conservée jusqu'à l'archivage (§ 10) pour audit humain.
- **`R-CO-46`** : `LeaderboardService.invalidate(runId)` retire un score publié et déclenche un
  **recalcul** du classement concerné (relecture `OrderedDataStore` + réémission des points à la
  prochaine clôture, ou immédiate si hors fenêtre de gel).

---

## 9. Frontière économique (§ 40)

Verrouillée **avant** que l'économie n'existe (`R-CO-66`, « impossible à rétablir après coup »).

| Règle | Traduction d'exécution |
|---|---|
| `R-CO-51` | Toutes les récompenses sont **cosmétiques ou honorifiques** — jamais un effet de gameplay |
| `R-CO-52` | **Aucun achat n'influence un score officiel** |
| `R-CO-66` | Aucun achat / monnaie / pub ne DOIT : modifier score ou classement · accorder/recharger une tentative · franchir une arête non traversable · contourner mécanisme/verrou/puzzle · révéler une info non gratuite · modifier une capacité de déplacement/portage/survie/endurance |
| `R-CO-53` | Un bonus n'est admissible en `RANKED` que s'il est appliqué **à l'identique et automatiquement** à tous les participants |

**Exécution.** Cette frontière est un **invariant d'architecture**, pas une fonctionnalité :

- `ScoreService`, `AttemptService`, `IntegrityGuard`, `LeaderboardService` n'exposent **aucune** API
  prenant en entrée un identifiant d'achat, de produit développeur, de gamepass ou de récompense
  publicitaire. Il n'existe donc **aucun chemin de code** par lequel un achat pourrait toucher un
  score, un classement ou une tentative.
- Le seul store lié à la récompense est `meta_progression` (§ 10.2), réservé à Spec 7, cosmétique par
  définition. Ce spec n'y écrit rien qui alimente le score.
- Test négatif (§ 12) : vérifier qu'aucune signature publique de ces services n'accepte de paramètre
  d'achat, et que `LeaderboardService.submit` refuse toute source non issue de `ScoreService`.
  Décision `S6-05`.

---

## 10. Persistance / DataStores (§ 40, § 40.1)

### 10.1 Principes

| Règle | Contenu |
|---|---|
| `R-CO-48` | Clôture **ordonnée** (§ 10.5) |
| `R-CO-49` | Fenêtre de **gel** de quelques minutes entre fermeture et verrouillage |
| `R-CO-55` | Écritures de classement **uniquement en fin de course** |
| `R-CO-56` | Toute écriture **idempotente**, porteuse d'un `runId` unique |
| `R-CO-57` | Un snapshot de version est **immuable une fois écrit**, chargé **une fois** au démarrage serveur |
| `R-CO-71` | Classements archivés conservés **12 semaines** `[À CALIBRER]` (fenêtre glissante) ; cartes indéfiniment |

### 10.2 Volumétrie — ~25 stores (§ 40.1)

```
10 cartes × 2 catégories   = 20  OrderedDataStore   "rank:{mapId}:{version}:{SOLO|SQUAD}"
+ 2 classements généraux   =  2  OrderedDataStore   "weekly:{SOLO|SQUAD}:{weekId}"
+ historiques joueur       =  1  DataStore          "player_history"
+ bibliothèque de cartes   =  1  DataStore          "map_library"  (snapshots versionnés)
+ progression méta          =  1  DataStore          "meta_progression"  (Spec 7, réservé)
────────────────────────────────────
Total actif                ≈ 25 stores
```

**Stores de contrôle (hors décompte des ~25, mais nécessaires à l'exécution).** Le doc chiffre les
stores de **données de compétition** ; l'implémentation ajoute deux petits stores techniques,
signalés ici pour transparence et dimensionnés dans les spikes T-07/T-08 :

- `control:rotation` (DataStore) — `RotationRecord` courant + `weeklyCap` (`R-CO-70`).
- `control:runledger` (DataStore) — garde d'idempotence par `runId` (§ 10.4) et verrou d'élection du
  serveur de clôture (§ 10.6). Peut être fusionné avec `player_history` si T-07 montre un budget
  serré. Décision `S6-06`.

### 10.3 Schémas de valeurs

**`OrderedDataStore` de carte** `rank:{mapId}:{version}:{cat}` (trie sur entier) :
```
clé   = tostring(userId)
valeur= meilleurScoreValide (entier ≥ 1, R-GD-47)   -- R-CO-11 : seul le meilleur conservé
```
Le détail de la course (horodatage de départage, runId, durée) ne tient pas dans un
`OrderedDataStore` (valeur = entier seul) : il vit dans le **ledger joueur**.

**`OrderedDataStore` général** `weekly:{cat}:{weekId}` :
```
clé   = tostring(userId)
valeur= scoreHebdo (entier, 0..weeklyCap)   -- écrit à la clôture (§ 10.5)
```

**`player_history`** (DataStore standard), clé = `userId` :
```lua
export type PlayerHistory = {
  attempts: { [WeekId]: AttemptLedger },          -- §4.2, purgé au-delà de la fenêtre
  runs: { [WeekId]: { [MapCatKey]: RunRecord } }, -- meilleur score par carte/cat + métadonnées
  weeklyPoints: { [WeekId]: { SOLO: number, SQUAD: number } },  -- figé à la clôture
  champions: { ChampionTitle },                   -- honorifique (R-CO-27), conservé
}
export type RunRecord = {                          -- R-CO-35 (télémétrie de tentative)
  runId: string, mapId: string, version: string, generatorVersion: string,
  category: "SOLO" | "SQUAD", score: number, durationSec: number,
  submittedAtEpoch: number, participants: { number }, notableEvents: { string }, flagged: boolean,
}
```

**`map_library`** (DataStore), clé = `{mapId}:{version}` :
```
valeur = snapshot immuable (R-CO-07/57) : graphe, modules placés, mécanismes, verrous,
         emplacements pièges/ennemis/butin + métadonnées R-AT-17
         (maxExtractableValue, generatorVersion, schemaVersion, rapport de validation…)
```
Écrit **une fois** par Spec 4 (publication). Ce spec le **lit une fois au démarrage** du serveur
(`R-CO-57`) et le met en cache mémoire. **Aucune écriture** de ce spec dans `map_library`.

### 10.4 Idempotence (`R-CO-56`)

Toute écriture porte un `runId` unique et passe par `UpdateAsync` (jamais `SetAsync`) avec garde :

- **Classement de carte** : `UpdateAsync` — n'écrase que si `nouveauScore > ancien` (`R-CO-11`) **et**
  si le `runId` n'a pas déjà été appliqué (garde dans `control:runledger` / `RunRecord`). Rejouer la
  même course ne change rien → **idempotent** par construction (max monotone + garde runId).
- **Consommation de tentative** : `attemptTxId` (§ 4.2), garde dans le ledger.
- **Remboursement** : `refundTxId` (§ 4.3).
- **Points hebdo** : écrits une seule fois à la clôture (§ 10.5), gardés par `weekId` + drapeau
  `closuredone`.

Un `runId` déjà présent ⇒ l'opération est un **no-op** qui renvoie succès (idempotence stricte).

### 10.5 Clôture ordonnée (`R-CO-48/49`)

Exécutée par le **serveur de clôture** élu (§ 10.6) à `nextRotationEpoch`, dans cet ordre **exact** :

```
1. Fermeture des soumissions       -- plus aucune écriture de classement acceptée (weekId figé)
2. Fenêtre de GEL (R-CO-49)        -- FREEZE_MINUTES [À CALIBRER], draine les courses en vol
3. Invalidations en attente        -- application des R-CO-46 (retraits de scores)
4. Recalcul                        -- rangs par (map,cat), départage horodatage (R-CO-20),
                                      points via PointsScale, Σ → scoreHebdo (R-CO-31, weeklyCap)
5. Verrouillage                    -- weekly:{cat}:{weekId} écrit (idempotent), snapshot du classement figé
6. Récompenses                     -- cosmétiques/honorifiques (R-CO-51), attribution des titres
7. Enregistrement des champions    -- 1er de chaque (map,cat) → ChampionTitle (R-CO-27), player_history
8. Archivage                       -- classements gelés déplacés en archive (fenêtre 12 sem., R-CO-71)
9. Nouvelle rotation               -- RotationRecord suivant publié (R-CO-78 : mêler neuf/ancien)
```

**Points d'exécution :**
- Entre l'étape 1 et l'étape 5 s'étend la **fenêtre de gel** (`R-CO-49`) : les serveurs de partie
  refusent toute nouvelle soumission `RANKED` pour la semaine close, mais les courses en cours de
  drain peuvent finir (dans la fenêtre). Après la fenêtre, verrouillage dur.
- Chaque étape est **idempotente** et re-jouable : si le serveur de clôture tombe en cours, un autre
  reprend depuis la dernière étape marquée `done` dans `control:runledger` (`R-CO-56`).
- **Purge (`R-CO-71`)** : à l'archivage, les classements de plus de **12 semaines** `[À CALIBRER]`
  sont supprimés (fenêtre glissante). Les **cartes** (`map_library`) ne sont **jamais** purgées
  (`R-CO-71`, `R-CO-50` : le travail de génération n'est jamais jeté).

### 10.6 Élection du serveur de clôture

Roblox exécute plusieurs serveurs concurrents ; un seul doit clôturer. Verrou coopératif via
`UpdateAsync` sur `control:runledger` clé `closure:{weekId}` : le premier serveur à poser le verrou
(avec TTL / heartbeat) exécute la séquence § 10.5 ; les autres constatent le verrou et s'abstiennent.
Le verrou est idempotent et expirable (si le titulaire meurt, un autre reprend). Décision `S6-07`.

---

## 11. Structure interne du code

```
src/shared/Declarations/
├── ScoreConstants.luau         # §5.1 (déjà prévu Spec 0) — VAL_SECRET, COEFF_TEMPS, …, BONUS_TEMPS_CAP_RATIO
├── PointsScale.luau            # §7.2 — table fixe 1..10 + coefficients (100, 660, 1.6)
├── CompetitionConstants.luau   # pool=30, plafond=3, PRESENCE_MIN_RATIO=0.70, FREEZE_MINUTES, ARCHIVE_WEEKS=12
└── RefundPolicy.luau           # §4.3 — listes fermées REFUNDABLE / NON_REFUNDABLE

src/shared/Types/
└── Competition.luau            # WeekId, MapRef, RunOutcome, RunRecord, AttemptLedger, PlayerHistory, RotationRecord

src/server/Competition/
├── CycleClock.luau             # §3.2 — UTC strict (pur, injecte nowEpoch)
├── RotationService.luau        # §3 — RotationRecord, retireMap, weeklyCap
├── AttemptService.luau         # §4 — pool, consommation, remboursements
├── ScoreService.luau           # §5 — formule pure
├── IntegrityGuard.luau         # §6, §8.3 — majorant, plancher physique, signalements
├── EligibilityService.luau     # §8 — présence 70 %, attribution
├── PointsEngine.luau           # §7.2/7.3 — pointsForRank, scoreHebdo (pur)
├── LeaderboardService.luau     # §7.4 — OrderedDataStore, vue centrée joueur, invalidate
├── PersistenceGateway.luau     # §10.3/10.4 — accès DataStore, UpdateAsync idempotents
└── ClosureService.luau         # §10.5/10.6 — séquence ordonnée, verrou, purge 12 sem.

src/client/Competition/
├── CycleDisplay.luau           # §3 — conversion UTC→local pour AFFICHAGE seul (R-CO-73)
└── LeaderboardPanel.luau       # §7.4 — panneau centré joueur, masqué avant 1ʳᵉ tentative (R-CO-69)

tests/competition/              # §12 — specs jest-lua, exécutées par Lune
```

**Frontières.** `ScoreService`, `PointsEngine`, `CycleClock`, `IntegrityGuard` sont **purs**
(testables sans Studio ni DataStore). Tout accès DataStore passe par `PersistenceGateway` (couture
unique, mockable). Le client ne fait **jamais** autorité (P5, `R-CO-42`) : il n'affiche que ce que le
serveur envoie et ne convertit l'UTC que pour l'affichage (`R-CO-73`).

---

## 12. Plan de tests

Tout en jest-lua exécuté par Lune (doctrine Spec 0, § 10). Chaque service pur a ses tests unitaires ;
la persistance est testée via un **`PersistenceGateway` mock** en mémoire imitant `DataStore` /
`OrderedDataStore` (y compris le comportement `UpdateAsync`).

### 12.1 Score & majorant
- **Formule** (`R-GD-07`) : cas nominal, victoire parfaite (×1,25), héroïque (+6 000), défaite (butin
  déposé compte, `R-GD-46`), score ≤ 0 → non classé (`R-GD-47`).
- **Plafond de temps** (`R-GD-61`) : le bonus de temps est écrêté à 10 % ; test que le dépassement
  est bien tronqué et signalé.
- **Absence de termes interdits** : test négatif prouvant qu'aucun bonus de difficulté (`R-CO-18`) ni
  malus de kit (`R-CO-19`) n'entre dans le calcul.
- **Rejet par majorant** (`R-CO-23`) : score = majorant + bonus max → accepté ; +1 → **rejeté**.
  Score gonflé (butin injecté) → rejeté. Course sous plancher physique → **signalée** (`R-CO-44`).

### 12.2 Barème simulé (`R-CO-62`) — **bloquant verrouillage**
- `pointsForRank` : rangs 1, 5, 10, 11, N, `N = 11` (raccord continu = 760).
- **Simulation sur 20 / 100 / 1 000 / 10 000 joueurs** : distributions de scores plausibles,
  vérifier que le barème produit un gradient continu (aucun plateau massif à 100), que le plafond
  hebdo (10 000, ou 9 000 après retrait `R-CO-70`) et le plancher (1 000) sont respectés. Ce test
  matérialise l'exigence `R-CO-62` et alimente la décision de verrouillage humaine.

### 12.3 Tentatives & remboursements
- Consommation au **début `EXPEDITION`** seulement (`R-CO-60`), simultanée en escouade (`R-CO-61`).
- Plafond 3 par `(carte, cat)` et pool 30 (`R-CO-10`).
- Gate `RANKED` refusé sans tentative, `FREE` autorisé (`R-CO-76`).
- Remboursement : chaque motif de `REFUNDABLE` crédite une fois ; chaque motif `NON_REFUNDABLE` est
  rejeté (`R-CO-74/75`). Double appel → **idempotent** (pas de double crédit).

### 12.4 Idempotence (`R-CO-56`)
- Rejouer une soumission (même `runId`) → aucun changement de classement ni de points.
- Rejouer la consommation d'une tentative → pas de double décompte.
- Rejouer une étape de clôture → reprise sans double écriture.

### 12.5 Cycle & conversion UTC (`R-CO-72/73`)
- `CycleClock` : pour une série d'epochs de test (dont changements de mois, années bissextiles,
  passage dimanche→lundi), `rotationStartEpoch` tombe **toujours** un lundi 08:00 UTC ;
  indépendance totale au fuseau de la machine (test exécuté avec `TZ` fictif ⇒ résultat identique).
- Bascule : `weekId` change exactement à `nextRotationEpoch` ; fenêtre de gel appliquée (`R-CO-49`).

### 12.6 Clôture & classements
- Séquence `R-CO-48` dans l'ordre ; départage horodatage (`R-CO-20`) à score égal.
- Retrait de carte (`R-CO-09`) → classement annulé, `weeklyCap` = 9 000 (`R-CO-70`).
- Purge à 12 semaines (`R-CO-71`) ; `map_library` jamais purgé.
- `FREE` ne soumet jamais (`R-CO-47`) ; vue centrée joueur masquée avant 1ʳᵉ tentative (`R-CO-69`).

### 12.7 Frontière économique (`R-CO-66`)
- Test négatif : aucune signature publique des services ne prend un paramètre d'achat ;
  `LeaderboardService.submit` refuse toute source hors `ScoreService`.

**CI.** Intégré à `tools/ci.luau` (Spec 0, § 10) : `selene` → `stylua --check` → tests jest-lua. Le
bloc est « fini » quand la suite est verte, majorant simulé inclus.

---

## 13. Ordre de construction interne

1. **Declarations** : `ScoreConstants`, `PointsScale`, `CompetitionConstants`, `RefundPolicy` + types
   `Competition.luau`. (Aucune dépendance ; data pur.)
2. **`CycleClock`** (pur, UTC) — verrouille le socle temporel de tout le reste.
3. **`ScoreService`** (pur) + tests formule/plafond de temps.
4. **`IntegrityGuard`** (pur) — majorant + plancher physique, s'appuie sur le snapshot lu.
5. **`PointsEngine`** (pur) + **simulation 20/100/1000/10000** (`R-CO-62`, bloquant).
6. **`PersistenceGateway`** + mock DataStore/OrderedDataStore en mémoire.
7. **`AttemptService`** (dépend du gateway) — consommation, remboursements, idempotence.
8. **`EligibilityService`** — présence, attribution.
9. **`LeaderboardService`** — écritures de fin de course, vue centrée joueur, invalidate.
10. **`RotationService`** — RotationRecord, retrait, `weeklyCap`.
11. **`ClosureService`** — séquence ordonnée, verrou d'élection, purge (dépend de tout le reste).
12. **Client** : `CycleDisplay`, `LeaderboardPanel` (présentation seule).

Les purs (1-5) sont livrables et prouvés **sans Studio ni DataStore**. La couche persistance (6-11) se
prouve contre le mock ; l'intégration DataStore réelle relève du test Studio et des spikes T-07/T-08.

---

## 14. Dépendances & spikes

| Dépendance | Nature | Impact sur ce spec |
|---|---|---|
| **Spec 0** | Toolchain, `Declarations/`, autorité serveur, jest-lua | Socle ; hérité intégralement |
| **Spec 3** (`MVP-1`) | `RunOutcome`, phases, `EXPEDITION` start, résultats | **Entrée** de `ScoreService` et point de consommation des tentatives |
| **Spec 4** (`MVP-2`) | Snapshot immuable, `maxExtractableValue`, métadonnées `R-AT-17` | **Entrée** de `IntegrityGuard` et `map_library` (lecture seule) |
| **`T-07`** | **Taille sérialisée d'un snapshot vs limites DataStore** — *bloquant bibliothèque* | Détermine si un snapshot tient dans une clé `map_library` ou doit être fragmenté ; conditionne `PersistenceGateway.loadSnapshot` |
| **`T-08`** | **Budgets de requêtes `OrderedDataStore` aux heures de pointe** — *bloquant compétition* | Détermine la cadence d'écriture de fin de course (`R-CO-55`) et de lecture centrée joueur ; conditionne le débit de `LeaderboardService` et de la clôture |
| **`R-CO-62`** | Simulation du barème (20/100/1000/10000) | Réalisée en § 12.2 ; **bloque le verrouillage** du barème |
| **`Q-16`** | Question ouverte Partie V (`Annexe H.2`) | À lever avant verrouillage définitif de la Partie V |

> **Annexe H.2** : la Partie V est *stabilisée* mais en attente de `T-07`, `T-08`, `R-CO-62`, `Q-16`.
> Ce spec est donc **exécutable** (les services purs et le mock ne dépendent d'aucun spike), mais son
> **intégration DataStore de production** attend `T-07`/`T-08`. Les valeurs `[À CALIBRER]` (pool 30,
> présence 70 %, `FREEZE_MINUTES`, 12 semaines) restent dans `Declarations`, ajustables sans toucher
> à la logique.

---

## 15. Décisions de ce spec

| ID | Décision | Justification |
|---|---|---|
| `S6-01` | `FREE` et `RANKED` partagent `ScoreService` + `IntegrityGuard` ; le mode ne conditionne que la **destination** (classement ou néant) | Garantit `R-CO-17` (formule unique) par construction ; deux chemins de score divergeraient |
| `S6-02` | Aucune API ne crédite le pool de tentatives hors `refund` (liste fermée) et remise à zéro hebdo | Rend `R-CO-13` (jamais achetable) et `R-CO-66` vrais par absence de chemin de code |
| `S6-03` | `pointsForRank` retourne un entier via `math.round` du barème continu | `OrderedDataStore` et sommes hebdo en entiers ; barème reste continu (`R-CO-30`) |
| `S6-04` | Départage `R-CO-20` (horodatage) appliqué au **calcul des rangs à la clôture**, pas dans l'`OrderedDataStore` | Un `OrderedDataStore` ne trie que sur un entier ; l'epoch vit dans le ledger joueur |
| `S6-05` | Aucun service de compétition n'accepte de paramètre d'achat/gamepass/pub ; `submit` n'accepte que la sortie de `ScoreService` | Verrouille la frontière économique `R-CO-66` avant l'existence de l'économie |
| `S6-06` | Deux stores de contrôle (`control:rotation`, `control:runledger`) en sus des ~25 ; `runledger` fusionnable avec `player_history` si T-07 l'exige | Idempotence et élection du serveur de clôture nécessitent un état partagé ; transparence sur la volumétrie |
| `S6-07` | Serveur de clôture élu par verrou `UpdateAsync` expirable sur `control:runledger` | Roblox exécute N serveurs ; un seul doit clôturer, avec reprise si le titulaire meurt |
| `S6-08` | Toute écriture DataStore passe par `PersistenceGateway` (couture unique) et `UpdateAsync` (jamais `SetAsync`) | Idempotence `R-CO-56` centralisée et mockable ; tests hors Studio |

---

## 16. Critères de sortie

Le plan de ce bloc est « fini » quand, sur une machine vierge (après le plan de fondations, Spec 0) :

1. `lune run tools/ci` est **vert** : `selene` + `stylua --check` + toute la suite `tests/competition`.
2. **Modules purs prouvés sans Studio** : `ScoreService`, `PointsEngine`, `CycleClock`,
   `IntegrityGuard` ont chacun ≥ 1 test positif et ≥ 1 test négatif (doctrine `VC-54` étendue).
3. **Formule** (`R-GD-07`) : les quatre résultats de partie et le plafond de temps (`R-GD-61`) sont
   couverts et verts.
4. **Rejet par majorant** (`R-CO-23`) : score au plafond accepté, plafond +1 rejeté ; course sous
   plancher physique signalée (`R-CO-44`).
5. **Barème simulé** (`R-CO-62`) : la simulation 20/100/1 000/10 000 joueurs tourne et produit un
   rapport de distribution exploitable pour le verrouillage humain ; continuité au rang 11 vérifiée.
6. **Tentatives** : consommation au bon point (`R-CO-60`), simultanéité escouade (`R-CO-61`), plafonds
   (`R-CO-10`), gate `RANKED`/`FREE` (`R-CO-76`), remboursements liste fermée idempotents (`R-CO-74/75`).
7. **Idempotence** (`R-CO-56`) : rejeu de soumission, de consommation et d'étape de clôture prouvés
   sans effet double.
8. **Cycle UTC** (`R-CO-72/73`) : la bascule tombe toujours lundi 08:00 UTC, indépendante du fuseau
   machine ; conversion locale confinée au client.
9. **Clôture ordonnée** (`R-CO-48/49`) : séquence dans l'ordre, fenêtre de gel, purge 12 semaines
   (`R-CO-71`), retrait de carte → `weeklyCap` 9 000 (`R-CO-70`) — tous verts contre le mock.
10. **Frontière économique** (`R-CO-66`) : test négatif prouvant l'absence de chemin d'achat vers
    score/classement/tentative.
11. Toutes les valeurs `[À CALIBRER]` vivent dans `Declarations/`, aucune valeur normative en dur dans
    un service.

> L'intégration **DataStore de production** (limites de taille, budgets aux heures de pointe) reste
> conditionnée par les spikes **T-07** et **T-08** et se valide en Studio ; elle ne fait pas partie des
> critères prouvables hors ligne ci-dessus, conformément à l'état *stabilisé* de la Partie V
> (`Annexe H.2`).
