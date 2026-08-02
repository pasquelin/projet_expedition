# Spec 1 — Le Validateur `(salle × états)`

> **Statut :** proposé · **Date :** 2026-08-02
> **Source de vérité :** [`docs/EXPEDITION_CORE.md`](../../EXPEDITION_CORE.md) — Partie VI (§ 41-53),
> Partie II (§ 17-22) pour le contexte runtime.
> **Dépend de :** Spec 0 (Fondations). **Consommé par :** Spec 3 (runtime), Spec 4 (atelier), Spec 6 (majorant).
> **Rôle :** spec d'exécution du validateur — la fonction pure unique qui décide de la validité
> d'un monument, hors ligne (porte de publication) **et** au runtime (événements transactionnels).

## 1. Pourquoi ce bloc en premier

Le validateur est la **pièce la plus rentable** du projet (`§ 58`, ligne 4) : il sert à l'atelier,
aux événements runtime **et** au Danger. Il est **entièrement spécifié** au doc (§ 41-53, contrat
`VC-01`→`VC-56`), **pur Luau**, **déterministe**, **testable sans Roblox**, et **ne dépend d'aucun
spike** (`Annexe H.3`). C'est donc le premier bloc livrable **complet et prouvé à 100 %** par un
agent de code, sans playtest ni Studio. Il est bâti juste après les fondations.

## 2. Objectif & périmètre

### 2.1 Dans le périmètre

- Une **API unique** `validate(monument, state, context, policy) → report` (`VC-04`).
- Encodage/décodage déterministe des états (`StateCodec`).
- Résolution des capacités de traversée `(arête, état, sens)` (`Traversal`).
- Les quatre parcours d'accessibilité (`Reachability`).
- Le calcul des **faits** une seule fois par invocation (`Facts`).
- Les **17 invariants** `INV-01`→`INV-17` en modules indépendants.
- Les **politiques** par phase (`GENERATION`/`PRE_LAUNCH`/`RUNTIME`/`COLLAPSE`).
- La **simulation transactionnelle** (`StateReducer` : `applyMechanism`, `simulate`, `commit`).
- Le **rapport** de validation, suffisant seul pour l'outillage (`VC-47`).
- Le **plan de tests** complet (§ 52) et un **harnais** consommant le module sans instancier de `Part`.

### 2.2 Hors périmètre

- La géométrie, l'instanciation Roblox, l'atelier/générateur (Spec 4), le runtime serveur (Spec 3).
- Le validateur ne dépend d'**aucun spike** et l'eau n'existe pour lui **que comme symbole** (`VC-02`).

## 3. Contraintes de pureté (non négociables)

Toutes issues du doc, rendues **invariants de build** par selene + std `expedition-pure` (Spec 0 § 5) :

| Contrainte | Règle |
|---|---|
| Aucun `game`, `workspace`, `Instance`, `task`, ni état global mutable | `VC-03`, `VC-53` |
| `pairs()` interdit dans tout le module (y compris le rapport) | `VC-34`, `R-RBX-03` |
| Déterminisme strict : itération uniquement sur listes ordonnées par `ipairs` | `VC-08`, `VC-33` |
| `validate` pure : mêmes entrées → même rapport bit pour bit | `VC-03` |
| `simulate`/`applyMechanism` ne mutent jamais la source (nouvelle table) | `VC-09`, `VC-48` |
| Séparation erreur (assert) / échec (verdict) | `VC-10`, `VC-50` |
| File BFS = tableau consommé par index croissant, jamais `table.remove(q,1)` | `VC-33` |

## 4. Structure des modules (`src/shared/Validator/`)

Reprend le § 51 du doc à la lettre :

