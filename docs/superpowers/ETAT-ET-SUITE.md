# État du projet & suite du développement

> **Date :** 2026-08-02 · **Rôle :** point de reprise pour une nouvelle session. À lire en premier,
> avec `CLAUDE.md`. Ne rien perdre du contexte accumulé.

## 1. Ce qui est FAIT (commité, CI verte, 88 tests)

### Fondations ✅
- Toolchain **rokit** : rojo, lune, wally, stylua, selene, luau-lsp.
- **Rojo** (`default.project.json`) → build `build/ProjetExpedition.rbxl`.
- **selene** avec std pures par zone (`expedition-pure.yml` + `selene.pure.toml`, lint `deny`),
  appliquées via `--config` dans `tools/ci.luau` (liste `PURE_ZONES`). Garde-fou fail-closed :
  toute zone pure absente de l'`exclude` racine fait échouer la CI.
- **frktest** (`itsfrank/frktest`) comme runner de tests sous Lune (jest-lua incompatible Lune).
- CI unique `tools/ci.luau` : selene → stylua --check → tests. `tools/run-tests.luau` (découverte
  `tests/**/*.spec.luau`, fail-closed si 0 test).

### Validateur (Spec 1 / Partie VI) ✅ COMPLET
Les 10 étapes du §53 : `Types`, `StateCodec` (§43), `Traversal` + `TraversalTable` (§44),
`Reachability` avant/arrière (§45), `Facts` (exploreStates + buildFacts, 4 ensembles, VC-30/27),
**les 17 invariants** `INV-01..17` (registre ordonné, 1 test +/− chacun, scénarios §52), `Policies`
par phase (§47.3), `StateReducer` (simulate/commit), `validate()` (§48), **harnais 10 000 seeds**
(0 violation, 0 Part, VC-55). Pur, déterministe, testé.

### P0 (Spec 2) — BOUCLE DE JEU CÂBLÉE ✅ (playtest humain en attente)
- **Couche 1 — cœurs purs** ✅ : `Declarations/` (ChargeTiers, ScoreConstantsP0, DangerConfigP0,
  + GamePhaseP0, LootTableP0, MovementConfigP0, CarryConfigP0), `Types/P0Types` + `NetTypes`,
  `P0Core/` (7 cœurs) + tests.
- **Couche 2 — carte greybox jouable** ✅ : `Models/Build`, `Models/P0Map` (blockout + **seams
  nommés** : ProximityPrompts Carry/Pickup/Deposit/Extract + attributs LootTable data-driven),
  `server/Bootstrap.server` (entrée unique ordonnée).
