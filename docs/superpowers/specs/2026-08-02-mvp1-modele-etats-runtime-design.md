# Spec 3 — `MVP-1` : Modèle d'états runtime & événements transactionnels

> **Statut :** proposé · **Date :** 2026-08-02
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) — Partie II (§ 17-22),
> § 55 (`MVP-1`), § 6 (Danger).
> **Dépend de :** Spec 0 (Fondations), Spec 1 (Validateur), Spec 2 (`P0`).
> **Rôle :** faire passer le runtime de *scripté* (P0) à *piloté par le graphe*. Le `MonumentState`
> devient la source de vérité ; les événements sont des mutations validées transactionnellement.

## 1. Objectif & périmètre

Une fois `P0` validé sur le plan du plaisir, on remplace le Danger scripté et les mécanismes ad hoc
de P0 par le **modèle d'états** complet (`§ 55`).

### 1.1 Dans le périmètre
- `MonumentState` complet (§ 18) et son **vecteur d'état** (§ 18.1).
- Les **quatre parcours** (déjà dans le validateur, ici **consommés** au runtime).
- Les **17 invariants** appliqués sous politique `RUNTIME` / `COLLAPSE`.
- Le **validateur runtime** (Spec 1) branché sur les événements.
- Les **événements transactionnels** (§ 22) : propose → simule → valide → commit/rejette.
- Le **Danger** (§ 6) pilotant des **événements admissibles** (jamais aléatoires).

### 1.2 Hors périmètre
- La génération de cartes (atelier, Spec 4). Ici on charge une carte (P0 ou publiée) et on la fait
  vivre. **Le runtime ne génère rien** (`R-EN-58`).
- La compétition / persistance (Spec 6).

### 1.3 Critère de sortie du bloc (§ 55)
> L'effondrement d'un pont est correctement **refusé** quand il violerait un invariant, et l'outil
> explique **lequel**.

## 2. Principe fondateur (§ 17)

- `R-EN-09` — **La géométrie 3D n'est pas la source de vérité.** Elle représente le `MonumentState`.
  Traversabilité, extraction, événements, score se décident **sur le graphe**.
- `R-EN-58` — Le runtime **ne génère rien** : il charge une carte, instancie sa géométrie, fait
  tourner le modèle d'états.

Conséquence d'architecture : une **couche d'instanciation** traduit `MonumentState` → géométrie
(consomme `models/`, Spec 5), et une **couche de synchronisation** reflète les mutations d'état
validées vers la géométrie (ex. un pont détruit → on retire/anime la Part correspondante).

## 3. Architecture du bloc

```
src/shared/StateModel/
├── MonumentState.luau        -- structure runtime (§ 18) + chargement depuis snapshot
├── RuntimeState.luau         -- état mutable de partie (joueurs, loot, objectifs, danger)
├── EventTypes.luau           -- EventType (Annexe B) + payloads
└── (StateReducer, StateCodec, Traversal : réutilisés depuis Validator/)

src/server/Runtime/
├── MonumentService.luau      -- charge la carte, tient le MonumentState + RuntimeState (autorité)
├── EventDirector.luau        -- propose des événements admissibles (§ 22, R-EN-23)
├── DangerService.luau        -- entier 0→5 monotone, sources (§ 6.1), pilote l'EventDirector
├── TransactionService.luau   -- propose→simule→valide→commit/rejette (R-EN-19)
├── MechanismService.luau     -- actionnement serveur des mécanismes globaux
└── CollapseService.luau      -- procédure de fermeture COLLAPSE (§ 22)

src/server/Instancing/
├── MonumentBuilder.luau      -- MonumentState → géométrie (consomme models/, Spec 5)
└── StateSync.luau            -- mutations d'état validées → géométrie (anime/retire/ajoute)

src/client/
└── DangerHud.luau            -- affichage du Danger (lecture seule, informatif)
```

## 4. `MonumentState` (§ 18)

Structure (nœuds/arêtes/mécanismes + état de partie) :

```
MonumentState
├── Rooms[]              — fonction, profondeur, branche
├── Connections[]        — capacités par sens, état
├── Mechanisms[]         — globaux uniquement
├── Locks[]              — DAG lock/key
├── RuntimeEvents[]      — historique des événements déclenchés
├── PlayerLocations[]    — salle courante de chaque joueur vivant
├── LootLocations[]      — position et état de chaque objet notable
├── Objectives[]         — actifs, MANDATORY ou OPTIONAL
└── Budget               — consommation vs plafonds
```