```
src/shared/Validator/
├── init.luau                 -- validate() : orchestration + rapport
├── selene.toml               -- std = "expedition-pure"
├── Types.luau                -- types du contrat (§ 42) — ou dans src/shared/Types/
├── ReasonCodes.luau          -- codes RC-* stables (Annexe C)
├── StateCodec.luau           -- encode/decode/toKey (§ 43)
├── Traversal.luau            -- resolveCapabilities + prédicats de masque (§ 44)
├── Reachability.luau         -- forwardFrom / backwardTo (§ 45)
├── Facts.luau                -- exploreStates + buildFacts (§ 46, § 47.1)
├── StateReducer.luau         -- applyMechanism / simulate / commit (§ 49)
├── Policies.luau             -- politiques par phase (§ 47.3) [data → Declarations]
└── Invariants/
    ├── init.luau             -- registre ORDONNÉ (§ 47.2, VC-40)
    ├── INV01_ReturnToCamp.luau
    ├── INV02_Solvability.luau
    ├── ... (INV03 … INV17)
    └── INV17_CampSanctuary.luau
```

Les types du contrat (§ 42) sont mutualisés dans `src/shared/Types/` (importés aussi par runtime et
atelier). Les enums fermés vivent dans `Declarations/Enums.luau` (Spec 0 § 4.1).

## 5. Types du contrat (§ 42)

À implémenter tels que décrits au doc (extraits clés) :

- `RoomId`, `ConnectionId`, `MechanismId`, `LootId`, `ObjectiveId`, `PlayerId` = `string` **stables
  et triables** ; le tri lexicographique est le seul ordre canonique (`VC-11`).
- `EncodedState = number` (clé de table, comparaison `==`, sans allocation, `VC-20`).
- `Monument` : listes **ordonnées par identifiant** (`rooms`, `connections`, `mechanisms`, `loot`,
  `objectives`) + index dérivés lecture seule (`roomIndex`, `connectionIndex`, `connectionsByRoom`)
  **jamais itérés** + `mechanismOrder` + `initialState`.
- `Connection` : `baseProfile`, `mechanismId?`, `properties.{forwardBase, backwardBase, stateOverrides}`
  — **deux masques, un par sens** (`VC-12`).
