# État courant & reprise

> **Fichier léger, écrasé à chaque session** (on n'empile plus l'historique — il est dans git). Le
> **« quoi fait / quoi reste »** vit dans la **roadmap** du CORE : `docs/EXPEDITION_CORE.md` § PARTIE IV.
> À lire en premier avec `CLAUDE.md`.

---

## Focus courant (2026-08-04)

**Le CORE vient d'être refondu** (grande simplification : plus de procédural, plus de modèle
d'états/validateur, plus d'ennemis ni d'effondrement ; fin par **portail de sortie**, **rôles**, **reliques**,
**stats/classements**). La roadmap à cocher est dans le CORE (PARTIE IV). `docs/superpowers/` (specs/plans
de l'ancienne vision) a été **supprimé** — l'historique reste dans git.

**Prochain gros chantier** (le propriétaire tranche l'ordre) : **brancher la vraie boucle EXPEDITION** à
l'arrivée sur un monde — chrono + Danger + budget de vies + **fin de partie 3 issues** (extraction équipe /
anéantissement / chrono) + **portail de sortie**. Voir la section « Boucle de jeu » de la roadmap.

**Déjà en place** : Hub + 12 mondes + Entraînement + Préparation (portails + sas), gameplay bac à sable
(portage universel, 3 barres, aura, dépôt zone, sprint, BLESSÉ/kits), bibliothèque de contenu de base.

---

## Workflow

```bash
export PATH="$HOME/.rokit/bin:$PATH"     # si outils introuvables
./tools/dev                              # DÉV LIVE (défaut) : watch + rojo serve → Studio « Connect »
```

- **NE PAS lancer `lune run tools/build`** pendant que `./tools/dev` tourne (il efface `.build/processed`
  que le watch utilise). Pour valider : `stylua src/ tests/ tools/` + `selene src/` (+ zones pures) +
  `lune run tools/run-tests` + `darklua process src/<zone> <scratch>` (garde-fou requires).
- **Un commit par tâche.** Assets `.rbxm`/`.rbxmx` édités via **Lune** (`roblox.serialize/deserializeModel`).

## Règles absolues (le propriétaire y tient)

1. **Le propriétaire édite en MODE ÉDITION** → toute modif visuelle **bakée dans l'asset**, jamais
   runtime-only (sinon invisible en édition).
2. **Non destructif** : ne jamais détruire la déco / le contenu du pack ; backup + confirmer avant tout
   destructif ; **une chose à la fois**, vérifier en Studio.
3. **Ne pas toucher** `Galaxy` / `SpacePortal` / `EpicPortal`.
4. **Ne pas gaspiller de tokens** : agir quand l'info suffit ; **proposer avant** de générer un asset lourd.

## Pièges Lune / Rojo (assets)

- Lune **ne relit pas** `WorldPivot`/`Anchored` (mais les **écrit**) → vérifier via sérialisation XML + grep.
- Lune **ne peut pas ÉCRASER** un `WorldPivot` déjà posé → pour corriger un pivot, **rebuild fresh**.
- **Extension ≠ format** : `serializeModel(m, true)` = XML (`.rbxmx`), `false` = binaire (`.rbxm`).
- **Rojo ne DÉPLACE PAS** une instance déjà synchronisée quand le fichier change → supprimer dans Studio,
  puis Disconnect/Connect (Rojo la recrée du fichier).
- Prefabs : **recentrés à l'origine, pivot au centre**. Cartes : `WorldPivotData` **centré** (jamais `(0,0,0)`).
