# Validateur — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans. Steps en `- [ ]`. Réf. spec :
> `docs/superpowers/specs/2026-08-02-validateur-design.md` et doc cœur Partie VI (§ 41-53).

**Goal :** livrer le validateur pur `(salle × états)` — `validate(monument, state, context, policy)` —
prouvé par jest-lua et un harnais 10 000 seeds sans instancier une seule `Part` (`VC-55`).

**Architecture :** modules purs dans `src/shared/Validator/` (+ `Types/`, `Declarations/`). Séparation
« faits d'abord, invariants ensuite » (`VC-06`). Registre d'invariants ordonné (`VC-40`).

**Tech Stack :** Luau `--!strict`, jest-lua sous Lune. **Aucune** API Roblox (sauf `Random` non
utilisée ici), aucun `pairs`.

## Global Constraints

- selene std `expedition-pure` sur tout `Validator/` : pas de `pairs`/`game`/`workspace`/`Instance`/
  `task`/`math.random` (`VC-34/53`, `R-RBX-02/03`).
- Déterminisme (`VC-33`) : `ipairs` sur listes triées ; `visited` jamais itérée (ordre via liste
  `ordered`) ; file BFS par index croissant, jamais `table.remove(q,1)`.
- Pureté (`VC-03`) ; immutabilité (`VC-09/48`) ; erreur (assert) vs échec (verdict) (`VC-10/50`).
- Ordre de construction = § 53 : **aucune étape ne commence avant que la précédente soit verte**
  (`VC-56`).

## File Structure

`src/shared/Types/Validator.luau` · `src/shared/Declarations/{Enums,TraversalTable,Policies}.luau` ·
`src/shared/Validator/{init,ReasonCodes,StateCodec,Traversal,Reachability,Facts,StateReducer,
Policies}.luau` · `src/shared/Validator/Invariants/{init,INV01…INV17}.luau` ·
`src/atelier/Harness/SyntheticMonuments.luau` · `tests/validator/*.spec.luau`.

---

### Task V1 : Types du contrat + ReasonCodes (§ 42, Annexe C)

**Files :** Create `src/shared/Types/Validator.luau`, `src/shared/Validator/ReasonCodes.luau`,
`src/shared/Declarations/Enums.luau`

**Interfaces :**
- Produces : types `RoomId, ConnectionId, MechanismId, LootId, ObjectiveId, PlayerId (=string)`,
  `EncodedState (=number)`, `StateKey (=string)`, `TraversalMask (=number)`, `Monument`, `Room`,
  `Connection`, `ConnectionProperties`, `Mechanism`, `LootItem`, `Objective`, `GlobalState`,
  `MechanismOrder`, `ValidationContext`, `ValidationPhase`, `InvariantPolicy`, `ValidationFacts`,
  `InvariantVerdict`, `ValidationReport`, `ValidationMetrics`. Codes `RC-*` (Annexe C).

- [ ] **Step 1 : Écrire les types** — reprendre § 42 du doc verbatim (listes ordonnées, index dérivés
  lecture seule, deux masques par connexion `VC-12`, `values` ordonné `VC-13`, `priority` obligatoire
  `VC-15`). En-tête citant `VC-11..VC-17`.
- [ ] **Step 2 : `ReasonCodes.luau`** — table figée des codes Annexe C (`RC-NO-RETURN-PATH`,
  `RC-DEAD-STATE`, `RC-HEAVY-NO-EXTRACTION`, `RC-CARRIER-STRANDED`, `RC-PLAYER-TRAPPED`,
  `RC-CAMP-ISOLATED`, `RC-STATES-EXCEEDED`, … ) — chaque code = chaîne stable (`VC-46`).
- [ ] **Step 3 : `Enums.luau`** — enums fermés Annexe B (`TraversalCapability`, `EdgeState`,
  `RoomFunction`, `ValidationPhase`, …).
- [ ] **Step 4 : selene + commit** — `selene src/shared/Validator src/shared/Types` propre.
  `git commit -m "feat(validator): types du contrat + ReasonCodes + enums (§42, Annexe C)"`.

---

### Task V2 : StateCodec (§ 43) — encode/decode/toKey