- `Mechanism` : `roomId` (salle actionnable), `values` **ordonné et figé** (`VC-13`), `initial`,
  `transitions` (l'irréversibilité = absence de transition inverse, `VC-14`), `precondition?`.
- `LootItem` : `class ∈ {LIGHT,MEDIUM,HEAVY,RELIC}`, `value`.
- `Objective` : `priority ∈ {MANDATORY, OPTIONAL}` (obligatoire, `VC-15`).
- `GlobalState = { [MechanismId]: string }` — associative, **jamais itérée** (`VC-16`) ; toute
  lecture ordonnée passe par `mechanismOrder`.
- `ValidationContext` : `phase`, `playerRooms?`, `playerOrder?`, `activeObjectives?`,
  `discoveredHeavyLoot?`, `carriedHeavyLoot?`, `placementReport?`. Toute donnée itérée est
  accompagnée d'une liste ordonnée (`VC-17`).

## 6. Composants — détail d'exécution

### 6.1 `StateCodec` (§ 43)
- `mechanismOrder` construit **une fois**, trié par `mechanismId` croissant, figé, sérialisé avec
  la carte (`VC-18`). Source unique du déterminisme de l'encodage.
- `encode(state, order)` / `decode(code, order)` par radix (produit des domaines précédents).
- Vérifier à la construction : `capacity = Π domainSize` et `capacity ≤ 2^53` (`VC-19`), sinon assert.
- `toKey(state, order)` → `StateKey` canonique (ex. `"ELEVATOR=BROKEN;WATER=HIGH"`), **uniquement**
  pour rapports/logs/outillage, jamais comme clé de calcul (`VC-21`, `VC-22`).

### 6.2 `Traversal` (§ 44)
- `resolveCapabilities(connection, state, direction) → TraversalMask` : **pure, sans allocation**,
  **seul** point traduisant `(arête, état, sens)` → capacités (`VC-24`). Toute règle de `R-EN-16` /
  table § 44.3 y est encodée, et **nulle part ailleurs** ; la table vit en **données**
  (`Declarations/TraversalTable.luau`, `VC-26`).
- Masque bit : `CAP = { WALK=1, CLIMB=2, SWIM=4, HEAVY=8, DROP_ONLY=16 }` (`bit32`).
- Trois prédicats **distincts et non interchangeables** (`VC-25`) :
  - `canTraverseNormally(mask)` — joueur non chargé (WALK+CLIMB+SWIM), **exclut** DROP_ONLY.
  - `canTraverseWithHeavy(mask)` — joueur portant un HEAVY (HEAVY), **exclut** DROP_ONLY.
  - `canMoveHeavyObject(mask)` — objet porté OU lâché (HEAVY+DROP_ONLY), **inclut** DROP_ONLY.

### 6.3 `Reachability` (§ 45)
- `forwardFrom(monument, state, originId, predicate) → RoomSet` : BFS avant ; pour chaque arête, le
  sens qui **quitte** la salle courante.
- `backwardTo(monument, state, targetId, predicate) → RoomSet` : BFS arrière qui **ne retourne pas
  les arêtes** — pour chaque voisin, le sens qui **mène** à la salle courante (`VC-28`). C'est ce qui
  fait qu'un puits (`forward=DROP_ONLY, backward=0`) apparaît dans `heavyExtract` en remontant du
  camp mais jamais dans `returnable`.
- Violations `INV-01` par **différence ensembliste** : `reachable \ returnable` (`VC-29`), coût
  `O(R+C)` au lieu de `O(R×(R+C))`.

### 6.4 `Facts` (§ 46, § 47.1)
- `exploreStates` : parcours imbriqué des états. **Précondition structurelle avant métier** : un
  mécanisme dans une salle **inaccessible dans l'état courant** ne produit **jamais** de transition
  (`VC-30`, `VC-31`) — l'erreur silencieuse la plus coûteuse du système.
- Arrêt **dès** `MAX_REACHABLE_STATES` atteint, code `RC-STATES-EXCEEDED` ; ne calcule jamais
  l'ensemble complet pour le mesurer ensuite (`VC-32`, `R-EN-54`).
- Déterminisme (`VC-33`) : `mechanisms`/`rooms` triés + `ipairs` ; `visited` jamais itérée (ordre =
  liste `ordered`) ; file par index croissant.
- `buildFacts` appelé **une fois** par `validate` (`VC-35`) → `ValidationFacts` :
  `reachableStates` (liste ordonnée), `reachableRoomsByState`, `returnableRoomsByState`,
  `heavyCarryRoomsByState`, `heavyExtractRoomsByState`, `actionableMechanismsByState`,
  `everReachableRooms`, `everHeavyExtractRooms`, `metrics`.
- Les quatre ensembles (§ 45.1) : `reachable` (avant, `canTraverseNormally`), `returnable`
  (arrière, `canTraverseNormally`), `heavyCarry` (arrière, `canTraverseWithHeavy`), `heavyExtract`
  (arrière, `canMoveHeavyObject`). Invariant de construction : `heavyExtract ⊇ heavyCarry` (`VC-27`).

### 6.5 `Invariants/` (§ 47.2)
- Chaque invariant = un module `{ id, label, factsUsed, check(monument, facts, context) → {verdict} }`.
- **Pur**, n'écrit jamais dans `facts` (`VC-39`) ; retourne une **liste** de verdicts (un monument
  peut violer `INV-01` dans plusieurs états, `VC-38`).
- Ajouter un invariant = créer un module + l'inscrire au registre ordonné, **aucun autre fichier
  modifié** (`VC-40`) — c'est le critère qui valide l'architecture.
- Table de lecture des faits par invariant : § 47.1 (`VC-36`) — à respecter à la lettre.

### 6.6 `Policies` (§ 47.3)
- `ValidationPhase = GENERATION | PRE_LAUNCH | RUNTIME | COLLAPSE`.
- Table d'activation exacte du § 47.3 (extrait) : `INV-01..08` structurels (GEN/PRE), `INV-09`
  (PRE), `INV-10/11/16/17` (RUNTIME+COLLAPSE), `INV-12` (RUNTIME ; COLLAPSE **MANDATORY seulement**,
  `VC-42`), `INV-13/14/15` (RUNTIME ; **suspendus** en COLLAPSE, `VC-43`).
