# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Nature du dépôt

**PROJET EXPEDITION** — jeu d'extraction coopératif Roblox (Luau). Dossier :
`/Users/pasquelin/Applications/roblox/projet_expedition` (renommé depuis « PROJET EXPEDITION » ;
utilise les chemins avec `projet_expedition`). Dépôt git local.

Le projet a **dépassé la phase de conception** : il y a maintenant une base de code réelle (toolchain,
validateur complet, P0 partiel). Trois strates de vérité, dans cet ordre :

1. **`docs/EXPEDITION_CORE.md`** — la **source de vérité de DESIGN** (v2.0). Toute décision qui la
   contredit est invalide tant qu'elle n'est pas amendée. Système d'identifiants stables
   (`R-GD`, `R-EN`, `INV`, `VC`, `D`, `R-AT`, `R-MOD`, `R-RBX`, `R-CO`, `RC`…) — les citer en commentaire.
2. **`docs/superpowers/specs/`** — 8 specs d'exécution + `AMENDEMENTS-CORE-proposes.md`.
3. **`docs/superpowers/plans/`** — 9 plans d'implémentation (dont le **plan maître**).

> **Avant de continuer le dev, lire `docs/superpowers/ETAT-ET-SUITE.md`** : l'état exact (fait /
> reste), les décisions/déviations, et les prochaines étapes.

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
| `rojo serve default.project.json` | live-sync vers Studio (localhost:34872) |
| `lune run tools/build` | **build jouable** (pipeline darklua) → `build/ProjetExpedition.rbxl` |

**Un bloc n'est « fini » que si `lune run tools/ci` est vert.** Toujours `stylua src/ tests/ tools/`
avant la CI (un hook d'éditeur peut reformater — reformater puis relancer si `stylua --check` échoue).

## Lancer / tester le jeu

`lune run tools/build` puis ouvrir `build/ProjetExpedition.rbxl` dans Studio → **Play**. OU Studio + Baseplate +
plugin Rojo → **Connect** (le serveur `rojo serve` doit tourner) → **Play**. Au spawn : menu (Jouer /
Réglages) ; **M** rouvre le menu en jeu. La carte est un blockout greybox parcourable.

## Architecture (telle que construite)

Monorepo. **La géométrie 3D n'est pas la source de vérité** (`R-EN-09`) : la logique se décide sur des
graphes/données ; la géométrie est une représentation.

```
src/shared/            → ReplicatedStorage.Shared (pur, partagé)
  Declarations/        ★ data-driven : TOUTES les mécaniques en données (ZONE PURE)
  Types/               types Luau (contrat validateur §42 ; types P0)
  Validator/           ★ Partie VI COMPLÈTE : 17 invariants, pur, prouvé (ZONE PURE)
  P0Core/              cœurs purs P0 (charge, inventaire, états, kits, dépôt, danger, score)
  Models/              builders greybox (runtime : Build, P0Map)
src/server/            → ServerScriptService (autorité) : MapBootstrap.server
src/client/            → StarterPlayerScripts : Settings, CameraController, StartMenu
src/atelier/           → hors ligne (Lune) : Generator (à venir), Harness (ZONE PURE)
tests/                 → specs frktest (validator/, P0/)
tools/                 → ci.luau, run-tests.luau (Lune)
```

## Deux régimes de code — À NE PAS CONFONDRE

| | Code PUR (testé sous Lune) | Code RUNTIME (tourne dans Roblox) |
|---|---|---|
| Où | `Validator/`, `Declarations/`, `P0Core/`, `atelier/`, `tests/` | `server/`, `client/`, `Models/` |
| `require` | **alias** `@Shared/...`, `@DevPackages/...`, `@Tests/...` (résolus par `.luaurc`) | **instance** `require(script.Parent.X)` / `require(game.ReplicatedStorage.Shared...)` |
| selene | zones pures : `std = expedition-pure` (**deny**) via `selene.pure.toml` + `--config` (voir `tools/ci.luau` `PURE_ZONES`) | `std = roblox` (racine `selene.toml`) |
| Interdits | `pairs`, `game`, `workspace`, `Instance`, `task`, `math.random` (garde-fou de build) | rien de spécial |

> **`darklua` configuré** (`.darklua.json`, `seaofvoices/darklua` dans rokit). Le pipeline
> `lune run tools/build` (aussi appelé par la CI) fait `rojo sourcemap` → `darklua process`
> (`convert_require` path→roblox : `@Shared/...` → `require(script.Parent...:FindFirstChild(...))`) →
> `rojo build build.project.json` (arbre = `build/processed/`). Le runtime peut donc `require` les
> cœurs purs à alias `@Shared`. Les requires par instance déjà présents ne sont pas touchés.

## Conventions & garde-fous

- `--!strict` partout. Déterminisme dans les zones pures : `ipairs` sur listes ordonnées, tables
  associatives jamais itérées, file BFS par index (`VC-33`).
- Autorité serveur pour tout ce qui touche score/butin/Danger (`R-GD-19`, `R-RBX-11`).
- 3D : builders greybox `Anchored` (`R-RBX-09`) derrière une couture `Model→MeshPart` (remplacer une
  Part par un MeshPart ne touche aucune logique).
- **TDD + commits fréquents**, un commit par tâche.
- Framework de test : **frktest** (`itsfrank/frktest`), PAS jest-lua (incompatible Lune) — cf.
  décision S0-02 mise à jour dans la Spec 0.

## État (résumé — détail dans ETAT-ET-SUITE.md)

- **Fondations** ✅ · **Validateur** ✅ (17 invariants, harnais 10 000 seeds) · **darklua** ✅ (runtime
  consomme les cœurs `@Shared`) · **P0 boucle de jeu câblée** ✅ : ramasser (charge) → **porter la
  statue** (T-10) → déposer au camp → **Danger 0→5** + effondrement → extraction/mort → **écran de
  fin**. HUD + menu/caméra ✅.
- **Reste P0** (déféré, nécessite une greybox VERTICALE que la carte plate n'a pas) : escalade T-02,
  ascenseur T-03/eau/porte 1-sens, puits DROP_ONLY, Revive/DOWNED (aucun dégât en P0, S2-08), duo de
  portage, boussole/spectateur. **Porte réelle = playtest 4 joueurs (5 questions §54.2).** Détails +
  décision de scope : `ETAT-ET-SUITE.md`.
- **88 tests verts** (cœurs purs ; le runtime est jugé humain en Studio). Blocs suivants non commencés :
  MVP-1, Atelier, Contenu/3D, Compétition, Méta.
- Menu/réglages/caméra sont des **ajouts hors spec P0** (demande propriétaire ; accessibilité axe Y).