**Files :** Create `src/shared/Validator/StateCodec.luau`, `tests/validator/statecodec.spec.luau`
**Interfaces :** Consumes V1. Produces `StateCodec.build(mechanisms) -> MechanismOrder`,
`.encode(state, order) -> EncodedState`, `.decode(code, order) -> GlobalState`,
`.toKey(state, order) -> StateKey`.

- [ ] **Step 1 : Test qui échoue** — `decode(encode(s)) == s` sur tout le domaine ; clé stable
  indépendante de l'ordre d'insertion ; deux valeurs distinctes → codes distincts ; `toKey` canonique ;
  `capacity > 2^53` → assert (`VC-19`).

```lua
--!strict
local JestGlobals = require("@DevPackages/JestGlobals")
local describe, it, expect = JestGlobals.describe, JestGlobals.it, JestGlobals.expect
local StateCodec = require("@Shared/Validator/StateCodec")

local mechs = {
	{ id = "ELEVATOR", values = { "BROKEN", "FIXED" }, initial = "BROKEN", transitions = {} },
	{ id = "WATER", values = { "LOW", "HIGH" }, initial = "LOW", transitions = {} },
}
describe("StateCodec", function()
	it("decode(encode(s)) == s sur tout le domaine", function()
		local order = StateCodec.build(mechs)
		for _, e in ({ "BROKEN", "FIXED" }) :: any do
			for _, w in ({ "LOW", "HIGH" }) :: any do
				local s = { ELEVATOR = e, WATER = w }
				expect(StateCodec.decode(StateCodec.encode(s, order), order)).toEqual(s)
			end
		end
	end)
	it("clé stable indépendante de l'ordre d'insertion", function()
		local order = StateCodec.build(mechs)
		local a = { ELEVATOR = "FIXED", WATER = "HIGH" }
		local b = {}; b.WATER = "HIGH"; b.ELEVATOR = "FIXED"
		expect(StateCodec.encode(a, order)).toBe(StateCodec.encode(b, order))
	end)
end)
```

- [ ] **Step 2 : Run → FAIL** : `lune run tools/run-tests` (module absent).
- [ ] **Step 3 : Implémenter** — `build` trie par `mechanismId` croissant, calcule `radixWeight`
  (produit des domaines précédents) et vérifie `capacity = Π domainSize ≤ 2^53` (assert, `VC-19`).
  `encode`/`decode` par radix ; `toKey` = `mechanismId "=" valeur` joints par `;`, ordre de
  `mechanismOrder` (`VC-21/22`). Code du doc § 43 verbatim, `ipairs` uniquement.
- [ ] **Step 4 : Run → PASS**. - [ ] **Step 5 : Commit** `feat(validator): StateCodec déterministe (§43)`.

---

### Task V3 : Traversal (§ 44) — capacités par sens

**Files :** Create `src/shared/Validator/Traversal.luau`,
`src/shared/Declarations/TraversalTable.luau`, `tests/validator/traversal.spec.luau`
**Interfaces :** Consumes V1. Produces `Traversal.resolveCapabilities(connection, state, direction)
-> TraversalMask` ; `canTraverseNormally(mask)`, `canTraverseWithHeavy(mask)`,
`canMoveHeavyObject(mask)` ; `CAP = {WALK=1,CLIMB=2,SWIM=4,HEAVY=8,DROP_ONLY=16}`.

- [ ] **Step 1 : Test qui échoue** (scénarios § 52 « Capacités & direction ») :
  masque symétrique ; raccourci fermé → `backward` seul ; **puits** → `canMoveHeavyObject` vrai en
  FORWARD, `canTraverseNormally` faux **des deux côtés** ; tunnel inondé → normal oui / portage non ;
  ascenseur FIXED vs BROKEN ; surcharge d'état appliquée.

```lua
it("puits : DROP_ONLY franchissable par l'objet, jamais par le joueur", function()
	local shaft = { id="c1", fromRoomId="A", toRoomId="B", baseProfile="SHAFT_V",
		properties = { forwardBase = Traversal.CAP.DROP_ONLY, backwardBase = 0 } }
	local fwd = Traversal.resolveCapabilities(shaft, {}, "FORWARD")
	expect(Traversal.canMoveHeavyObject(fwd)).toBe(true)
	expect(Traversal.canTraverseNormally(fwd)).toBe(false)
	expect(Traversal.canTraverseWithHeavy(fwd)).toBe(false)
end)
```

- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `TraversalTable.luau` encode la table normative § 44.3 (`R-EN-16`) en
  masques par état/sens (`VC-26`). `resolveCapabilities` lit `stateOverrides` sinon `forwardBase`/
  `backwardBase` selon la direction — pure, sans allocation (`VC-24`). Les trois prédicats via `bit32`
  (`VC-25`) : `canTraverseNormally` = WALK+CLIMB+SWIM ; `canTraverseWithHeavy` = HEAVY ;
  `canMoveHeavyObject` = HEAVY+DROP_ONLY.
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): Traversal + table normative (§44)`.

---

### Task V4 : Reachability (§ 45) — parcours avant/arrière

**Files :** Create `src/shared/Validator/Reachability.luau`, `tests/validator/reachability.spec.luau`
**Interfaces :** Consumes V1, V3. Produces `Reachability.forwardFrom(monument, state, originId,
predicate) -> RoomSet`, `.backwardTo(monument, state, targetId, predicate) -> RoomSet`.

- [ ] **Step 1 : Test qui échoue** (§ 52 « Accessibilité ») : chemin simple ; **salle atteignable
  sans retour possible** ; raccourci unidirectionnel ; salle isolée absente ; **le parcours arrière ne
  remonte jamais un puits** (un puits `forward=DROP_ONLY, backward=0` n'apparaît pas dans
  `backwardTo(camp, canTraverseNormally)`).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `forwardFrom` (sens qui **quitte** la salle) et `backwardTo` (sens qui
  **mène** à la salle, sans retourner les arêtes, `VC-28`). Code du doc § 45.2 / § 45.3 verbatim :
  `visited` table + `queue` array + `head` index croissant (`VC-33`), `ipairs` sur `connectionsByRoom`.
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): Reachability avant/arrière (§45)`.

---

### Task V5 : Facts — exploreStates (§ 46) + VC-30

**Files :** Create `src/shared/Validator/StateReducer.luau` (partie `applyMechanism`),
`src/shared/Validator/Facts.luau`, `tests/validator/facts_states.spec.luau`
**Interfaces :** Consumes V2-V4. Produces `StateReducer.applyMechanism(state,id,value) -> GlobalState`
(nouvelle table) ; `Facts.exploreStates(monument, startState, limits) -> StateExploration`.

- [ ] **Step 1 : Test qui échoue** (§ 52 « Transitions ») : mécanisme accessible → transition
  produite ; **mécanisme inaccessible → transition ABSENTE** (`VC-30`) ; précondition fausse →
  absente ; transition réversible / irréversible ; cycle sans boucle infinie ; deux exécutions →
  `reachableStates` identiques, **même ordre** ; dépassement → `RC-STATES-EXCEEDED` (`VC-32`).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `applyMechanism` retourne une **nouvelle** table (`VC-48`).
  `exploreStates` = code du doc § 46 verbatim : **précondition structurelle** (`reachable[mechanism.roomId]`)
  **avant** métier (`VC-30/31`) ; arrêt dès `maxReachableStates` (`VC-32`) ; `visited` jamais itérée,
  ordre via `ordered` (`VC-33`).
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): Facts.exploreStates + VC-30 (§46)`.

---

### Task V6 : Facts — quatre ensembles + unions (§ 45.1, § 47.1)

**Files :** Modify `src/shared/Validator/Facts.luau` ; Create `tests/validator/facts_sets.spec.luau`
**Interfaces :** Consumes V5. Produces `Facts.buildFacts(monument, startState, limits) ->
ValidationFacts` avec `reachableRoomsByState, returnableRoomsByState, heavyCarryRoomsByState,
heavyExtractRoomsByState, actionableMechanismsByState, everReachableRooms, everHeavyExtractRooms,
metrics`.

- [ ] **Step 1 : Test qui échoue** : pour chaque état atteignable, les 4 ensembles sont calculés ;
  `heavyExtract ⊇ heavyCarry` (`VC-27`) ; `everHeavyExtractRooms` = union sur états ; `metrics.bfsRuns`
  cohérent avec le budget (`VC-51`).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `buildFacts` appelle `exploreStates` **une fois** (`VC-35`) puis, par
  état, `forwardFrom(camp, canTraverseNormally)` = reachable, `backwardTo(camp, canTraverseNormally)` =
  returnable, `backwardTo(camp, canTraverseWithHeavy)` = heavyCarry, `backwardTo(camp,
  canMoveHeavyObject)` = heavyExtract ; unions `everReachableRooms`/`everHeavyExtractRooms`.
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): buildFacts 4 ensembles + unions (§47.1)`.

