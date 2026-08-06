# Prompt — Camp + retour Hub (abandon) + extraction sur toutes les cartes

> À coller dans une nouvelle session Claude Code. Contexte : lire d'abord `docs/EXPEDITION_CORE.md`
> (source de vérité design) et `docs/ETAT-ET-SUITE.md`, puis le catalogue de couture du `README.md`
> (§ « Éditer une carte »).

## Contexte / constat (audit `.rbxm` déjà fait)

Toutes les cartes de match (hors `Hub` et `Preparation`) **manquent de couture** :

- **Camp** : `0/13` cartes ont un `SpawnLocation` OU une part `SpawnCamp`
  (`Config.CAMP_SEAM = "SpawnCamp"`). → à l'armement, `Games.arm` log
  `campCFrame NIL` (boussole sans camp + respawn générique). Cf. `ExpeditionStart.luau`
  (`getSpawns` : préfère les `SpawnLocation`, repli `SpawnCamp`).
- **Extraction** : `0/13` ont d'`ExitPortal` (BasePart-zone lue par `MatchResolver` :
  tous les vivants dessus, aucun blessé → fin en succès). Cf. README couture `ExitPortal`.
- **Retour Hub (abandon)** : seules `Entrainement, Map01, Map02, Map03` ont un `Model` `Portal`
  avec `Destination = "Hub"` ; `Map04..Map12` n'en ont aucun. **ET** rien ne câble ces portails
  côté serveur dans une carte de match : `PortalScan` n'est utilisé QUE par `HubPortals` (Hub) et
  `PrepFlow` (sas de prépa). Un `Portal→Hub` posé dans une carte de match est donc **inerte**.

## Couture (contrat asset↔code — à respecter, source unique)

- **Camp** = un ou plusieurs `SpawnLocation` (préféré, déjà bien placés/orientés) **ou** une BasePart
  nommée `SpawnCamp`. Sert : arrivée en expédition (`ExpeditionStart.placeAtCamp`), respawn
  (`PlayerStateService.respawnAtCamp`), cadrage spectateur (`SpectatorController`), et **boussole**
  (remote `Camp`).
- **Portail** (`PortalScan`) = un `Model` nommé **`Portal`**, attribut **`Destination`** (string non
  vide), enfant **`Ground`** (BasePart = déclencheur). Prefab : `Assets.Models.Portal`.
- **ExitPortal** = une BasePart-zone nommée `ExitPortal` (extraction succès, lue par `MatchResolver`).
- **Pivot** : toute carte `.rbxm` doit garder un `WorldPivotData` **centré sur sa bounding-box**
  (règle CLAUDE.md/README). Ne pas déplacer la géométrie.

## Objectif

1. **Camp sur chaque carte de match** (Entrainement + Map01..Map12) : ajouter une couture camp
   (au moins une `SpawnLocation` ou une part `SpawnCamp`) pour supprimer le warning et donner un
   camp à la boussole + un point de respawn. Placement libre (l'auteur repositionnera en Studio),
   mais **au-dessus du sol** (éviter spawn dans le vide) — viser le pivot + une hauteur raisonnable.
2. **Retour Hub = ABANDON** : d'abord **vérifier la règle exacte dans `EXPEDITION_CORE.md`** et
   `MatchEndCore.luau` (l'abandon a-t-il un score/conséquence ?). Puis :
   - **Contenu** : chaque carte de match porte un `Portal` (`Destination="Hub"`, enfant `Ground`)
     pour revenir au Hub.
   - **Câblage serveur** (nouveau) : un service qui, en EXPEDITION, scanne les `Portal` de la carte
     de la game (via `PortalScan`) et, quand un joueur marche sur le `Ground` d'un portail
     `Destination="Hub"`, exécute l'**abandon** : sortir le joueur de la game → retour Hub
     (réutiliser le chemin de `MatchReturn` : `IN_EXPEDITION_ATTR=false`, `RoleService.clear`,
     `sendPhaseTo LOBBY`, `LoadCharacter`), en respectant la sémantique par-game (ne pas fermer la
     game des autres si l'abandon est individuel — à trancher selon CORE : abandon solo vs. toute
     l'équipe).
3. **(Optionnel, même famille)** ajouter `ExitPortal` (extraction) sur chaque carte, puisque
   `0/13` en ont — sinon l'extraction succès est impossible. À confirmer avec le design.

## Outils / méthode

- **Édition des cartes** : deux voies.
  - **Studio + `lune run tools/save-maps -- --watch`** (recommandé pour un placement soigné) : on
    édite dans Studio, Ctrl+S réécrit tous les `assets/maps/*.rbxm`. Round-trip binaire prouvé fidèle.
  - **Script Lune** (`@lune/roblox` : `deserializeModel`/`serializeModel`, cf. `tools/save-maps.luau`)
    pour ajouter par lot une `SpawnCamp` + un `Portal→Hub` au pivot de chaque carte (placement
    grossier, l'auteur affine ensuite). Anchored, sans collision indésirable.
- **Mettre à jour le catalogue de couture du `README.md`** si un nouveau nom/comportement est
  introduit (règle CLAUDE.md : toute couture nouvelle DOIT y figurer).
- **Porte de qualité** : `lune run tools/ci` doit rester verte ; suivre TDD pour la logique serveur
  d'abandon (cœur pur si possible, décision testable).

## Garde-fous

- Autorité serveur pour l'abandon (le client ne fait que marcher sur le `Ground` ; le serveur décide).
- Ne pas casser les 4 cartes qui ont déjà un `Portal→Hub` (réutiliser, ne pas dupliquer).
- Zéro duplication : réutiliser `PortalScan`, `MatchReturn`, `StepTrigger` (touch+cooldown) plutôt
  que ré-écrire.