- **Vecteur d'état** (§ 18.1) = concaténation des valeurs des mécanismes globaux (`R-EN-11`).
- **États atteignables** par BFS en avant depuis l'état courant (transition = actionnement d'un
  mécanisme **accessible dans l'état courant**), jamais 2ⁿ combinaisons (`R-EN-12`).
- `reachableStates ≤ MAX_REACHABLE_STATES` (MVP-0 : 32, V1 : 128 `[À MESURER]`, `R-EN-53`) ;
  dépassement rejeté `RC-STATES-EXCEEDED` (`R-EN-54`).
- **États d'arête** (§ 18.2) : `OPEN | LOCKED | FLOODED | DESTROYED | TEMP_BLOCKED` (`R-EN-13`) ;
  chaque connexion, par état et par sens, expose un masque `TraversalCapability` (`R-EN-14`).

> `MonumentState` réutilise les types du contrat (`src/shared/Types/`, Spec 1) — **pas de
> duplication**. Le chargement depuis un snapshot publié se fera en Spec 4/6 ; en MVP-1 on charge la
> carte P0 (construite à la main) transcrite en `MonumentState`.

## 5. Les deux projections (§ 20)

`NavGraph` et `CarrierGraph` ne sont **pas** deux structures : ce sont deux **projections** du même
graphe à états, obtenues par filtre (`R-EN-15`, `VC-05`). Elles proviennent directement des
prédicats du validateur (`canTraverseNormally` / `canTraverseWithHeavy` / `canMoveHeavyObject`). La
table normative (§ 20 / § 44.3) vit en données (`Declarations/TraversalTable.luau`), **jamais** en
conditions dispersées.

## 6. Événements transactionnels (§ 22) — le cœur du bloc

`R-EN-22` — **un événement est une mutation du graphe**, pas une couche visuelle. `R-EN-19` — le
moteur ne détruit jamais un pont directement ; il demande d'abord si c'est valide :

```lua
local candidate = EventDirector:Propose(currentState)
local simulated = StateReducer.simulate(currentState, candidate)
local report    = Validator.validate(monument, simulated, runtimeContext, Policies[phase])
if report.ok then
    currentState = StateReducer.commit(currentState, candidate)  -- + StateSync vers géométrie
else
    EventDirector:Reject(candidate, report.failures)             -- + log "voir pourquoi refusé"
end
```

- `TransactionService` orchestre ce cycle ; le budget runtime **< 5 ms** (`VC-51`) autorise de le
  payer à **chaque** tentative, y compris les refus (`R-EN-20`).
- `EventDirector` ne tire **jamais** au hasard : il choisit parmi les événements **actuellement
  admissibles** (`R-EN-23`).
- Table événement → conséquence logique (§ 22) : pont détruit = suppression d'arête, salle
  effondrée = suppression de nœud, eau montante = changement de capacités de zone, ascenseur cassé =
  suppression d'arête porteur, porte verrouillée = `TEMP_BLOCKED`+durée, passage ouvert = création
  d'arête, éboulement = coût/condition. `EventType` = enum fermé (Annexe B).

## 7. Le Danger (§ 6)

- `DangerService` : entier serveur **unique**, 0→5, **monotone croissant** (`R-GD-22`, `R-GD-24`).
- Sources (§ 6.1, en données `Declarations/DangerConfig.luau`) : temps (base continue), coffre
  majeur, relique prise, piège, boss, **dépôt au camp = 0** (`R-GD-21`).
- Paliers 0→5 (§ 6.2) modulent densité d'ennemis, fréquence de pièges, instabilité, effondrements ;
  Danger 5 = `COLLAPSE`.
- Le Danger **pilote l'EventDirector** : à chaque tick, il tente de déclencher un événement
  admissible correspondant à son palier — jamais un événement invalide.
- Critère de comportement (`R-GD-75`) : le passage Danger 2→4 DOIT produire un changement
  **observable** — vérifié en playtest (P0/MVP-1).

## 8. Procédure `COLLAPSE` (§ 21.3, § 22)

- En `COLLAPSE`, `INV-13/14/15` **suspendus**, `INV-12` restreint aux `MANDATORY`, mais
  `INV-10/11/16/17` **restent actifs** (`R-EN-21`, politique COLLAPSE de Spec 1).
- `CollapseService` suit la procédure § 22 : lister les salles quittées par tous → prioriser
  l'arrière de la progression → simuler la fermeture → vérifier `INV-10/11/16/17` → déclencher si
  valide, sinon reporter et essayer le candidat suivant (`R-EN-23`).