---

### Task V7 : Registre d'invariants + INV-01 (patron canonique)

**Files :** Create `src/shared/Validator/Invariants/init.luau`,
`src/shared/Validator/Invariants/INV01_ReturnToCamp.luau`,
`tests/validator/inv01.spec.luau`
**Interfaces :** Produces `InvariantModule = { id, label, factsUsed, check(monument, facts, context)
-> {InvariantVerdict} }` ; registre = **liste ordonnée** de modules (`VC-40`).

- [ ] **Step 1 : Test qui échoue (positif + négatif, `VC-54`)** — scénarios § 52 :
  INV-01 respecté sur monument sain ; **violé dans un état seulement, pas l'initial** ; **violé par une
  arête unidirectionnelle, pas une arête détruite**.

```lua
it("INV-01 : viole dans un état non initial (retour coupé après actionnement)", function()
	local report = INV01.check(monument, facts, { phase = "GENERATION" })
	expect(#report >= 1).toBe(true)
	expect(report[1].invariantId).toBe("INV-01")
	expect(report[1].reasonCode).toBe(ReasonCodes.NO_RETURN_PATH)
	expect(report[1].context.stateKey).never.toBeNil()  -- l'état fautif est nommé (VC-45)
end)
```

- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter INV-01** — pour chaque `state` de `facts.reachableStates`, calculer
  `violations = reachable(state) \ returnable(state)` (différence ensembliste, `VC-29`) ; chaque salle
  fautive → un `InvariantVerdict` (`ok=false`, `RC-NO-RETURN-PATH`, `context` avec `stateKey` +
  `blockingConnections`). Retourne **liste** (`VC-38`), vide si conforme. Pur (`VC-39`).
- [ ] **Step 4 : `Invariants/init.luau`** — registre = `{ INV01 }` (ordonné). Prouver `VC-40` : ajouter
  un invariant plus tard ne touchera que 2 fichiers.
- [ ] **Step 5 : Run → PASS.** - [ ] **Step 6 : Commit** `feat(validator): registre + INV-01 patron (§47.2)`.

---

### Tasks V8.02 … V8.17 : les 16 invariants restants

**Chacune suit exactement le patron V7** (Files : `Invariants/INVnn_*.luau` + `tests/validator/invnn.spec.luau`
+ inscription au registre `init.luau`) : 1 test positif, 1 test négatif (`VC-54`), lecture des faits
selon la table `VC-36` (§ 47.1), verdict avec `reasonCode` (Annexe C) et `blockingConnections`
(`VC-45`). Détail par invariant :

