# Bibliothèque & Compétition — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans pour exécuter ce plan tâche par tâche.
> **Niveau :** découpage de tâches. Le **code au niveau étape** (test littéral + impl) s'écrit **au
> moment d'exécuter chaque tâche**, contre les API réelles de Spec 3 (`RunOutcome`) et Spec 4
> (snapshot, `maxExtractableValue`), jamais devinées. Chaque tâche déclare ce qu'elle consomme,
> produit, teste, commit et son critère de sortie.

**Goal :** transformer les règles `R-CO-xx` / `R-GD-xx` de la Partie V (Spec 6) en services serveur et
schémas de persistance exécutables : modes `FREE`/`RANKED`, tentatives, score serveur, majorant
anti-triche, barème de points, classements, cycle UTC, clôture ordonnée, frontière économique. Le bloc
est « fini » quand `lune run tools/ci` est vert, majorant simulé (`R-CO-62`) inclus (Spec 6 § 16).

**Architecture :** modules **purs** (`ScoreService`, `PointsEngine`, `CycleClock`, `IntegrityGuard`)
testables sans Studio ni DataStore ; tout accès DataStore passe par une **couture unique**
`PersistenceGateway` (mockable, `UpdateAsync` jamais `SetAsync`) ; autorité serveur intégrale (P5,
`R-CO-42`) ; le client n'affiche que ce que le serveur envoie et ne convertit l'UTC que pour
l'affichage (`R-CO-73`). Voir Spec 6 (`docs/superpowers/specs/2026-08-02-bibliotheque-competition-design.md`).

**Tech Stack :** Luau `--!strict`, rokit (rojo/lune/wally/stylua/selene/luau-lsp), jest-lua exécuté par
Lune. Hérité intégralement de Spec 0 / plan de fondations.

## Global Constraints

- **Autorité serveur** (`R-GD-08`, `R-CO-42`, `R-CO-64`) : le score est calculé et soumis
  **exclusivement** par le serveur, à partir de l'état final de course produit par Spec 3 ; **jamais**
  d'une valeur transmise par le client. Le client n'a aucune autorité (P5).
- **UTC strict** (`R-CO-72`, `R-CO-73`) : toute logique de cycle (fermeture, gel, publication,
  récompenses, décompte des tentatives) en epoch UTC (`os.time()` + arithmétique). **Interdit** :
  `os.date("*t")` sans argument (heure locale). La conversion locale est **confinée au client**, pour
  l'affichage seul, jamais renvoyée au serveur.
- **Idempotence `UpdateAsync`** (`R-CO-56`, `S6-08`) : toute écriture DataStore porte un identifiant
  unique (`runId`, `attemptTxId`, `refundTxId`, `weekId`) et passe par `PersistenceGateway` +
  `UpdateAsync` (jamais `SetAsync`). Rejouer une opération est un **no-op** qui renvoie succès.
- **Frontière économique inviolable par absence de chemin de code** (`R-CO-66`, `S6-02`, `S6-05`) :
  aucune signature publique d'un service de compétition n'accepte de paramètre d'achat / produit
  développeur / gamepass / récompense publicitaire. Le pool de tentatives n'est crédité **que** par
  `refund` (liste fermée) et la remise à zéro hebdomadaire.
- **Data-driven** (`R-EN-16`, `VC-26`) : toute valeur normative et tout `[À CALIBRER]` vit dans
  `Declarations/` ; aucune constante en dur dans un service.
- **`FREE` et `RANKED` partagent le score** (`S6-01`, `R-CO-17`) : même `ScoreService` + même
  `IntegrityGuard` ; le mode ne conditionne que la **destination** du résultat (classement pour
  `RANKED`, néant pour `FREE`) — pas de second chemin de score qui divergerait.
- **Modules purs prouvés hors Studio** ; l'intégration DataStore **de production** (taille snapshot,
  budgets heures de pointe) attend les spikes **T-07** / **T-08** et se valide en Studio — hors des
  critères prouvables hors ligne de ce plan.
- **TDD + commits fréquents** : chaque tâche = test qui échoue → impl minimale → test vert → commit.
- **CI verte** = `lune run tools/ci` (selene → stylua --check → jest-lua) avant de clore le bloc.
- **Traçabilité** : chaque module cite en en-tête les identifiants qu'il implémente (`P8`).

## File Structure

