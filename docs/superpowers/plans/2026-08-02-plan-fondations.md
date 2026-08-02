# Fondations — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommandé)
> ou superpowers:executing-plans pour exécuter ce plan tâche par tâche. Steps en `- [ ]`.

**Goal :** poser la chaîne d'outils, la structure du dépôt, les garde-fous selene et la CI, jusqu'à
une CI verte sur un squelette (Spec 0 § 12).

**Architecture :** monorepo Luau géré par rokit ; Rojo mappe `src/` vers le DataModel ; Lune exécute
tests et scripts hors ligne ; Wally fournit jest-lua ; selene applique des std personnalisées par zone.

**Tech Stack :** rokit, rojo 7, lune, wally, stylua, selene, luau-lsp, jest-lua.

## Global Constraints

- Zones pures (`src/shared/Validator/`, `src/atelier/`) : selene std `expedition-pure` — pas de
  `pairs`/`game`/`workspace`/`Instance`/`task`/`math.random` (`R-RBX-02/03`, `VC-34/53`, `R-AT-22`).
- `--!strict` dans tous les `.luau`. Commits fréquents. CI = `lune run tools/ci`.
- Réf. : Spec 0 (`docs/superpowers/specs/2026-08-02-architecture-fondations-design.md`).

## File Structure

- `rokit.toml` — toolchain épinglée.
- `wally.toml` — dépendances (jest-lua dev).
- `default.project.json` — mapping Rojo.
- `selene.toml`, `expedition-pure.yml`, `src/shared/Validator/selene.toml`, `src/atelier/selene.toml`.
- `stylua.toml`.
- `tools/ci.luau`, `tools/run-tests.luau`.
- `src/{shared,server,client,atelier}/…` squelettes + `tests/…` smoke tests.

---

### Task F1 : Installer la toolchain via rokit

**Files :** Create `rokit.toml`

- [ ] **Step 1 : Installer rokit** (une fois, hors dépôt)

Run : `curl -fsSL https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | sh`
puis rouvrir le terminal. Vérifier : `rokit --version`.

- [ ] **Step 2 : Ajouter les outils** (rokit épingle la dernière version compatible)

```bash
cd "PROJET EXPEDITION"
rokit init -y
rokit add rojo-rbx/rojo
rokit add lune-org/lune
rokit add UpliftGames/wally
rokit add JohnnyMorganz/StyLua
rokit add Kampfkarren/selene
rokit add JohnnyMorganz/luau-lsp
```

- [ ] **Step 3 : Installer et vérifier**

Run : `rokit install` puis `rojo --version && lune --version && wally --version && stylua --version && selene --version`
Expected : chaque commande affiche une version.

- [ ] **Step 4 : Commit**

```bash
git add rokit.toml && git commit -m "chore: toolchain via rokit (rojo, lune, wally, stylua, selene, luau-lsp)"
```

---

### Task F2 : Déclarer les dépendances Wally (jest-lua)

**Files :** Create `wally.toml`

- [ ] **Step 1 : Écrire `wally.toml`**

```toml
[package]
name = "gosecure/projet-expedition"
version = "0.1.0"
registry = "https://github.com/UpliftGames/wally-index"
realm = "shared"

[dev-dependencies]
Jest = "jsdotlua/jest@^3.10.0"
JestGlobals = "jsdotlua/jest-globals@^3.10.0"
```

- [ ] **Step 2 : Installer**

Run : `wally install`
Expected : dossier `Packages/` (ou `DevPackages/`) créé avec Jest.

- [ ] **Step 3 : Générer le sourcemap** (types pour luau-lsp)

Run : `rojo sourcemap default.project.json -o sourcemap.json` (après F4) — sinon différer à après F4.

- [ ] **Step 4 : Commit**

```bash
git add wally.toml && git commit -m "chore: dépendances Wally (jest-lua en dev)"
```

---

### Task F3 : Config selene + std de pureté par zone

**Files :** Create `selene.toml`, `expedition-pure.yml`, `src/shared/Validator/selene.toml`,
`src/atelier/selene.toml`

- [ ] **Step 1 : `selene.toml` racine**