- Une politique DOIT être **exhaustive** : chaque invariant du registre y figure explicitement ; une
  clé manquante lève une **erreur de contrat** (`VC-41`), jamais un `false` implicite.
- Vit en données (`Declarations/Policies.luau`).

### 6.7 `StateReducer` (§ 49)
- `applyMechanism(state, id, value)` et `simulate(state, event)` retournent **toujours une nouvelle
  table** (`VC-48`) ; un test compare la source avant/après (immutabilité).
- `commit(state, event)` **jamais** appelé avant un rapport favorable (`VC-49`) — aucun chemin de
  code ne permet l'inverse.

### 6.8 `init.luau` — `validate` + rapport (§ 48)
- Orchestration : assert d'entrée (contrat) → `buildFacts` (une fois) → exécuter les invariants
  **actifs selon la politique** dans l'ordre du registre → assembler `ValidationReport`.
- `ValidationReport` : `ok`, `phase`, `checkedInvariants` (**ce qui a été réellement vérifié**, pas
  ce qui existe, `VC-44`), `failures`, `metrics`.
- `InvariantVerdict` : `ok`, `invariantId`, `reasonCode?` (stable, `VC-46`), `message?` (humain,
  jamais analysé), `context?` (avec `blockingConnections` obligatoire là où il a du sens, `VC-45`).
- Le rapport DOIT suffire **seul** à alimenter l'outil « voir pourquoi un événement est refusé »
  (`VC-47`).
- Cache runtime : les faits de l'état courant **validé** PEUVENT être mis en cache ; ceux d'un état
  simulé ne le sont jamais (`VC-37`).

## 7. Plan de tests (§ 52) — jest-lua exécuté par Lune

Le doc prescrit le plan complet ; le spec l'adopte intégralement. `VC-54` : **au moins un test
positif ET un négatif par invariant** — un invariant sans test négatif n'est **pas** considéré
comme implémenté.

Groupes de tests obligatoires :
- **Encodage** : clé stable indépendante de l'ordre de construction, `decode(encode(s))==s` sur tout
  le domaine, `StateKey` canonique, dépassement → `RC-STATES-EXCEEDED`, hors précision → assert.
- **Capacités & direction** : masque symétrique, raccourci fermé (`backward` seul), puits
  (`canMoveHeavyObject` vrai en FORWARD, `canTraverseNormally` faux des deux côtés), tunnel inondé
  (normal oui / portage non), ascenseur FIXED/BROKEN, surcharge d'état.
- **Accessibilité** : chemin simple, **salle atteignable sans retour**, raccourci unidirectionnel,
  `heavyExtract ⊇ heavyCarry` avec puits, salle isolée absente des 4 ensembles, **le parcours
  arrière ne remonte jamais un puits**.
- **Transitions** : mécanisme accessible → transition ; **inaccessible → absente** (`VC-30`) ;
  précondition fausse → absente ; réversible / irréversible ; cycle sans boucle infinie ; deux
  exécutions → `reachableStates` identiques, même ordre.
- **Invariants** : le tableau de scénarios obligatoires du § 52 (INV-01 état-seulement, INV-01 arête
  unidirectionnelle, INV-05 statue après ascenseur, INV-05 statue via puits, INV-10 enfermement,
  INV-14 dernière route future, INV-16 route porteur ± soupape, INV-17 dernière arête du camp).
- **Politiques** : structurels actifs en GEN / inactifs en RUNTIME et inverse ; INV-13/14/15 ignorés
  en COLLAPSE ; INV-12 restreint MANDATORY ; politique incomplète → erreur de contrat ;
  `checkedInvariants` reflète la politique ; même état+politique → rapport identique.
- **Transactionnalité** : `simulate` ne mute pas la source (comparaison profonde) ; `commit`
  inatteignable après rapport défavorable ; deux `validate` → rapports identiques ; **aucun `pairs`
  ni symbole Roblox** dans les sources (vérifié par selene, cf. Spec 0 § 5).