```
src/shared/Declarations/
├── ScoreConstants.luau         # VAL_SECRET, COEFF_TEMPS, MALUS_MORT/PIEGE, BONUS_*, BONUS_TEMPS_CAP_RATIO
├── PointsScale.luau            # table fixe rangs 1..10 + coefficients continus (100, 660, 1.6)
├── CompetitionConstants.luau   # pool=30, plafond=3, PRESENCE_MIN_RATIO=0.70, FREEZE_MINUTES, ARCHIVE_WEEKS=12
└── RefundPolicy.luau           # listes fermées REFUNDABLE / NON_REFUNDABLE

src/shared/Types/
└── Competition.luau            # WeekId, MapRef, RunOutcome, RunRecord, AttemptLedger, PlayerHistory, RotationRecord

src/server/Competition/
├── CycleClock.luau             # UTC strict (pur, injecte nowEpoch)
├── RotationService.luau        # RotationRecord, retireMap, weeklyCap
├── AttemptService.luau         # pool, consommation, remboursements
├── ScoreService.luau           # formule pure
├── IntegrityGuard.luau         # majorant, plancher physique, signalements
├── EligibilityService.luau     # présence 70 %, attribution
├── PointsEngine.luau           # pointsForRank, scoreHebdo (pur)
├── LeaderboardService.luau     # OrderedDataStore, vue centrée joueur, invalidate
├── PersistenceGateway.luau     # accès DataStore, UpdateAsync idempotents
└── ClosureService.luau         # séquence ordonnée, verrou, purge 12 sem.

src/client/Competition/
├── CycleDisplay.luau           # conversion UTC→local pour AFFICHAGE seul (R-CO-73)
└── LeaderboardPanel.luau       # panneau centré joueur, masqué avant 1re tentative (R-CO-69)

tests/competition/              # specs jest-lua, exécutées par Lune
```

**Frontières.** `ScoreService`, `PointsEngine`, `CycleClock`, `IntegrityGuard` sont **purs** (aucun
accès DataStore/Instance). Toute persistance passe par `PersistenceGateway`, mocké en mémoire dans les
tests (imite `DataStore` / `OrderedDataStore`, y compris `UpdateAsync`).

---

### Task 1 : Declarations + types de compétition

**Files :** Create `src/shared/Declarations/ScoreConstants.luau`,
`src/shared/Declarations/PointsScale.luau`, `src/shared/Declarations/CompetitionConstants.luau`,
`src/shared/Declarations/RefundPolicy.luau`, `src/shared/Types/Competition.luau` ;
Create `tests/competition/Declarations.spec.luau`

**Interfaces :**
- Consomme : rien (data pur, aucune dépendance — étape 1 du § 13).
- Produit : les constantes de score (§ 5.1 : `VAL_SECRET`, `COEFF_TEMPS`, `MALUS_MORT`, `MALUS_PIEGE`,
  `BONUS_PARFAIT`, `BONUS_HEROIQUE`, `BONUS_TEMPS_CAP_RATIO`), le barème (§ 7.2 : table fixe 1..10 +
  `{ base = 100, span = 660, exposant = 1.6 }`), les constantes de compétition (`POOL_TOTAL = 30`,
  `PER_MAP_CATEGORY_CAP = 3`, `PRESENCE_MIN_RATIO = 0.70`, `FREEZE_MINUTES`, `ARCHIVE_WEEKS = 12`), les
  listes fermées `REFUNDABLE` / `NON_REFUNDABLE` (§ 4.3), et les types partagés `WeekId`, `MapRef`,
  `RunOutcome`, `RunRecord`, `AttemptLedger`, `PlayerHistory`, `RotationRecord`, `MapCatKey`,
  `Presence`, `ChampionTitle` (§ 5.2, § 10.3).

**Cibles de test :**
- Toutes les valeurs `[À CALIBRER]` sont présentes et typées (pool 30, plafond 3, présence 0.70,
  `ARCHIVE_WEEKS` 12) — verrouille « aucune valeur normative en dur dans un service » (§ 16.11).
- `RefundPolicy` : `REFUNDABLE` et `NON_REFUNDABLE` sont disjoints ; chaque motif attendu du spec est
  présent (`SERVER_CRASH`, `MAP_LOAD_FAILURE`, `ROBLOX_SESSION_CLOSE`, `OFFICIAL_INVALIDATION` côté
  remboursable ; `VOLUNTARY_DISCONNECT`, `QUICK_DEATH`, `BAD_SQUAD_COMP`, `MAP_TOO_HARD`,
  `ABANDON_AFTER_START` côté non remboursable).