| Tâche | Invariant | Faits lus (`VC-36`) | Scénario négatif obligatoire (§ 52) | ReasonCode |
|---|---|---|---|---|
| V8.02 | INV-02 Solvabilité | reachableStates, reachableRoomsByState, objectives | sanctuaire/relique jamais atteignable | `RC-UNREACHABLE-OBJECTIVE` |
| V8.03 | INV-03 Absence d'état mort | reachableStates, actionableMechanismsByState | transition menant à un état sans sortie | `RC-DEAD-STATE` |
| V8.04 | INV-04 Ordre des mécanismes | actionableMechanismsByState, objectives | mécanisme requis jamais actionnable | `RC-MECHANISM-UNREACHABLE` |
| V8.05 | INV-05 Logistique du lourd | everHeavyExtractRooms, loot | **statue extractible uniquement après ascenseur** ; **statue via puits seulement** (2 tests +) | `RC-HEAVY-NO-EXTRACTION` |
| V8.06 | INV-06 Verticalité bidirectionnelle | connections (masques) | arête verticale à sens unique | `RC-VERTICAL-ONE-WAY` |
| V8.07 | INV-07 Raccourcis garantis | reachableRoomsByState, rooms.branchId | branche sans raccourci ouvrable | `RC-NO-SHORTCUT-ON-BRANCH` |
| V8.08 | INV-08 Budget | monument.budget | plafond dépassé | `RC-BUDGET-EXCEEDED` |
| V8.09 | INV-09 Intégrité géométrique | context.placementReport | placement incomplet (PRE_LAUNCH seulement) | `RC-PLACEMENT-INCOMPLETE` |
| V8.10 | INV-10 Non-piégeage | returnableRoomsByState, context.playerRooms | **événement enfermant un joueur → refus** | `RC-PLAYER-TRAPPED` |
| V8.11 | INV-11 Aucun joueur supprimé | reachableRoomsByState, context.playerRooms | joueur dans une salle supprimée | `RC-PLAYER-IN-DELETED-ROOM` |
| V8.12 | INV-12 Objectif préservé | reachableRoomsByState, context.activeObjectives | objectif MANDATORY rendu irréalisable | `RC-UNREACHABLE-OBJECTIVE` |
| V8.13 | INV-13 Élément d'énigme | reachableRoomsByState, mechanisms | élément de puzzle rendu inaccessible | `RC-MECHANISM-UNREACHABLE` |
| V8.14 | INV-14 Lourd non découvert | everHeavyExtractRooms, context.discoveredHeavyLoot | **dernière route future supprimée → refus** ; **encore activable → acceptation** (2 tests) | `RC-HEAVY-ROUTE-DESTROYED` |
| V8.15 | INV-15 Lourd découvert non déplacé | everHeavyExtractRooms, context.discoveredHeavyLoot | moyen de restaurer la route perdu | `RC-HEAVY-ROUTE-DESTROYED` |
| V8.16 | INV-16 Lourd en transport | heavyCarryRoomsByState, heavyExtractRoomsByState, context.carriedHeavyLoot | **route porteur détruite sans soupape → refus** ; **avec puits → acceptation** (2 tests) | `RC-CARRIER-STRANDED` |
| V8.17 | INV-17 Sanctuaire du camp | connections, campRoomId | **fermeture de la dernière arête entrante du camp → refus** | `RC-CAMP-ISOLATED` |

- [ ] Pour chaque tâche V8.nn : **test qui échoue** (pos+neg) → **run FAIL** → **implémenter selon la
  table** → **inscrire au registre** → **run PASS** → **commit** `feat(validator): INVnn <label>`.

---

### Task V9 : Policies (§ 47.3)

**Files :** Create `src/shared/Declarations/Policies.luau`, `src/shared/Validator/Policies.luau`,
`tests/validator/policies.spec.luau`
**Interfaces :** Produces `Policies.forPhase(phase) -> InvariantPolicy` (map exhaustive).

- [ ] **Step 1 : Test qui échoue** (§ 52 « Politiques ») : structurels actifs en GENERATION / inactifs
  en RUNTIME et inverse ; INV-13/14/15 **ignorés** en COLLAPSE ; INV-12 **restreint MANDATORY** en
  COLLAPSE ; **politique incomplète → erreur de contrat** (`VC-41`) ; `checkedInvariants` reflète la
  politique.
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — table exacte § 47.3 en données ; `forPhase` renvoie une map **où
  chaque invariant du registre figure explicitement** ; clé manquante → `assert` (`VC-41`). INV-12
  COLLAPSE = MANDATORY seulement (`VC-42`) ; INV-13/14/15 = false (`VC-43`).
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): politiques par phase (§47.3)`.

---

### Task V10 : StateReducer.simulate/commit (§ 49)

**Files :** Modify `src/shared/Validator/StateReducer.luau` ; Create
`tests/validator/statereducer.spec.luau`
**Interfaces :** Produces `StateReducer.simulate(state, event) -> state` (nouvelle table),
`.commit(state, event) -> state`.

- [ ] **Step 1 : Test qui échoue** (§ 52 « Transactionnalité ») : `simulate` ne mute pas la source
  (comparaison profonde avant/après, `VC-48`) ; `commit` **inatteignable** après rapport défavorable
  (garde de contrat, `VC-49`).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `simulate` clone puis applique l'événement (suppression d'arête,
  changement de capacité de zone, etc.) sans muter la source ; `commit` idem, seulement appelé après
  `report.ok` (le garde vit dans le `TransactionService` runtime, mais `commit` assert son invariant
  d'usage).
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): StateReducer simulate/commit (§49)`.

---

### Task V11 : init.luau — validate() + rapport (§ 48)

