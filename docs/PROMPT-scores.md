# Prompt de session — GESTION DU SCORE (score, XP/Level, stats, classements)

> À lire avec `CLAUDE.md`, `docs/EXPEDITION_CORE.md` (§10, §9, §8, §1.4) et `docs/ETAT-ET-SUITE.md`.
> Tous les constats ci-dessous ont été **vérifiés dans le code** à la fin de la session « boucle de sortie ».

---

## 1. État constaté (à ne pas re-auditer, c'est mesuré)

**Ce qui existe et marche**

- `ScoreService` calcule en phase `SCORING` et diffuse un récap **aux membres de la game**
  (`Games.fireToGame("Score", …)`), jamais à tout le serveur.
- L'écran de fin (`Hud.showEndScreen`) affiche issue + sécurisé + morts + total, dans **son propre
  `ScreenGui`** (`DisplayOrder 6`, `ResetOnSpawn=false`) : il **survit au retour au Hub**, où le joueur le
  ferme (croix du kit ou Rond manette).
- `SecuredStore` tient le butin d'équipe par game (`g.secured`), alimenté par le **coffre**
  (`ExtractionChest/Ground`, tag `DepositVolume` → `DepositService`).
- `MatchIssue.countsScore` : seule l'issue `EXTRACTION` fait compter le butin. Vérifié en playtest.

**Les trous, précisément**

1. **`ScoreCore` n'est pas branché.** `src/shared/Core/ScoreCore.luau` (pur, testé) sait faire
   `sécurisé + relique − morts×MALUS_MORT`, bonus `PERFECT ×1.25` / `HEROIC +6000`
   (`ScoreConstants`). `ScoreService.luau:24` fait **`total = if countsScore then g.secured else 0`** —
   le cœur pur n'est appelé **nulle part** en runtime. Les morts sont transmises pour info
   (`deathPenalty = deaths`, un COMPTE, pas un malus) : le récap ment donc sur le nom du champ.
2. **Zéro persistance.** Aucun `DataStore` dans tout `src/` (`grep` : 0 résultat). Rien ne survit à la
   partie : pas d'XP, pas de total joueur, pas d'historique.
3. **Pas d'XP / Level** alors que le CORE §9 en fait la **condition d'accès aux mondes** (« Map 12 =
   200 XP ») et §8 liste `XP requise` comme config par map. Aucun attribut de carte, aucun contrôle au
   portail du Hub.
4. **Pas de télémétrie.** CORE §10 arrête la liste des données à collecter (meilleur butin, meilleur
   temps, parties jouées, rôle le plus joué, morts, agrégées jour/semaine) : rien n'est écrit.
5. **Pas de zone de score au Hub** (roadmap CORE PARTIE IV, ligne non cochée) — l'écran de fin existe,
   le panneau du Hub non.
6. **Reliques** : `LootTable` a `relic`, mais le dépôt **détruit** l'objet ; il n'existe aucun état
   « CE joueur a rapporté CETTE relique ». Le musée (§9, « le pilier ») n'a donc pas de source.

---

> ⛔ **L'ENTRAÎNEMENT NE COMPTE NULLE PART** (CORE §11 : « non classée »). Aucun score, aucune XP, aucune
> statistique ne doit sortir d'une partie jouée sur la carte d'entraînement. Le jeu compte **12 mondes**.

## 2. À trancher avec le propriétaire AVANT de coder

Ces choix changent l'architecture, pas seulement des valeurs :

1. **Le score compte-t-il les morts ?** Aujourd'hui non (le champ existe mais vaut 0). Le CORE §3.4
   prévoit `−3000` par mort. Brancher `ScoreCore` le réactive : à confirmer, sinon on garde
   `ScoreConstants.MALUS_MORT = 0` et on le dit explicitement.
2. **Bonus PERFECT / HEROIC** : sur quelles conditions ? `ScoreCore` les implémente, rien ne les
   déclenche (`result` vaut toujours `NORMAL`). Candidats : PERFECT = personne n'est mort ; HEROIC =
   sortie avec moins de N secondes au chrono. **Garde-fou CORE §10** : « un joueur DOIT pouvoir
   expliquer pourquoi une course a mieux valu qu'une autre » — si on n'y arrive pas en une phrase, on
   simplifie.
3. **Score individuel ou d'équipe ?** Le butin est aujourd'hui **collectif** (`g.secured`) et le récap
   est le même pour tous. Un classement par joueur (§10) suppose une part individuelle : soit on
   crédite chacun de ce qu'il a **déposé** (il faudrait rétablir l'ardoise par joueur, retirée cette
   session), soit tout le monde touche le total d'équipe. **À décider avant la persistance.**
4. **L'XP est-elle le score, ou une monnaie distincte ?** CORE §9 : « le joueur accumule de l'XP en
   **déposant du butin** » et « l'XP ne sert **qu'à** débloquer l'accès aux mondes — ce n'est pas un
   buff ». Le plus simple : `XP += butin déposé validé` (donc XP = score cumulé). À confirmer.
5. **Que fait-on d'une partie perdue ?** Actuellement total 0. Le CORE §1.4 est clair pour le SCORE ;
   mais l'XP suit-elle la même règle (0 XP si on ne sort pas) ? Conséquence de design : mourir devient
   doublement punitif.

---

## 3. Plan proposé (ordre conseillé, TDD, ⛔ zéro duplication)