- `PointsScale` : la table fixe expose exactement 10 entrées, `1er = 1000` … `10e = 760`.

**Points de commit :** un commit `feat(competition): Declarations (score, barème, compétition, refund) + types`.

**Critère de sortie :** `selene src/shared/Declarations src/shared/Types` propre ; les specs de la
tâche vertes ; aucune valeur normative n'apparaîtra ensuite ailleurs que dans ces fichiers.

---

### Task 2 : CycleClock — horloge UTC stricte (pur)

**Files :** Create `src/server/Competition/CycleClock.luau` ; Create `tests/competition/CycleClock.spec.luau`

**Interfaces :**
- Consomme : `nowEpoch: number` **injecté** (`os.time()` en prod, valeur fixe en test) ; `WeekId` (Task 1).
- Produit : `rotationStartEpoch(epoch)`, `nextRotationEpoch(epoch)`, `weekId(epoch)`,
  `freezeWindowStart(epoch)` (§ 3.2). `weekId` est la **clé de partitionnement temporel** de tous les
  stores hebdomadaires. Module **pur** : ne dépend que de l'epoch injecté, aucun accès `game`/DataStore.

**Cibles de test (§ 12.5) :**
- Ancrage `R-CO-06` : pour une série d'epochs (dont changements de mois, années bissextiles, passage
  dimanche→lundi), `rotationStartEpoch` tombe **toujours** un lundi 08:00 UTC (`28800` s après minuit
  UTC, jour ISO 1).
- **Indépendance au fuseau** (`R-CO-72`) : test exécuté avec `TZ` fictif ⇒ résultat identique ;
  interdiction implicite de `os.date` local (le module ne le référence pas — vérifié par selene +
  revue).
- Bascule : `weekId` change **exactement** à `nextRotationEpoch` ; `freezeWindowStart` = clôture −
  fenêtre de gel dérivée de `FREEZE_MINUTES`.

**Points de commit :** un commit `feat(competition): CycleClock UTC strict (pur)`.

**Critère de sortie :** § 16.8 — la bascule tombe toujours lundi 08:00 UTC, indépendante du fuseau
machine ; ≥ 1 test positif et ≥ 1 test négatif (doctrine `VC-54`).

---

### Task 3 : ScoreService — formule pure

**Files :** Create `src/server/Competition/ScoreService.luau` ; Create `tests/competition/ScoreService.spec.luau`

**Interfaces :**
- Consomme : `RunOutcome` **produit par Spec 3** (état serveur final autoritaire : `securedLootValue`,
  `securedRelicBonus`, `secretsFound`, `timeRemainingSec`, `result`, `coopBonus`, `deaths`,
  `trapsTriggered`) + `ScoreConstants` (Task 1). **Jamais** de valeur venant du client.
- Produit : `ScoreService.compute(outcome, k) -> number` (§ 5.2). Fonction **pure** (mêmes entrées →
  même score, bit pour bit), partagée par `FREE` et `RANKED` (`S6-01`, `R-CO-17`).

**Cibles de test (§ 12.1) :**
- Formule nominale (`R-GD-07`) ; victoire `PERFECT` ×`BONUS_PARFAIT` ; `HEROIC` +`BONUS_HEROIQUE` ;
  `DEFEAT` sans bonus de temps/survie/résultat mais **butin déjà sécurisé compté** (`R-GD-46`).
- Plafond de temps (`R-GD-61`) : `timeRemainingSec × COEFF_TEMPS` écrêté à `BONUS_TEMPS_CAP_RATIO` ;
  test que le dépassement est tronqué **avant** somme finale et que le fait est exposé en télémétrie.
- Score ≤ 0 → non classé, points = 0 (`R-GD-47`, `R-CO-30`).
- **Test négatif d'absence de termes interdits** : aucun bonus de difficulté (`R-CO-18`) ni malus de
  kit de réanimation (`R-CO-19`) n'entre dans le calcul (ces champs n'existent pas dans `RunOutcome`).

**Points de commit :** un commit `feat(competition): ScoreService (formule pure, plafond temps)`.

**Critère de sortie :** § 16.2/16.3 — les quatre résultats de partie et le plafond de temps couverts
et verts ; module prouvé sans Studio ; ≥ 1 test positif et ≥ 1 négatif.

---

### Task 4 : IntegrityGuard — majorant + plancher physique (pur)

**Files :** Create `src/server/Competition/IntegrityGuard.luau` ; Create `tests/competition/IntegrityGuard.spec.luau`