**Files :** Create `src/shared/Validator/init.luau`, `tests/validator/validate.spec.luau`
**Interfaces :** Produces `Validator.validate(monument, state, context, policy) -> ValidationReport`.

- [ ] **Step 1 : Test qui échoue** : assert d'entrée sur monument malformé (camp absent, schéma
  obsolète → `VC-50`) ; deux `validate` identiques → **rapports identiques** (`VC-03`) ;
  `checkedInvariants` = invariants réellement exécutés (`VC-44`) ; le rapport suffit **seul** à
  expliquer un refus (`VC-47`, `blockingConnections` présents).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — asserts de contrat → `buildFacts` **une fois** (`VC-35`) → exécuter
  les invariants **actifs** (policy) dans l'ordre du registre → assembler `ValidationReport`
  (`ok, phase, checkedInvariants, failures, metrics`). Cache runtime de l'état validé (`VC-37`).
- [ ] **Step 4 : Run → PASS.** - [ ] **Step 5 : Commit** `feat(validator): validate() + rapport (§48)`.

---

### Task V12 : Preuve d'architecture — 18ᵉ invariant fictif (`VC-40`)

**Files :** temporaire — supprimé après.

- [ ] **Step 1** : créer un `INV99_Dummy.luau` trivial + l'inscrire au registre.
- [ ] **Step 2** : vérifier que **seuls 2 fichiers** ont changé (le module + `Invariants/init.luau`) —
  `git diff --name-only`. C'est le critère qui valide l'architecture (`VC-40`).
- [ ] **Step 3** : supprimer le dummy, restaurer le registre. Pas de commit (preuve seulement) ou
  commit `test(validator): preuve VC-40 (ajout d'invariant = 2 fichiers)` puis revert.

---

### Task V13 : Harnais 10 000 seeds synthétiques (`VC-55`, `R-OBS-05`)

**Files :** Create `src/atelier/Harness/SyntheticMonuments.luau`,
`src/atelier/cli/harness.luau`, `tests/validator/harness.spec.luau`
**Interfaces :** Consumes V11. Produces `SyntheticMonuments.generate(seed) -> Monument` (petits
graphes paramétrés, `Random.new(seed)`), `harness.run(count)`.

- [ ] **Step 1 : Test qui échoue** — sur 100 seeds synthétiques : chaque monument valide sous
  GENERATION sans violation **et** aucune `Part` n'est instanciée (le module n'importe aucune API
  Roblox — vérifié par selene `expedition-pure`).
- [ ] **Step 2 : Run → FAIL.**
- [ ] **Step 3 : Implémenter** — `SyntheticMonuments.generate` construit des monuments jouets
  déterministes (hub + branches + 1-2 mécanismes + 1 HEAVY + 1 puits) via `Random.new(seed)` (shim
  Lune de Spec 4 si nécessaire, sinon générateur pur d'entiers) ; `harness.run` boucle, agrège les
  métriques (§ 33.3) et échoue au premier `report.ok == false`.
- [ ] **Step 4 : Run → PASS** puis lancer en grand : `lune run src/atelier/cli/harness -- 10000`.
  Expected : **10 000 seeds, 0 violation, 0 `Part`**, < 5 min (`VC-51`).
- [ ] **Step 5 : Commit** `feat(validator): harnais 10 000 seeds synthétiques (VC-55)`.

---

## Self-Review (couverture spec Validateur)

- Ordre § 53 respecté (V1→V13) ✅ ; « étape verte avant la suivante » (`VC-56`) via commits ✅
- Chaque invariant : 1 test + / 1 test − (`VC-54`) via V7 + V8.02-17 ✅
- Faits calculés une fois (`VC-35`) via V6/V11 ✅ ; `VC-30` via V5 ✅
- Déterminisme (`VC-33`), pureté (`VC-03`), immutabilité (`VC-48`) couverts par tests + selene ✅
- Harnais 0 `Part` (`VC-55`) via V13 ✅ ; budgets (`VC-51`) mesurés en V6/V13 ✅

## Critère de sortie du bloc

`lune run tools/ci` vert (selene pure + jest-lua tous verts) **et** `lune run src/atelier/cli/harness
-- 10000` → 0 violation, 0 `Part`, < 5 min. Le validateur est alors prêt à être consommé par
MVP-1 (Spec 3) et l'atelier (Spec 4).
