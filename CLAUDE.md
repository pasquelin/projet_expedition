# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Nature du dépôt

**PROJET EXPEDITION** — jeu d'extraction coopératif Roblox (Luau). Dossier :
`/Users/pasquelin/Applications/roblox/projet_expedition` (renommé depuis « PROJET EXPEDITION » ;
utilise les chemins avec `projet_expedition`). Dépôt git local.

Le projet a **dépassé la phase de conception** : il y a maintenant une base de code réelle (toolchain,
gameplay câblé). Deux documents de vérité, dans cet ordre :

1. **`docs/EXPEDITION_CORE.md`** — la **source de vérité de DESIGN** (« Ligne de conduite »). Toute
   décision qui la contredit est invalide tant qu'elle n'est pas amendée. Contient la **grille** à
   passer avant tout ajout + une **roadmap à cocher** (PARTIE IV).
2. **`docs/ETAT-ET-SUITE.md`** — l'**état courant** (léger, écrasé à chaque session) : focus du moment,
   workflow, règles absolues, pièges Lune/Rojo.

> **Avant de continuer le dev, lire ces deux fichiers.** L'ancien `docs/superpowers/` (specs/plans de
> la vision procédural/atelier/modèle d'états) a été **supprimé** — obsolète ; historique dans git.

## Commandes

La toolchain est gérée par **rokit** (binaires dans `~/.rokit/bin`). Si `lune`/`rojo`/`selene`
ne sont pas trouvés : ouvrir un nouveau terminal, ou `export PATH="$HOME/.rokit/bin:$PATH"`.

| Commande | Rôle |
|---|---|
| `rokit install` | installe toute la toolchain (machine vierge) |
| `wally install` | installe les dépendances de test (frktest) → `DevPackages/` |
| `lune run tools/ci` | **la porte de qualité** : selene (par zone) → stylua --check → tests |
| `lune run tools/run-tests` | tests seuls (frktest sous Lune) |
| `lune run src/atelier/cli/harness -- 10000` | harnais validateur (10 000 seeds, 0 violation) |
| `./tools/dev` | **DÉV LIVE** (le workflow par défaut) : `rojo sourcemap --watch` + `darklua --watch` + `rojo serve dev.project.json` + `save-maps --watch`. Le **code** est live-syncé ; les **cartes NON** (elles vivent dans `map.rbxl` et repartent vers `assets/maps/` au `Ctrl+S`). Studio → plugin Rojo → **Connect**. Voir `README.md`. |
| `lune run tools/build` | build jouable (pipeline darklua) → `.build/ProjetExpedition.rbxl`. **Seulement pour la CI et la publication** — plus le loop de dev. |