**Interfaces :**
- Consomme : `snapshot` **chargé depuis Spec 4** (lit `maxExtractableValue`, `maxSecrets`, plancher
  physique parmi les métadonnées `R-AT-17`) + `ScoreConstants` (Task 1) + score issu de `ScoreService`
  (Task 3). **Ne calcule pas** `maxExtractableValue` (c'est l'atelier/Spec 4) ; il le **lit**.
- Produit : `maxAdmissibleScore(snapshot, k)` = `maxExtractableValue` + `maxSecrets × VAL_SECRET` +
  plafond de temps + bonus de résultat maximal (`PERFECT` appliqué au majorant, `HEROIC`
  +`BONUS_HEROIQUE`) + coopBonus maximal théorique, **aucun malus** ; `reject(score, snapshot, k)`
  (§ 6.2) ; `flagUnderPhysicalFloor(runDurationSec, snapshot)` → `flagged: boolean` (§ 6.2, § 8.3).
  Partagé par `FREE` et `RANKED` (`S6-01`).

**Cibles de test (§ 12.1) :**
- **Rejet par majorant** (`R-CO-23`) : score = majorant + bonus max → **accepté** ; +1 → **rejeté** ;
  score gonflé (butin injecté, temps négatif) → **rejeté** avant toute écriture DataStore.
- Course sous plancher physique (`R-CO-44`) → **signalée** (`flagged = true`), **pas** rejetée d'office.
- Le majorant est un plafond, pas une cible : un score légitime plausible passe largement.

**Points de commit :** un commit `feat(competition): IntegrityGuard (majorant, plancher physique)`.

**Critère de sortie :** § 16.4 — score au plafond accepté, plafond +1 rejeté, course sous plancher
signalée ; module pur prouvé sans Studio ; ≥ 1 test positif et ≥ 1 négatif.

---

### Task 5 : PointsEngine + simulation du barème (pur, `R-CO-62` bloquant)

**Files :** Create `src/server/Competition/PointsEngine.luau` ; Create
`tests/competition/PointsEngine.spec.luau`, `tests/competition/BaremeSimulation.spec.luau`

**Interfaces :**
- Consomme : `PointsScale` (Task 1) ; rangs et `N` fournis par le calcul de classement (Task 9/11).
- Produit : `pointsForRank(rank, N) -> number` (pur, entier via `math.round`, `S6-03`) ;
  `scoreHebdo(pointsParCarte, weeklyCap) -> number` (§ 7.3, Σ des points de classement, jamais de
  scores bruts `R-CO-28`).

**Cibles de test (§ 12.2) — bloquant verrouillage :**
- `pointsForRank` sur frontières : rangs 1, 5, 10, 11, `N`, `N = 11` ; **continuité au rang 11** :
  `pointsForRank(11, N) == 760` pour tout `N ≥ 11` (raccord exact, `p = 0 ⇒ 100 + 660`).
- Carte terminée mais mal classée ≥ 100 ; carte non tentée / sans butin sécurisé = 0.
- `scoreHebdo` : plafond **10 000** (10 × 1000) ; plancher participation complète **1 000** (10 × 100) ;
  `weeklyCap = 1000 × cartesActives` (**9 000** après retrait `R-CO-70`, sans redistribution).
- **Simulation `R-CO-62` (bloquant)** : distributions plausibles sur **20 / 100 / 1 000 / 10 000**
  joueurs ; vérifier gradient continu (aucun plateau massif à 100), plafond et plancher respectés ;
  produit un **rapport de distribution exploitable** pour la décision de verrouillage **humaine**.

**Points de commit :** commit `feat(competition): PointsEngine (barème continu)` puis
`test(competition): simulation barème 20/100/1000/10000 (R-CO-62)`.

**Critère de sortie :** § 16.5 — simulation qui tourne + rapport exploitable + continuité rang 11
vérifiée. Ce test **bloque** le verrouillage du barème (§ 14).

---

### Task 6 : PersistenceGateway + mock DataStore/OrderedDataStore en mémoire

**Files :** Create `src/server/Competition/PersistenceGateway.luau` ; Create
`tests/competition/support/PersistenceGatewayMock.luau`, `tests/competition/PersistenceGateway.spec.luau`

**Interfaces :**
- Consomme : `DataStoreService` réel en prod ; en test, le **mock en mémoire** injecté (couture unique,
  `S6-08`). Schémas § 10.3 : `rank:{mapId}:{version}:{cat}` et `weekly:{cat}:{weekId}`
  (OrderedDataStore, valeur = entier), `player_history`, `map_library` (lecture seule, `R-CO-57`),
  `control:rotation`, `control:runledger` (§ 10.2, `S6-06`).