- Si **aucun** candidat admissible : ne rien forcer, attendre le tick suivant (`R-EN-24`). *Un
  monument qui se referme trop lentement est un problème de rythme ; un monument qui enferme un
  joueur est un bug bloquant.*
- Les fermetures se produisent **en arrière** des joueurs, jamais devant (`R-GD-23`).

## 9. Anti-triche & autorité (rappel Spec 0)

Tout ce qui suit est **strictement serveur** (`R-RBX-11`) : actionnement de mécanisme, ouverture de
coffre, déclenchement de piège, progression du Danger, mutation d'état. Le client `DangerHud` est en
lecture seule. Plausibilité des déplacements validée serveur (`R-RBX-13`).

## 10. Modèles 3D concernés

Réutilise les greybox de P0 (Spec 2) + la synchronisation d'état : pont (construit/détruit),
ascenseur (cassé/réparé, mover CFrame ancré `R-RBX-10`), vanne + volume d'eau (WATER_LOW/HIGH),
porte (`TEMP_BLOCKED`), effondrement de salle. Détail catalogue en Spec 5.

## 11. Plan de tests (jest-lua + Lune)

Le validateur est déjà couvert (Spec 1). Ici on teste **l'intégration runtime** en isolation via
doublures (pas de Studio) :
- `StateReducer` branché : `simulate` ne mute pas la source, `commit` seulement après rapport `ok`.
- `TransactionService` : un événement enfermant est **refusé** et le refus expose l'invariant fautif
  (critère de sortie § 55).
- `DangerService` : monotonie stricte, sources correctes, dépôt au camp = +0 Danger.
- `EventDirector` : ne propose que des événements admissibles à l'état courant.
- `CollapseService` : suspension correcte de `INV-13/14/15`, maintien de `INV-10/11/16/17`, report si
  aucun candidat admissible.
- **Test humain (Studio)** : Danger 2→4 change le comportement d'une équipe (`R-GD-75`) ; un
  effondrement de pont refusé est lisible via l'outil d'explication.

## 12. Ordre de construction interne

1. `MonumentState` + `RuntimeState` + transcription de la carte P0 en état.
2. `StateSync` : refléter une mutation d'état simple sur la géométrie.
3. `TransactionService` (propose→simule→valide→commit/rejette) sur un événement pont.
4. `EventDirector` (catalogue d'événements admissibles).
5. `DangerService` (0→5, sources, pilotage de l'EventDirector).
6. `CollapseService` (politique COLLAPSE).
7. Outil d'explication de refus (consomme le rapport du validateur, `VC-47`).

## 13. Dépendances

- Spec 1 (validateur, `StateReducer`, `Traversal`, types) — **prérequis dur**.
- Spec 2 (P0) — fournit la carte manuelle et la géométrie greybox à faire vivre.
- Spikes : `T-01` (eau) **ne bloque pas** — l'eau est un symbole côté état ; l'implémentation
  visuelle de l'eau peut rester scriptée en MVP-1 (`VC-02`, `R-GD` P0).

## 14. Décisions du spec

| ID | Décision | Justification |
|---|---|---|
| `S3-01` | Le runtime consomme le validateur de Spec 1, aucune logique d'invariant dupliquée | `D-44`, `VC-04` |
| `S3-02` | Couche d'instanciation + `StateSync` séparées de la logique d'état | `R-EN-09`, P7 (Spec 0) |
| `S3-03` | La carte P0 est transcrite en `MonumentState` (pas de générateur en MVP-1) | `R-EN-58`, borne le périmètre |
| `S3-04` | Le Danger pilote des événements admissibles, jamais aléatoires | `R-EN-23`, `R-CO-24` |
| `S3-05` | `EventType` et sources de Danger en données (`Declarations/`) | P3 data-driven |

## 15. Critères de sortie du bloc

1. Un effondrement de pont qui violerait un invariant est **refusé**, et l'outil nomme l'invariant
   (critère officiel § 55).
2. Le Danger progresse 0→5 de façon monotone, dépôt au camp = +0.
3. `COLLAPSE` referme le monument **derrière** les joueurs sans jamais en enfermer un (`INV-10/11`).
4. Toute la suite jest-lua d'intégration verte ; selene propre.
5. Test humain : Danger 2→4 modifie le comportement d'une équipe qui découvre le jeu (`R-GD-75`).