- **Couche 3 — RUNTIME câblé (darklua)** ✅ : `Net` (registre remotes shared) + `MatchController`
  (phases LOBBY→EXPEDITION→COLLAPSE→SCORING) ; `MovementAuthority` (writer unique WalkSpeed/saut) ;
  **`CarryService`** (statue HEAVY 2 mains, weld, malus, saut interdit, lâchable — spike **T-10**) ;
  `InventoryService` (charge), `SecuredStore`+`DepositService` (dépôt irréversible), `DangerDirector`
  (0→5 + effets Lighting) + `CollapseSequencer` (COLLAPSE→SCORING), `PlayerStateService`
  (EXTRACTED / DEAD→SPECTATING à l'effondrement), `ExtractionService`, `ScoreService`. Client :
  `Hud` (charge/danger/sécurisé/phase/toasts + **écran de fin**), `CarryHud`, `Gameplay.client`.
  **Boucle complète** : ramasser (charge ralentit) → porter la statue → déposer au camp → Danger monte
  (brouillard se referme) → extraction OU pris par l'effondrement → écran de fin (sécurisé en grand).
- **Couche client — menu + réglages + caméra** ✅ (AJOUT hors spec P0, demande propriétaire) :
  `client/Settings` (invertY accessibilité, sensitivity), `client/CameraController` (caméra custom
  toujours active en jeu : molette/R3 → 3e/semi/1ère pers., perso masqué en subjective ; entrées
  **souris + manette** stick droit ; lit Settings en direct), `client/StartMenu` (menu de départ +
  panneau réglages ; **soit menu soit jeu** — contrôles Roblox désactivés menu ouvert ; navigation
  **manette** via GuiService ; touche **M** pour rouvrir en jeu).

## 2. Ce qui RESTE

### P0 — boucle câblée ✅ ; RESTE = playtest humain + spikes de verticalité
La boucle cœur est jouable (ci-dessus). **Reste côté machine** (déféré, tout nécessite une géométrie
que la greybox PLATE actuelle n'a pas — c'est un travail de greybox à part) :
- **T-02 escalade** (Task 11) : surface grimpable + `ClimbController` bidirectionnel, bloqué en charge
  70-100 % / portage HEAVY. Nécessite un mur/échelle.
- **T-03 ascenseur** + vanne d'eau scriptée + porte 1-sens (Task 15) : nécessite verticalité/salles.
- **Puits DROP_ONLY** (Task 14, R-GD-29/30) : nécessite une salle S7 avec puits.
- **ReviveService / DOWNED / kits** (Task 13) : **aucun déclencheur organique en P0** (S2-08 : pas
  d'ennemis/dégâts) → à activer avec un aléa/hasard, ou à traiter dans une spec ultérieure.
- **Duo de portage** (R-GD-15) : le solo fonctionne et ne verrouille jamais ; lever le malus à deux =
  refinement.
- `CompassController` + `SpectatorController` (Task 17) ; fermeture de passages « en arrière »
  au COLLAPSE (R-GD-23, nécessite des salles).
- **Playtest 4 joueurs** + 5 questions §54.2 (R-GD-80/81) : **la vraie porte du bloc**. Le propriétaire
  teste en Studio (`lune run tools/build` puis ouvrir le `.rbxl` — PAS le live-sync, cf. §4).

> **Décision de scope à trancher (propriétaire)** : soit **construire la greybox verticale** (salles S0-S7,
> échelle, ascenseur, eau, puits) pour livrer T-02/T-03 et le playtest « complet » ; soit **playtester
> d'abord la boucle actuelle** (Q1/Q2/Q3/Q4 déjà répondables sur la carte plate) puis décider.

### Blocs suivants (non commencés) — voir plans
MVP-1 runtime (Spec 3, branche le validateur), Atelier/générateur (Spec 4, + shim Random Lune),
Contenu & 3D (Spec 5), Bibliothèque & compétition (Spec 6), Progression méta (Spec 7).

## 3. Décisions & déviations à connaître

| Sujet | Décision |
|---|---|
| Tests | **frktest** sous Lune (jest-lua utilise `script.Parent`, incompatible Lune). S0-02 mis à jour. |
| selene | pas d'auto-découverte des configs imbriqués → lint **par zone** avec `--config` + lint `deny` pour rendre la pureté bloquante. |
| **darklua** | **Installé + configuré** (`seaofvoices/darklua@0.19.0`, `.darklua.json`, `build.project.json`, `tools/build.luau`). Le RUNTIME peut consommer les modules purs `@Shared` (convertis au build). Débloque le câblage P0/MVP-1. |
| Dossier | renommé `PROJET EXPEDITION` → `projet_expedition`. `main.rbxl` supprimé (récupérable git `af923ae`). |
| Menu/caméra | **ajouts hors spec P0** (demande propriétaire, accessibilité axe Y). Caméra custom = base des futurs réglages. Non spécifiés dans EXPEDITION_CORE — envisager un amendement ou une Spec « UX/Options ». |
| Amendements CORE | `AMENDEMENTS-CORE-proposes.md` **en attente de ratification** (enums contenu, thème `MAYA` + archétypes, sarcophage, grille). Bloque Contenu/Atelier. Le propriétaire penche pour un thème **pyramide égyptienne** ; objectif à terme : **tous les thèmes** du backlog (l'archi le permet — `theme` est un attribut libre hors matching). |

## 4. Étape technique darklua — ✅ FAIT

Le code pur (`Validator/`, `P0Core/`, `Declarations/`) utilise `require("@Shared/...")` (résolu par
`.luaurc` sous Lune). En Roblox runtime, ces alias **ne résolvent pas**. **darklua** les convertit au
build. Config livrée :
1. `rokit add seaofvoices/darklua@0.19.0` (dans `rokit.toml`). Nécessite `rokit trust seaofvoices/darklua`.
2. **`.darklua.json`** : règle unique `convert_require`, `current` = `path` avec `sources`
   (`Shared`→`./src/shared`, `Server`, `Client`, `DevPackages`, `Packages`, `Tests`), `target` =
   `roblox` + `rojo_sourcemap: ./sourcemap.json`. (Règle unique ⇒ pas de minification, code lisible en Studio.)
3. **`tools/build.luau`** (aussi appelé par `tools/ci.luau`, étape 4) : `rojo sourcemap
   default.project.json` → `darklua process src/{shared,server,client}` → `build/processed/*` →
   `rojo build build.project.json`. `src/atelier` **n'est pas traité** (requires `@lune` non mappables)
   ni dans l'arbre de build. Vérifié machine : `@Shared/Types/P0Types` →
   `require(script.Parent.Parent:FindFirstChild('Types'):FindFirstChild('P0Types'))`.
4. Résolution runtime finale confirmée **en Studio** (test humain) — le code généré est prouvablement
   des chemins d'instance valides.

## 5. Comment lancer / tester (rappel)

```bash
export PATH="$HOME/.rokit/bin:$PATH"     # si outils introuvables
lune run tools/ci                        # qualité + build (doit finir « ✓ CI verte »)
lune run src/atelier/cli/harness -- 10000
lune run tools/build                     # build jouable darklua -> build/ProjetExpedition.rbxl (Studio + Play)
rojo serve default.project.json          # live-sync (localhost:34872) — NB : @Shared non résolu en live-sync
```

## 6. Prompt de continuation (à coller dans la nouvelle session)

> Reprends le développement de **PROJET EXPEDITION** (`/Users/pasquelin/Applications/roblox/projet_expedition`).
> Lis d'abord `CLAUDE.md` puis `docs/superpowers/ETAT-ET-SUITE.md` pour l'état exact et les
> décisions/déviations. La source de vérité de design est `docs/EXPEDITION_CORE.md` ; les specs sont
> dans `docs/superpowers/specs/`, les plans dans `docs/superpowers/plans/` (dont le plan maître).
>
> État : Fondations ✅, Validateur ✅ (17 invariants, harnais 10 000 seeds, 88 tests verts), P0 en
> cours (cœurs purs ✅, carte greybox jouable ✅, menu + réglages invert-Y/sensibilité + caméra custom
> clavier+manette ✅). Toolchain rokit (`export PATH="$HOME/.rokit/bin:$PATH"`), tests via
> `lune run tools/ci`, framework **frktest** (pas jest-lua), lint **selene** par zone pure (`deny`).
>
> Objectif : **finir la boucle de jeu P0** (portage de la statue = mécanique signature T-10, dépôt au
> camp, Danger 0→5 + effondrement, extraction, états blessé/mort, kits, HUD), en suivant
> `docs/superpowers/plans/2026-08-02-plan-p0.md`. **Prérequis** : installer et configurer **darklua**
> (voir ETAT-ET-SUITE.md §4) pour que le runtime consomme les cœurs purs `@Shared`. Respecte : TDD +
> commits par tâche, `--!strict`, autorité serveur, cœurs purs testés / runtime en requires instance,
> `lune run tools/ci` vert avant chaque commit, citer les identifiants du doc. Je (propriétaire) teste
> le ressenti en Studio ; toi tu livres et vérifies (CI + build). N'édite jamais `main.rbxl` (supprimé).
>
> Continue.