```toml
std = "roblox"
exclude = ["Packages/**", "DevPackages/**", "ServerPackages/**"]
```

- [ ] **Step 2 : `expedition-pure.yml`** (std personnalisée — garde-fous data)

```yaml
base: roblox
name: expedition-pure
globals:
  game:        { removed: true }   # VC-53, R-AT-22
  workspace:   { removed: true }   # VC-53, R-AT-22
  Instance:    { removed: true }   # VC-53, R-AT-22
  task:        { removed: true }   # VC-03
  shared:      { removed: true }
  pairs:       { removed: true }   # R-RBX-03, VC-34
  math.random: { removed: true }   # R-RBX-02 → force Random.new(seed)
```

- [ ] **Step 3 : configs de zone pure**

`src/shared/Validator/selene.toml` et `src/atelier/selene.toml`, tous deux :
```toml
std = "expedition-pure"
```

- [ ] **Step 4 : Générer la std roblox épinglée**

Run : `selene generate-roblox-std` (produit `roblox.yml`).

- [ ] **Step 5 : Vérifier le garde-fou**

Créer temporairement `src/shared/Validator/_probe.luau` contenant `local x = pairs({})` puis :
Run : `selene src/shared/Validator`
Expected : **erreur** `incorrect_standard_library_use` sur `pairs`. Supprimer `_probe.luau`.

- [ ] **Step 6 : Commit**

```bash
git add selene.toml expedition-pure.yml roblox.yml src/shared/Validator/selene.toml src/atelier/selene.toml
git commit -m "chore: selene + std expedition-pure (garde-fous de pureté par zone)"
```

---

### Task F4 : Projet Rojo + structure `src/`

**Files :** Create `default.project.json`, squelettes `src/shared`, `src/server`, `src/client`

- [ ] **Step 1 : `default.project.json`**

```json
{
  "name": "ProjetExpedition",
  "tree": {
    "$className": "DataModel",
    "ReplicatedStorage": {
      "Shared": { "$path": "src/shared" },
      "Packages": { "$path": "Packages" }
    },
    "ServerScriptService": { "Server": { "$path": "src/server" } },
    "StarterPlayer": {
      "StarterPlayerScripts": { "Client": { "$path": "src/client" } }
    },
    "Workspace": { "$properties": { "StreamingEnabled": true } }
  }
}
```

- [ ] **Step 2 : squelettes typés + en-têtes de traçabilité**

`src/shared/init.luau` :
```lua
--!strict
-- PROJET EXPEDITION — racine Shared. Réf. Spec 0 (Architecture & Fondations).
return {}
```
Créer de même `src/server/init.luau`, `src/client/init.luau` (chacun `--!strict` + en-tête).

- [ ] **Step 3 : build de vérification**

Run : `rojo build default.project.json -o build/ProjetExpedition.rbxl`
Expected : le fichier `.rbxl` est produit sans erreur.

- [ ] **Step 4 : Commit**

```bash
git add default.project.json src/ && git commit -m "chore: projet Rojo + squelette src/{shared,server,client}"
```

---

### Task F5 : stylua + runner de tests jest-lua sous Lune

**Files :** Create `stylua.toml`, `tools/run-tests.luau`, `tests/smoke.spec.luau`

**Interfaces :**
- Produces : `tools/run-tests.luau` (exécutable par `lune run tools/run-tests`), convention de tests
  `*.spec.luau` avec l'API `describe`/`it`/`expect` de jest-lua.

- [ ] **Step 1 : `stylua.toml`**

```toml
column_width = 100
indent_type = "Tabs"
indent_width = 4
quote_style = "AutoPreferDouble"
```

- [ ] **Step 2 : premier test smoke**

`tests/smoke.spec.luau` :
```lua
--!strict
local JestGlobals = require("@DevPackages/JestGlobals")
local describe = JestGlobals.describe
local it = JestGlobals.it
local expect = JestGlobals.expect

describe("smoke", function()
	it("l'arithmétique fonctionne", function()
		expect(1 + 1).toBe(2)
	end)
end)
```

- [ ] **Step 3 : runner Lune**