- Produit : API d'accès idempotente — `updateBestScore`, `updateWeekly`, `readPlayerHistory` /
  `writePlayerHistory`, `loadSnapshot` (lecture unique + cache mémoire, `R-CO-57`), primitives de garde
  d'idempotence par identifiant unique, `getSortedAround` (vue centrée joueur). **Tout** via
  `UpdateAsync`, **jamais** `SetAsync` (`R-CO-56`, `S6-08`). Le mock imite `UpdateAsync`
  (lecture→transform→écrit) et `GetSortedAsync`.

**Cibles de test (§ 12.4) :**
- Le mock reproduit `UpdateAsync` (fonction de transformation, valeur précédente) et le tri
  `OrderedDataStore` sur entier + `GetSortedAsync` (pagination, voisins ± k).
- **Aucune API n'expose `SetAsync`** (test négatif de surface : `PersistenceGateway.SetAsync == nil`).
- Idempotence de base : réappliquer une écriture gardée par un identifiant déjà vu → no-op succès.
- `loadSnapshot` lit **une seule fois** puis sert le cache (`R-CO-57`) ; **aucune écriture** dans
  `map_library`.

**Points de commit :** commit `feat(competition): PersistenceGateway (couture DataStore, UpdateAsync)`
puis `test(competition): mock DataStore/OrderedDataStore en mémoire`.