**Un bloc n'est « fini » que si `lune run tools/ci` est vert.** Toujours `stylua src/ tests/ tools/`
avant la CI (un hook d'éditeur peut reformater — reformater puis relancer si `stylua --check` échoue).

## Lancer / tester le jeu

**Workflow par défaut = DÉV LIVE** : `./tools/dev` (une fois) puis dans Studio → plugin Rojo → **Connect**
→ **Play**. Le **code** est live-syncé (aucun `lune run tools/build`, aucun fermer/rouvrir) : le serve
pousse `.build/processed` (scripts darklua-convertis) + `assets/models|ui|lighting`. ⛔ **Les cartes ne
sont plus servies** (`dev.project.json` sans `Workspace.Maps`) : Rojo ne synchronise que fichiers → Studio,
il effaçait donc toute retouche de carte faite dans la place. Les cartes vivent dans `map.rbxl` ; **`Ctrl+S`**
+ `save-maps --watch` les réécrit dans `assets/maps/*.rbxm`. Une carte modifiée côté fichier se pousse dans
la place via le **MCP Roblox Studio** (import), pas par Rojo. Menu unique **« Entraînement »** / bouton **« Jouer »**
actif ; caméra **Roblox native** ; **M** rouvre le menu. Contrôles : porter = prompt maintenu, lâcher =
**G / X manette**, sprint = **Maj / L3**, dépôt = marcher sur le pad jaune.
> Le build « one-shot » (`lune run tools/build` → `.rbxl`) reste pour la CI et la publication uniquement.

## Architecture (telle que construite)

Monorepo. **La géométrie 3D n'est pas la source de vérité** (`R-EN-09`) : la logique se décide sur des
graphes/données ; la géométrie est une représentation.

```
src/shared/            → ReplicatedStorage.Shared (pur/partagé) + Net (dual-mode)
  Declarations/        ★ data-driven : TOUTES les mécaniques en données (ZONE PURE)
  Types/               types Luau (contrat validateur §42 ; GameTypes ; NetTypes)
  Validator/           ★ Partie VI COMPLÈTE : 17 invariants, pur, prouvé (ZONE PURE)
  Core/                cœurs purs (charge, états, kits, dépôt, danger, score)
  Models/              builders greybox runtime : Build, TrainingMap, MapProps (clone les props des assets)
  Net.luau             registre remotes (shared, dual-mode serveur/client)
src/server/            → ServerScriptService (autorité) : Bootstrap.server (entrée unique) +
                         MovementAuthority, CarryService, StatsService, SprintService, SecuredStore,
                         DepositService, DangerDirector, CollapseSequencer, PlayerStateService,
                         ExtractionService, ScoreService, ElevatorController, MatchController
src/client/            → StarterPlayerScripts : Gameplay.client (entrée), Hud, CarryHud, Inputs, StartMenu
src/atelier/           → hors ligne (Lune) : Generator (à venir), Harness (ZONE PURE)
assets/                ★ VISUEL ÉDITABLE (R-RBX-15) : .rbxmx montés par Rojo, retouchables à la souris
  models/              → prefabs props (Model_Caisse, Model_Statue, Orbe_Vitesse, Orbe_Endurance)
  maps/                → géométrie des cartes (Entrainement à venir : export Studio) [À VENIR]
  ui/                  → écrans (Launcher, Scoreboard, Hud) [À VENIR]
tests/                 → specs frktest (validator/, cores/)
tools/                 → ci.luau, run-tests.luau, build.luau (Lune)
```
> **Authoring (`R-RBX-15`) — deux couches.** Le **visuel** retouchable vit en assets `.rbxmx` (`assets/`,
> montés sous `ReplicatedStorage.Assets` par les deux `*.project.json`) ; la **logique** vit en code
> (`src/`). Le contrat entre les deux = **noms + tags** : les `.rbxmx` ne portent QUE du visuel, les
> métadonnées (tags `ResourceOrb`/`DepositVolume`, attributs `Loot*`…) sont appliquées **en code au
> chargement** (`MapProps`, couture `R-EN-09`) — jamais figées dans l'asset (elles s'y sérialisent en
> binaire). Le propriétaire édite l'asset, le code lit la couture ; ni l'un ne casse l'autre.
>
> **⛔ Catalogue de couture — `README.md` § « Éditer une carte ».** Le nom est le contrat entre l'asset et
> le code. **Tout nouvel objet de couture** (nouveau préfixe/nom reconnu par un loader ou un service —
> `Loot_<id>`, `Orb_<KIND>`, `DepositPad`, `ExtractPad`, `ElevatorCar`…) **DOIT** être ajouté à la table
> du `README.md`. C'est la doc que le propriétaire suit pour éditer les cartes ; la laisser dériver casse
> l'édition sans erreur visible.
> **⛔ Pivot des cartes.** Toute carte `.rbxmx` (`Workspace.Maps.<Map>`) DOIT porter un `WorldPivotData`
> **centré sur sa bounding-box** (+ `<bool name="NeedsPivotMigration">false</bool>`), **jamais** laissé à
> l'origine `(0,0,0)` ni absent — sinon le pivot est **décalé** dans Studio (gizmo hors de la carte) et
> toute manœuvre (placement à la souris, `Model:GetPivot()`, arrivée de portail de secours) est fausse. À
> (re)vérifier **à chaque nouvelle carte** et après tout gros ré-agencement. La correction se fait **dans le
> fichier** (le runtime ne corrige pas ce que Studio montre en édition) ; ne toucher que la propriété pivot,
> jamais la géométrie. Idem après export Studio : « Save to File » écrit déjà un pivot — vérifier qu'il est
> centré, pas à `(0,0,0)`.
> **Gameplay = v2.1** (CORE amendé) : portage universel (plus de sac), barres Vitesse/Endurance,
> consommables au contact, dépôt par zone, caméra Roblox native. `InventoryService` supprimé.

## Deux régimes de code — À NE PAS CONFONDRE

| | Code PUR (testé sous Lune) | Code RUNTIME (tourne dans Roblox) |
|---|---|---|
| Où | `Validator/`, `Declarations/`, `Core/`, `atelier/`, `tests/` | `server/`, `client/`, `Models/` |
| `require` | **alias** `@Shared/...`, `@DevPackages/...`, `@Tests/...` (résolus par `.luaurc`) | **instance** `require(script.Parent.X)` / `require(game.ReplicatedStorage.Shared...)` |
| selene | zones pures : `std = expedition-pure` (**deny**) via `selene.pure.toml` + `--config` (voir `tools/ci.luau` `PURE_ZONES`) | `std = roblox` (racine `selene.toml`) |
| Interdits | `pairs`, `game`, `workspace`, `Instance`, `task`, `math.random` (garde-fou de build) | rien de spécial |