`tools/run-tests.luau` — charge jest et exécute les `*.spec.luau`. Écrire selon l'API jest-lua
runCLI. Run : `lune run tools/run-tests`.
Expected : 1 test vert.

- [ ] **Step 4 : PORTE DE RISQUE — jest-lua sous Lune**

Si l'étape 3 échoue parce que jest-lua exige des API Roblox absentes de Lune : **basculer vers un
runner Lune-natif à API jest-compatible** (`frktest` ou `tiniest`), en **conservant** la convention
`describe/it/expect` et l'extension `*.spec.luau`, de sorte qu'aucun test futur ne change. Documenter
le choix retenu dans `tools/run-tests.luau` (en-tête) et dans Spec 0 § 10 (décision S0-02 précisée).
Expected après repli : `lune run tools/run-tests` → 1 test vert.

- [ ] **Step 5 : Commit**

```bash
git add stylua.toml tools/run-tests.luau tests/smoke.spec.luau
git commit -m "chore: stylua + runner de tests sous Lune (smoke vert)"
```

---

### Task F6 : Script CI unique

**Files :** Create `tools/ci.luau`

**Interfaces :**
- Consumes : `run-tests.luau`, `selene`, `stylua`.
- Produces : `lune run tools/ci` (enchaîne lint → format-check → tests ; code sortie ≠ 0 si échec).

- [ ] **Step 1 : `tools/ci.luau`**

Enchaîne, via `@lune/process` : `selene src/` → `stylua --check src/ tests/ tools/` →
`lune run tools/run-tests`. Chaque échec arrête et renvoie un code non nul.

- [ ] **Step 2 : Vérifier vert**

Run : `lune run tools/ci`
Expected : selene OK, stylua OK, 1 test vert, code de sortie 0.

- [ ] **Step 3 : Vérifier rouge** (garde-fou de la CI)

Introduire une faute de format dans `tests/smoke.spec.luau`, relancer `lune run tools/ci`.
Expected : stylua --check échoue, code ≠ 0. Corriger.

- [ ] **Step 4 : Commit**

```bash
git add tools/ci.luau && git commit -m "chore: CI unique (selene → stylua --check → tests)"
```

---

### Task F7 : `.gitignore` et squelette des zones pures

**Files :** Modify `.gitignore` ; Create `src/shared/Validator/init.luau`, `src/atelier/init.luau`,
`src/shared/Declarations/init.luau`, `src/shared/Types/init.luau`

- [ ] **Step 1 : compléter `.gitignore`** (ajouter si absent)

```
/sourcemap.json
/Packages/
/DevPackages/
/build/
```

- [ ] **Step 2 : squelettes des zones pures** (chaque `init.luau` : `--!strict` + en-tête traçabilité)

`src/shared/Validator/init.luau`, `src/atelier/init.luau`, `src/shared/Declarations/init.luau`,
`src/shared/Types/init.luau` — chacun `return {}` avec un commentaire citant la Spec concernée.

- [ ] **Step 3 : Vérifier selene sur zones pures**

Run : `selene src/shared/Validator src/atelier`
Expected : 0 erreur (les squelettes n'utilisent aucun global interdit).

- [ ] **Step 4 : Commit**

```bash
git add .gitignore src/ && git commit -m "chore: .gitignore + squelettes zones pures (Validator, atelier, Declarations, Types)"
```

---

## Self-Review (couverture Spec 0 § 12)

1. `rokit install` → toute la toolchain (F1) ✅
2. `wally install` → jest-lua (F2) ✅
3. `rojo build` → lieu chargeable (F4) ✅
4. `selene src/` passe, y compris std pures (F3, F7) ✅
5. `stylua --check` passe (F5, F6) ✅
6. `lune run tools/ci` → suite smoke verte (F5, F6) ✅
7. Arborescence § 4 + squelettes typés + en-têtes (F4, F7) ✅

## Critère de sortie du bloc

`lune run tools/ci` **vert** sur une machine vierge après clonage + `rokit install` + `wally install`.
Le bloc est alors prêt : la phase 1 (Validateur) peut commencer.