**Critère de sortie :** mock prouvé fidèle à `UpdateAsync` + `GetSortedAsync` ; surface sans `SetAsync` ;
toutes les tâches suivantes se testent **contre le mock**, hors Studio (l'intégration prod attend T-07/T-08).

---

### Task 7 : AttemptService — pool, consommation, remboursements

**Files :** Create `src/server/Competition/AttemptService.luau` ; Create `tests/competition/AttemptService.spec.luau`

**Interfaces :**
- Consomme : `PersistenceGateway` mock (Task 6), `CompetitionConstants` + `RefundPolicy` (Task 1),
  `CycleClock.weekId` (Task 2), la transition **`EXPEDITION` start** émise par Spec 3.
- Produit : `canEnterRanked(player, mapRef, category) -> boolean` (gate `R-CO-76`),
  `onExpeditionStart(run)` (consommation atomique escouade, § 4.2), `refund(runId, reason)` (§ 4.3),
  `canConsume(p, mapRef, category)`. Compteur porté par le **ledger joueur hebdomadaire**, jamais côté
  client. **Aucune** API n'accepte de paramètre d'achat (`S6-02`, `R-CO-13`, `R-CO-66`).

**Cibles de test (§ 12.3) :**
- Consommation **au début `EXPEDITION`** seulement (`R-CO-60`), pas au lobby/chargement ; **simultanée
  en escouade** (`R-CO-61`) : « toutes ou aucune » — si un membre échoue le contrôle, aucune tentative
  consommée et la course ne démarre pas en `RANKED`.
- Plafonds : pool **30** et **3 par `(carte, catégorie)`** (`R-CO-10`).
- Gate `RANKED` **refusé** sans tentative (`poolConsumed >= poolTotal` ou `perMapCategory >= 3`),
  bascule `FREE` autorisée (`R-CO-76`).
- Remboursements : chaque motif `REFUNDABLE` crédite **une** fois ; chaque motif `NON_REFUNDABLE` est
  **rejeté** (assert, `VC-10`) ; `ROBLOX_SESSION_CLOSE` uniquement si antérieur au point de
  consommation (§ 4.3).
- **Idempotence** (`R-CO-56`) : rejeu de `onExpeditionStart` (même `attemptTxId` dérivé du `runId`) →
  pas de double décompte ; double `refund` (même `refundTxId`) → pas de double crédit.
- **Test négatif frontière économique** : aucune signature publique n'accepte d'identifiant d'achat ;
  aucun chemin d'écriture de `poolTotal`/`poolConsumed` hors `refund` et remise à zéro hebdo (`S6-02`).

**Points de commit :** un commit `feat(competition): AttemptService (pool, consommation escouade, refund idempotent)`.

**Critère de sortie :** § 16.6/16.7 (partie tentatives) — consommation au bon point, simultanéité
escouade, plafonds, gate `RANKED`/`FREE`, remboursements liste fermée idempotents ; verts contre le mock.

---

### Task 8 : EligibilityService — présence 70 %, attribution

**Files :** Create `src/server/Competition/EligibilityService.luau` ; Create `tests/competition/EligibilityService.spec.luau`

**Interfaces :**
- Consomme : `Presence` (`joinedAtEpoch`, `presentSeconds`, `wasPresentAtEntry` — timestamps fournis
  par Spec 3), `runDurationSec`, `CompetitionConstants.PRESENCE_MIN_RATIO` (Task 1), le score unique de
  `ScoreService` (Task 3).
- Produit : `isEligible(presence, runDurationSec, k) -> boolean` (§ 8.2) et la logique d'**attribution**
  (`R-CO-64` : un score de course attribué à **chaque** éligible, vue centrée joueur `R-CO-36`).

**Cibles de test (§ 8) :**
- Éligible si présent à l'entrée **ET** `presentSeconds / runDurationSec >= 0.70` **ET** état final
  complet **ET** aucun signal d'exploitation (`R-CO-37`).
- **Présence, pas contribution** (`R-CO-38/64`) : jamais de kills / trésors portés / dégâts dans le
  calcul (ces champs n'existent pas dans `Presence`) — test négatif.
- Déconnexion (`R-CO-39/65`) : joueur déconnecté **au-delà** du seuil 70 % **reste éligible**, aucune
  pénalité additionnelle.
- Attribution : pour chaque joueur éligible, le **même** score de course est destiné au classement
  `(mapId, version, catégorie)`.

**Points de commit :** un commit `feat(competition): EligibilityService (présence 70 %, attribution)`.

**Critère de sortie :** présence/déconnexion couvertes ; test négatif prouvant l'absence de mesure de
contribution ; verts.

---

### Task 9 : LeaderboardService — écritures de fin de course, vue centrée joueur, invalidate

**Files :** Create `src/server/Competition/LeaderboardService.luau` ; Create `tests/competition/LeaderboardService.spec.luau`

**Interfaces :**
- Consomme : `PersistenceGateway` mock (Task 6), score de `ScoreService` (Task 3), verdict
  `IntegrityGuard` (Task 4), éligibles de `EligibilityService` (Task 8), `mode` de la session (Spec 3),
  `submittedAtEpoch` (`CycleClock`, Task 2).
- Produit : `submit(...)` (écriture `OrderedDataStore` de carte **en fin de course seulement**,
  `R-CO-55` ; max monotone `nouveauScore > ancien`, `R-CO-11`), `getPlayerCenteredView(player, mapRef,
  category)` (extrait `GetSortedAsync` voisins ± k, `R-CO-36`), `invalidate(runId)` (retrait +
  recalcul, `R-CO-46`). **`submit` n'accepte que la sortie de `ScoreService`** (`S6-05`), aucun
  paramètre d'achat.

**Cibles de test (§ 12.6, § 12.7) :**
- **`FREE` ne soumet jamais** (`R-CO-47`) : gate dur — `mode == FREE` ⇒ aucune écriture de classement.
- Écriture **uniquement en fin de course** (`R-CO-55`) ; seul le **meilleur score valide** conservé
  (`R-CO-11`, max monotone via `UpdateAsync`).
- **Idempotence** (`R-CO-56`) : rejeu de `submit` (même `runId`, gardé dans `control:runledger` /
  `RunRecord`) → aucun changement de classement.
- Rejet par majorant : un score refusé par `IntegrityGuard` (Task 4) n'entre **jamais** au classement
  et déclenche un signalement.
- Vue centrée joueur **masquée avant 1re tentative** (`R-CO-69`) : `perMapCategory[key] == 0` ⇒ vue
  cachée (le service ne renvoie pas de classement).
- `invalidate` (`R-CO-46`) : retire un score publié et déclenche le recalcul du classement concerné.
- **Frontière économique** (`R-CO-66`, § 12.7) : `submit` refuse toute source hors `ScoreService` ;
  aucune signature publique ne prend de paramètre d'achat (test négatif).

**Points de commit :** un commit `feat(competition): LeaderboardService (submit fin de course, vue joueur, invalidate)`.

**Critère de sortie :** § 16.10 (frontière) + `FREE` jamais soumis + vue masquée avant 1re tentative +
idempotence de `submit` ; verts contre le mock.

---

### Task 10 : RotationService — RotationRecord, retrait, weeklyCap

**Files :** Create `src/server/Competition/RotationService.luau` ; Create `tests/competition/RotationService.spec.luau`

**Interfaces :**
- Consomme : `PersistenceGateway` mock (`control:rotation`, Task 6), `CycleClock.weekId` (Task 2),
  `map_library` en lecture (Task 6). La rotation référence `(mapId, version)`, **jamais** « la dernière
  version » (`R-CO-08`).
- Produit : lecture/publication de `RotationRecord` (10 `mapRefs`, `R-CO-04`), `retireMap(mapId)`
  (`R-CO-09`), `weeklyCap` recalculé = `1000 × cartesActives` (`R-CO-70`). Les serveurs de partie
  **lisent** la rotation au démarrage (`R-CO-57`), ne la reconstruisent jamais.

**Cibles de test (§ 12.6) :**
- `RotationRecord.mapRefs` a exactement **10** entrées (`R-CO-04`) ; assert de composition au
  chargement : mêle nouvelles **et** anciennes cartes (`R-CO-78` : ≥ 1 nouvelle et ≥ 1 ancienne) et
  couvre plusieurs archétypes (`R-CO-05`).
- **Retrait de carte** (`R-CO-09`) : carte retirée du classé, classement annulé ; `weeklyCap` passe à
  **9 000** (`R-CO-70`) **sans redistribution** — aucune carte ne récupère les points de la retirée.
- Versions en rotation immuables (`R-CO-08`) : la rotation ne pointe jamais « dernière version ».

**Points de commit :** un commit `feat(competition): RotationService (rotation, retrait, weeklyCap)`.

**Critère de sortie :** retrait → `weeklyCap` 9 000 vérifié (§ 16.9) ; composition 10 cartes
neuf/ancien assertée ; verts contre le mock.

---

### Task 11 : ClosureService — séquence ordonnée, verrou d'élection, purge 12 sem.

**Files :** Create `src/server/Competition/ClosureService.luau` ; Create `tests/competition/ClosureService.spec.luau`

**Interfaces :**
- Consomme : **tout le reste** — `CycleClock` (Task 2, `nextRotationEpoch`/`freezeWindowStart`),
  `PointsEngine` (Task 5, rangs → points → `scoreHebdo`), `LeaderboardService` (Task 9, lecture
  `OrderedDataStore` + invalidations), `RotationService` (Task 10, nouvelle rotation + `weeklyCap`),
  `PersistenceGateway` mock (Task 6, `control:runledger` pour verrou et marques `done`).
- Produit : la **séquence ordonnée `R-CO-48`** (§ 10.5, 9 étapes) : fermeture → gel (`R-CO-49`,
  `FREEZE_MINUTES`) → invalidations (`R-CO-46`) → recalcul (rangs + **départage horodatage `R-CO-20`**
  au calcul, pas dans le store, `S6-04`) → verrouillage (`weekly:{cat}:{weekId}`) → récompenses
  cosmétiques/honorifiques (`R-CO-51`) → champions (`R-CO-27`) → archivage (purge 12 sem., `R-CO-71`) →
  nouvelle rotation. Élection du serveur de clôture par **verrou `UpdateAsync` expirable** sur
  `control:runledger` clé `closure:{weekId}` (`S6-07`).

**Cibles de test (§ 12.4, § 12.6) :**
- Séquence dans l'**ordre exact** ; fenêtre de gel appliquée entre étape 1 et étape 5 (`R-CO-49`).
- **Départage `R-CO-20`** : à score égal, ex æquo ordonnés par `submittedAtEpoch` croissant (lu dans le
  ledger joueur), le plus ancien l'emporte — appliqué **au calcul des rangs**, pas dans
  `OrderedDataStore` (`S6-04`).
- `scoreHebdo` figé à la clôture (dépend de rang et `N`), plafond/plancher/`weeklyCap` respectés.
- **Idempotence de reprise** (`R-CO-56`) : rejeu d'une étape de clôture → reprise depuis la dernière
  étape `done`, sans double écriture ; un second serveur constate le verrou et s'abstient (`S6-07`).
- **Purge 12 semaines** (`R-CO-71`) : classements > `ARCHIVE_WEEKS` supprimés (fenêtre glissante) ;
  **`map_library` jamais purgé** (`R-CO-71`, `R-CO-50`).
- Champions : 1er de chaque `(map, cat)` → `ChampionTitle` honorifique dans `player_history` (`R-CO-27`).
- Récompenses **cosmétiques/honorifiques uniquement** (`R-CO-51`) : aucune écriture alimentant un score.

**Points de commit :** un commit `feat(competition): ClosureService (séquence ordonnée, verrou, purge 12 sem.)`.

**Critère de sortie :** § 16.9 — séquence dans l'ordre, gel, purge 12 sem., retrait → `weeklyCap` 9 000,
idempotence de reprise ; verts contre le mock.

---

### Task 12 : Client — CycleDisplay + LeaderboardPanel (présentation seule)

**Files :** Create `src/client/Competition/CycleDisplay.luau`, `src/client/Competition/LeaderboardPanel.luau` ;
Create `tests/competition/ClientDisplay.spec.luau`

**Interfaces :**
- Consomme : epoch/`weekId` et vue centrée joueur **envoyés par le serveur** (Task 2, Task 9). Le
  client n'a **aucune** autorité (P5, `R-CO-42`).
- Produit : `CycleDisplay` (conversion UTC→local **pour l'affichage seul**, `R-CO-73` — jamais renvoyée
  au serveur), `LeaderboardPanel` (panneau centré joueur, **masqué avant la 1re tentative**,
  `R-CO-69`). Logique de conversion et de masquage **pure et testable** (séparée du rendu Instance).

**Cibles de test :**
- Conversion UTC→local confinée au client (`R-CO-73`) : la fonction de conversion ne retourne rien qui
  reparte vers le serveur ; le serveur ne reçoit jamais d'heure locale.
- `LeaderboardPanel` masqué tant que `perMapCategory[key] == 0` (`R-CO-69`), affiché après la 1re
  tentative.
- Le client n'affiche que ce que le serveur envoie (aucun calcul de score/classement côté client).

**Points de commit :** un commit `feat(competition): client CycleDisplay + LeaderboardPanel (affichage seul)`.

**Critère de sortie :** conversion locale confinée au client + panneau masqué avant 1re tentative
vérifiés (§ 16.8 partie client) ; verts.

---

## Self-Review (couverture Spec 6 § 16)

1. `lune run tools/ci` vert (selene → stylua --check → `tests/competition`) — toutes tâches ✅
2. Modules purs prouvés sans Studio (`ScoreService` T3, `PointsEngine` T5, `CycleClock` T2,
   `IntegrityGuard` T4), chacun ≥ 1 test positif + ≥ 1 négatif ✅
3. Formule (`R-GD-07`) : 4 résultats + plafond de temps (`R-GD-61`) — T3 ✅
4. Rejet par majorant (`R-CO-23`) : plafond accepté, +1 rejeté, plancher signalé (`R-CO-44`) — T4 ✅
5. Barème simulé (`R-CO-62`) 20/100/1000/10000 + continuité rang 11 — T5 (bloquant) ✅
6. Tentatives : point `EXPEDITION` (`R-CO-60`), simultanéité escouade (`R-CO-61`), plafonds (`R-CO-10`),
   gate `RANKED`/`FREE` (`R-CO-76`), remboursements liste fermée idempotents (`R-CO-74/75`) — T7 ✅
7. Idempotence (`R-CO-56`) : soumission (T9), consommation (T7), étape de clôture (T11) ✅
8. Cycle UTC (`R-CO-72/73`) : bascule lundi 08:00 UTC indépendante du fuseau (T2), conversion locale
   confinée au client (T12) ✅
9. Clôture ordonnée (`R-CO-48/49`) : ordre, gel, purge 12 sem. (`R-CO-71`), retrait → `weeklyCap` 9 000
   (`R-CO-70`) — T10/T11 ✅
10. Frontière économique (`R-CO-66`) : absence de chemin d'achat vers score/classement/tentative — tests
    négatifs T7 (tentatives), T9 (`submit`) ✅
11. Toutes les valeurs `[À CALIBRER]` dans `Declarations/` (T1), aucune valeur normative en dur ✅

## Critère de sortie du bloc (Spec 6 § 16)

Sur une machine vierge (après le plan de fondations), `lune run tools/ci` est **vert** : `selene` +
`stylua --check` + toute la suite `tests/competition`, majorant simulé (`R-CO-62`) inclus. Les modules
purs sont prouvés sans Studio ni DataStore ; la couche persistance est prouvée contre le mock en
mémoire. L'**intégration DataStore de production** (limites de taille de snapshot, budgets
`OrderedDataStore` aux heures de pointe) reste conditionnée par les spikes **T-07** / **T-08** et se
valide en Studio — hors des critères prouvables hors ligne ci-dessus (`Annexe H.2`).