> **`darklua` configuré** (`.darklua.json`, `seaofvoices/darklua` dans rokit). Le pipeline
> `lune run tools/build` (aussi appelé par la CI) fait `rojo sourcemap` → `darklua process`
> (`convert_require` path→roblox : `@Shared/...` → `require(script.Parent...:FindFirstChild(...))`) →
> `rojo build build.project.json` (arbre = `.build/processed/`). Le runtime peut donc `require` les
> cœurs purs à alias `@Shared`. Les requires par instance déjà présents ne sont pas touchés.

## Conventions & garde-fous

- **⛔ INTERDICTION DE GUI CUSTOM — utiliser le KIT ACHETÉ (exigée par le propriétaire).** Toute UI de jeu
  (popups, panneaux, boutons, dialogues, modales…) DOIT être bâtie à partir du **kit thématisé acheté**
  (`ReplicatedStorage.Assets.UI.ItemShopUI`) via les helpers `Theme` (`Theme.button`, `Theme.dialog`, …) et
  `UiTemplate`. **Ne JAMAIS recréer un composant à la main** (Frame/TextButton bricolé) quand le kit fournit
  l'équivalent — le propriétaire a payé ce kit et veut une interface cohérente. Si un composant manque au
  kit : **l'étendre dans `Theme`** (source unique), pas le redessiner à la main dans chaque écran. Repli
  code-only autorisé UNIQUEMENT dans `Theme`/`UiTemplate` (si l'asset n'est pas monté), jamais ailleurs.
  Manette (convention à 3 boutons, via le module `Keys`, ⛔ zéro `KeyCode` en dur) : **Triangle
  (`Keys.INTERACT` = ButtonY) = ENTRER dans un menu** (focus UI) ; **Croix (`Keys.CONFIRM` = ButtonA) =
  VALIDER le bouton sélectionné** (Roblox l'active NATIVEMENT sur le `SelectedObject` — inutile de le lier) ;
  **Rond (`Keys.BACK` = ButtonB) = ANNULER / SORTIR / fermer une popup**.
- **⛔ ZÉRO DUPLICATION DE CODE — interdiction formelle (exigée par le propriétaire).** Aucune logique,
  constante, table de données ou bloc n'est copié-collé. Une règle/valeur/algorithme a **une seule
  source** : un cœur pur (`Core/`), une déclaration data-driven (`Declarations/`), ou un helper partagé.
  Avant d'écrire du code, chercher l'existant (`grep`) et **réutiliser/étendre** plutôt que redupliquer.
  Toute répétition repérée doit être **factorisée immédiatement** (pas « plus tard »). Le code doit
  rester **propre et optimisé** ; `/simplify` et la revue traquent toute duplication résiduelle.
- `--!strict` partout. Déterminisme dans les zones pures : `ipairs` sur listes ordonnées, tables
  associatives jamais itérées, file BFS par index (`VC-33`).
- Autorité serveur pour tout ce qui touche score/butin/Danger (`R-GD-19`, `R-RBX-11`).
- 3D : builders greybox `Anchored` (`R-RBX-09`) derrière une couture `Model→MeshPart` (remplacer une
  Part par un MeshPart ne touche aucune logique).
- **TDD + commits fréquents**, un commit par tâche.
- Framework de test : **frktest** (`itsfrank/frktest`), PAS jest-lua (incompatible Lune) — cf.
  décision S0-02 mise à jour dans la Spec 0.

## État (résumé — détail dans ETAT-ET-SUITE.md)

- **Fondations** ✅ · **Validateur** ✅ (17 invariants, harnais 10 000 seeds) · **darklua** ✅ · **CORE
  amendé v2.1** (playtest). **Carte ENTRAÎNEMENT jouable** ✅ : porter tout objet (endurance) → déposer ;
  **sprint** ; **orbes** ; **relief** ; **portage à deux** (aura, `R-GD-15`) ; **chute → BLESSÉ (rampe) →
  kits ×2 / réanimation auto+allié (`R-GD-16/17/48/74`) → mort** ; Danger 0→5 → effondrement → écran de fin.
  Menu validable clavier ET manette. Bac à sable = banc de test → **respawn actif** (no-respawn réservé au
  mode « Jouer »).
- **Reste** : calibrage feel ; **boussole** (`R-GD-58`) ; **mode « Jouer »** (vraie boucle
  PREPARATION→EXPEDITION→SCORING + mécanismes géométrie + spectateur, bouton désactivé) ;
  **Atelier/générateur** (validateur déjà prêt) ; Contenu/3D, Compétition, Méta. → `ETAT-ET-SUITE.md`.
- **95 tests verts** (cœurs purs ; le runtime est jugé humain en Studio).
- **Pièges** : `darklua` n'efface pas sa sortie (le build la nettoie — rebuild après rename/delete) ;
  Studio ne recharge pas un `.rbxl` ouvert (fermer/rouvrir). `InventoryService` (sac) supprimé en v2.1.