**A. Brancher le cœur pur existant** (petit, immédiat, sans persistance)
`ScoreService` appelle `ScoreCore.compute` au lieu de son calcul en ligne ; `result` dérivé de l'issue
et des morts ; le récap transmet le vrai `deathPenalty`. Tests : `tests/cores/cores.spec.luau` couvre
déjà `ScoreCore` — ajouter les cas de **dérivation de `result`** dans un cœur pur, pas dans le service.

**B. Persistance joueur** (`ProfileStore`-like maison ou `DataStoreService` direct)
- Un module serveur unique `ProfileStore`/`PlayerData` (autorité serveur, R-GD-19) : chargement au
  `PlayerAdded`, sauvegarde au `PlayerRemoving` **et** au `BindToClose`, avec `pcall` + retries.
- Contenu minimal : `xp`, `totalScore`, `runs`, `deaths`, `bestRun`, `roleCounts`.
- ⚠️ En Studio, les DataStores exigent **Game Settings → Security → Enable Studio Access to API
  Services**. Sans ça, tout `pcall` échoue silencieusement : prévoir un **repli mémoire** en Studio et
  un `warn` clair, sinon la session de dev ment.
- Le cœur des règles (que gagne-t-on, comment l'XP monte) va dans un **cœur pur** testable
  (`ProgressionCore`), le module runtime ne fait que lire/écrire.

**C. XP → accès aux mondes** (CORE §9/§8)
- Attribut `XPRequise` sur le Model de la carte (à côté de `Chrono` et `Vies`, mêmes défauts sûrs).
- Contrôle **au portail du Hub** (`HubPortals` → `HubGateway`) : refus + message localisé si le Level
  est insuffisant. ⛔ décision serveur, jamais côté client.
- MapCatalog porte déjà les 12 mondes : y ajouter l'XP requise **ou** la lire sur la carte, pas les deux.

**D. Zone de score du Hub** (CORE §10, roadmap)
Panneau dans le Hub affichant le total du joueur / son Level / son meilleur run.
⛔ **Kit acheté obligatoire** (`Theme`, `UiTemplate`) — aucune GUI bricolée.

**E. Télémétrie + classements** (le plus ouvert, à faire en dernier)
CORE §10 : les **données à collecter sont arrêtées**, la **formule de classement ne l'est pas**.
Commencer par écrire les données (agrégats jour/semaine), trancher le classement ensuite.

---

## 4. Pièges de ce dépôt (coûteux si oubliés)

- **Les cartes ne sont plus live-syncées.** `./tools/dev` sert `dev.project.json` (code seul). Une carte
  modifiée dans un fichier n'apparaît **pas** dans la place : il faut la pousser via le MCP Roblox Studio
  (`import_rbxm`), ou rouvrir la place. Dans l'autre sens, **`Ctrl+S` suffit** : `save-maps --watch`
  réécrit `assets/maps/*.rbxm` tout seul.
- **Rojo se déconnecte au playtest.** Après chaque `Play`, vérifier que le plugin est reconnecté, sinon
  le code testé est périmé (ça s'est produit deux fois cette session, dont une où la vérification portait
  sur du code jamais synchronisé).
- **Un agent ne peut pas faire `Ctrl+S`.** Toute édition de carte faite dans Studio est perdue au
  rechargement tant que le propriétaire n'a pas sauvegardé.
- La porte de qualité reste `stylua src/ tests/ tools/` puis **`lune run tools/ci`** verte, un commit par
  tâche.

---

## 5. Dette connue, à traiter dans cette session ou à planifier

- **Le CORE n'est pas amendé** alors que le code a changé de règles (décisions propriétaire) :
  §1.4 / §3 disent encore « extraction d'équipe, tous les vivants ensemble » et « dépôt **au camp** »,
  l'Annexe D liste « extraction individuelle volontaire » parmi les mécaniques **supprimées**, et §3
  décrit la sortie comme un portail où l'équipe se regroupe. Le code fait désormais : sortie
  **individuelle** par le portail, dépôt **au coffre**, dernier sorti qui clôt la partie.
  ⚠️ Règle du projet : une décision qui contredit le CORE est invalide tant qu'il n'est pas amendé.
  **C'est le premier chantier à ouvrir**, avant d'empiler du score par-dessus.
- **`PortalService.arrivalCFrame` pose encore le joueur +5 studs au-dessus** (`ARRIVAL_LIFT`), alors que
  `ExpeditionStart.campSpawns` le pose pieds au sol : arriver par un portail (prépa, retour) fait donc
  toujours tomber. Les deux chemins devraient converger sur une seule fonction publique.
- **`Chrono` / `Vies` ne sont posés sur aucune carte** : toutes tournent sur les défauts (600 s, 3 vies).
- **Contenu** : chaque carte de match n'a **qu'un `Loot_*`** et **aucune `Orb_*`**.
- Pivots décalés (antérieurs) : Hub, Map03, Map05, Map06 (jusqu'à 241 studs) et 3,5 studs sur Map11.
- `dev.project.json` est une copie de `build.project.json` moins `Workspace.Maps` (bloc `Lighting` en
  triple avec `default.project.json`) — à générer plutôt qu'à maintenir à la main.
- `PrepFlow` garde un cooldown de portail à `1` en dur alors que Hub et sortie partagent
  `Config.Expedition.PORTAL_COOLDOWN` ; `PrepFlow.departTo` refait à la main la séquence de
  `MatchReturn.returnPlayer`.
- `map.rbxl` n'est pas versionné alors que les cartes vivent maintenant dedans.