## 8. Budget de performance (§ 50)

- Coût dominant `O(S × 4 × (R+C))` ; cible V1 `S=128, R=45, C≈60` ≈ 54 000 visites d'arête.
- Budgets : publication complète **< 20 ms**, événement RUNTIME **< 5 ms**, harnais 10 000 seeds
  **< 5 min** (`VC-51`).
- Le budget RUNTIME est le seul contraignant ; s'il n'est pas tenu, on **réduit
  `MAX_REACHABLE_STATES`**, jamais on n'affaiblit un invariant (`VC-52`).

## 9. Ordre de construction interne (§ 53)

Reprend le tableau § 53 ; **aucune étape ne commence avant que la précédente ne soit verte** (`VC-56`) :

| # | Livrable | Critère de sortie |
|---|---|---|
| 1 | `Types` + `StateCodec` | Tests d'encodage verts |
| 2 | `Traversal` (table pure) | Tests de direction verts |
| 3 | `Reachability` (avant/arrière) | Puits correctement traité |
| 4 | `Facts` (parcours imbriqué) | `VC-30` couvert |
| 5 | `Facts` (4 ensembles + unions) | Métriques conformes au budget |
| 6 | `Invariants/` (17 modules) | 1 test positif + 1 négatif chacun |
| 7 | `Policies` | Tests de politique verts |
| 8 | `StateReducer` | Tests de transactionnalité verts |
| 9 | `init` (rapport + explications) | Rapport suffisant pour l'outillage |
| 10 | Harnais automatisé | 10 000 seeds, zéro violation, **zéro `Part`** |

## 10. Dépendances

- **Spec 0** (toolchain, selene std pure, jest-lua, `Declarations/`, `Types/`).
- Prérequis internes construits avec ce bloc : `Declarations/Enums.luau`, `Declarations/TraversalTable.luau`,
  `Declarations/Policies.luau`, `src/shared/Types/`.
- **Aucun spike** (`Annexe H.3`, `VC-02`).
- Le harnais 10 000 seeds a besoin d'un **générateur de monuments** ; en attendant l'atelier
  (Spec 4), le harnais utilise un **générateur de monuments synthétiques de test** (petits graphes
  paramétrés), suffisant pour `VC-55`. Le branchement sur le vrai générateur se fera en Spec 4.

## 11. Décisions du spec

| ID | Décision | Justification |
|---|---|---|
| `S1-01` | Types du contrat dans `src/shared/Types/`, enums dans `Declarations/Enums.luau` | Partagés runtime + atelier, source unique |
| `S1-02` | `TraversalTable` et `Policies` en données (`Declarations/`) | `VC-26`, `VC-41` — la table normative vit en data |
| `S1-03` | Harnais initial sur monuments synthétiques, rebranché sur le générateur en Spec 4 | Permet de livrer et prouver le validateur avant l'atelier |
| `S1-04` | selene std `expedition-pure` appliquée à tout `Validator/` | Rend `VC-34/53`, `R-RBX-03` inviolables au build |
| `S1-05` | Ordre de construction = § 53 strict, étape verte avant la suivante | `VC-56` |

## 12. Critères de sortie du bloc

1. `selene src/shared/Validator` propre (aucun `pairs`/`game`/`workspace`/`Instance`).
2. Toute la suite jest-lua verte, avec **1 test positif + 1 négatif par invariant** (`VC-54`).
3. `decode(encode(s)) == s` prouvé sur tout le domaine ; deux `validate` → rapports identiques.
4. Harnais : 10 000 seeds (synthétiques) validées, **zéro violation, zéro `Part` instanciée** (`VC-55`).
5. Budgets de perf tenus (< 20 ms publication, < 5 ms runtime) sur la cible V1.
6. Ajout d'un 18ᵉ invariant fictif ne modifie que 2 fichiers (le module + le registre) — preuve de
   l'architecture (`VC-40`).
