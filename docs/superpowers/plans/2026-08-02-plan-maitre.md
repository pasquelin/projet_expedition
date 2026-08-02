# Plan maître — PROJET EXPEDITION

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans pour exécuter chaque plan de bloc tâche par tâche.
> **Rôle :** ce document orchestre l'ensemble. Il ne contient pas de code : il ordonne les blocs,
> pose les **jalons de test** (dont ceux qui reviennent à l'humain) et dit **quand** étendre chaque
> plan de bloc au niveau étape.

**Goal :** livrer PROJET EXPEDITION (jeu d'extraction coopératif Roblox) de façon que la prochaine
session de code exécute les plans clé en main et que le propriétaire n'ait qu'à **tester**.

**Architecture :** monorepo Luau (Rojo + Lune + Wally), code pur partagé runtime/atelier
(`Declarations/` data-driven + `Validator/` pur), autorité serveur, 3D greybox par builders derrière
une couture `Model→MeshPart`. Voir Spec 0.

**Tech Stack :** Luau `--!strict`, rokit (rojo/lune/wally/stylua/selene/luau-lsp), jest-lua (tests).

## Global Constraints (héritées de toutes les specs)

- **Pureté zones pures** (`Validator/`, `atelier/`) : pas de `pairs` (`R-RBX-03`/`VC-34`), pas de
  `game`/`workspace`/`Instance`/`task` (`VC-53`/`R-AT-22`), pas de `math.random` (`R-RBX-02`) — imposé
  par selene std `expedition-pure` (Spec 0 § 5).
- **Déterminisme** : `ipairs` sur listes ordonnées, tables associatives jamais itérées,
  `Random.new(seed)` exclusif, file BFS par index croissant (`VC-33`).
- **Autorité serveur** de tout ce qui touche score/butin/Danger (`R-GD-19`, `R-RBX-11`).
- **Data-driven** : toute valeur normative dans `Declarations/` (`R-EN-16`, `VC-26`) ; aucun
  `[À CALIBRER]` en dur.
- **TDD + commits fréquents** : chaque tâche = test qui échoue → impl minimale → test vert → commit.
- **CI verte** = `lune run tools/ci` (selene → stylua --check → jest-lua) avant de clore un bloc.
- **Traçabilité** : chaque module cite en en-tête les identifiants du doc qu'il implémente (`P8`).

---

## Ordre des phases

L'ordre suit `§ 58` du doc, avec le validateur avancé tôt (indépendant, prouvable — `Annexe H.3`).
Chaque phase produit un logiciel **testable seul**.

| Phase | Bloc | Plan | Type de plan | Porte de fin |
|---|---|---|---|---|
| **F** | Fondations | `2026-08-02-plan-fondations.md` | ✅ complet bite-sized | CI verte sur squelette (Spec 0 § 12) |
| **1** | Validateur | `2026-08-02-plan-validateur.md` | ✅ complet bite-sized | Harnais 10 000 seeds synthétiques, 0 violation, 0 `Part` (`VC-55`) |
| **2** | `P0` carte manuelle | `2026-08-02-plan-p0.md` | découpage de tâches | **Playtest 4 joueurs + 5 questions** (`R-GD-80/81`) — porte **humaine** |
| **3** | `MVP-1` runtime | `2026-08-02-plan-mvp1.md` | découpage de tâches | Effondrement de pont refusé + invariant nommé (§ 55) |
| **4** | `MVP-2` atelier | `2026-08-02-plan-mvp2-atelier.md` | découpage de tâches | 10 000 seeds réelles OK + carte publiée < 30 min humaines (§ 56) |
| **5** | Contenu & 3D | `2026-08-02-plan-contenu-3d.md` | découpage de tâches | Linter de module vert ; catalogue greybox jouable |
| **6** | Bibliothèque & compétition | `2026-08-02-plan-competition.md` | découpage de tâches | Suite compétition verte + barème simulé (`R-CO-62`) |
| **7** | Progression méta | `2026-08-02-plan-meta.md` | découpage de tâches | Frontière `R-CO-66` prouvée inviolable |

> **Amendements préalables.** Avant les phases 4-5, faire ratifier `AMENDEMENTS-CORE-proposes.md`
> (enums de contenu, nommage thème/archétypes) et replier dans `EXPEDITION_CORE.md` + changelog.

## Dépendances entre blocs

```
F ──> 1 (Validateur)
 │       │
 │       ├──> 3 (MVP-1 runtime)  ──> 6 (Compétition)
 │       └──> 4 (Atelier)  <── 5 (Contenu & format module)
 └──> 2 (P0)  ──(porte humaine fun)──> 3
                                        6 ──> 7 (Méta, dernier)
```

- **1 (Validateur)** ne dépend que de F ; peut être bâti **en parallèle** de 2 (`P0`).
- **2 (`P0`)** ne dépend que de F (scripté, sans validateur ni state model) ; sa **porte est humaine**.
- **3** dépend de 1 et de la géométrie/carte de 2.
- **5** (format de module) est requis par **4** (le générateur consomme les modules).
- **4** dépend de 1 et 5 ; rebranche le harnais de 1 sur le vrai générateur.
- **6** dépend de 3 (état de course) et 4 (snapshot + `maxExtractableValue`).
- **7** est le dernier (`R-GD-78`).

## Jalons de test pour le propriétaire (ce que TU testes)

1. **Après F** : rien à tester à la main — CI verte suffit.
2. **Après 1** : rien à tester à la main — harnais + jest-lua verts prouvent le validateur.
3. **Après 2 (`P0`)** : **le grand test.** Playtest à 4. Les 5 questions du § 54.2. Décision
   `R-GD-81` (continuer / reconcevoir / arrêter). **C'est le point de vérité du projet.**
4. **Après 3** : vérifier en Studio qu'un effondrement dangereux est refusé et que Danger 2→4 change
   le comportement (`R-GD-75`).
5. **Après 4** : lancer `lune run atelier/cli/harness` ; relire quelques cartes générées ; publier.
6. **Après 6** : vérifier classements/tentatives sur un serveur de test Roblox (spikes T-07/T-08).

## Comment étendre un plan « découpage de tâches » au niveau étape

Les plans 2-7 listent, par tâche : fichiers, interfaces (consomme/produit), cibles de test, points
de commit, critères de sortie. Le **code au niveau étape** (test littéral + impl) s'écrit **au moment
d'exécuter la tâche**, parce qu'il dépend des API réelles construites dans les blocs précédents.
Procédure d'exécution (par la session de code) :

1. Ouvrir le plan de bloc + le spec correspondant + les modules déjà construits dont il dépend.
2. Pour chaque tâche, appliquer le cycle TDD de la Global Constraints : test qui échoue → impl → vert
   → commit, en s'appuyant sur les interfaces « Consomme/Produit » déclarées dans la tâche.
3. Clore le bloc quand sa porte de fin (tableau ci-dessus) est atteinte et la CI verte.

> **Pourquoi pas tout le code maintenant :** écrire le test/impl littéral d'un service qui appelle
> `Validator.validate(...)` ou `StateReducer.simulate(...)` **avant** que ces signatures ne soient
> figées par les blocs 1/3 produirait du code qui dérive. Les interfaces sont figées dans les specs
> et rappelées dans chaque tâche ; le code littéral est écrit contre l'API réelle, pas devinée.

## Spikes à lever (Annexe F) et où

| Spike | Sujet | Bloc |
|---|---|---|
| `T-02` | Contrôleur d'escalade / échelle | 2 (`P0`) |
| `T-03` | Ascenseur ancré CFrame avec joueur dessus | 2 (`P0`) |
| `T-10` | **Sensation du portage lourd — priorité absolue** | 2 (`P0`) |
| `T-01` | Implémentation de l'eau (scriptée en 2/3, vraie en 4) | 4 |
| `T-04` | Pathfinding de couloir sur grille 3D | 4 |
| `T-11` | Runtime Lune + shim `Random.new(seed)` | 4 |
| `T-05` | Coût de `StreamingEnabled` mobile bas de gamme | avant V1 (5/12) |
| `T-07` | Taille snapshot vs limites DataStore | 6 |
| `T-08` | Budgets `OrderedDataStore` heures de pointe | 6 |
| `T-09` | Chaîne de publication < 1 h humaine | 4 |
```
