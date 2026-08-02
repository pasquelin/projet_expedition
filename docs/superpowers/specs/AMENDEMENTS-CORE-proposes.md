# Amendements proposés à `EXPEDITION_CORE.md`

> **Statut :** proposé, **en attente de ratification** · **Date :** 2026-08-02
> **Origine :** points surfacés pendant la rédaction des specs d'exécution (Specs 0-7).
> **Procédure :** conformément au § 0.4 du doc cœur, toute modification passe par une entrée au
> changelog (Annexe G) avec date et motif. **La source de vérité verrouillée n'est pas éditée
> unilatéralement.** Ce fichier rassemble les amendements nécessaires pour rendre les specs
> exécutables ; une fois ratifiés, ils seront repliés dans `EXPEDITION_CORE.md` avec l'entrée de
> changelog correspondante.

Aucun de ces amendements ne modifie un invariant, un contrat de module ou le contrat du validateur ;
ce sont des ajouts de contenu et des calibrages. Ils n'imposent donc **pas** de version majeure
(§ 0.4, point 3), mais bien une entrée de changelog.

---

## A1 — Trois enums de contenu à ajouter à l'Annexe B (`R-EN-52`)

**Motif :** le format de module auto-descriptif (§ 31) référence des `MechanismSlots`, `HazardSlots`
et `EnemySlots` typés, mais leurs types n'existent pas encore comme enums fermés en Annexe B. Les
familles sont pourtant déjà nommées en prose dans le doc (§ 9.4, § 10, § 11, § 25.2). Il s'agit de
**formaliser** ces noms en enums fermés (`R-EN-38` exige des attributs de slot bornés et data-driven).

Ajouts proposés à l'Annexe B :

```lua
-- Type de mécanisme global (§ 9.4 catalogue V1)
MechanismKind = "WATER_VALVE" | "ELEVATOR" | "BRIDGE" | "COUNTERWEIGHT" | "SYMBOLS"

-- Famille de piège (§ 10, tableau des familles V1)
HazardFamily = "BREAKING_TILES" | "SPIKES" | "ARROWS" | "FALLING_BLOCKS" | "BOULDER" | "ROCKFALL"

-- Famille d'ennemi (§ 11 + § 25.2 : GUARDIAN, AQUATIC ; + boss § 11)
EnemyFamily = "GUARDIAN" | "AQUATIC" | "BOSS"
```

**Impact :** encodés dans `Declarations/Enums.luau` ; consommés par Spec 5 (contenu) et Spec 4
(générateur). Aucun impact runtime (le validateur ne lit pas ces familles).

---

## A2 — Nommer le thème V1 et les deux archétypes

**Motif :** le doc fixe « 1 seul thème » (`R-GD-25`) et « 2 archétypes » (§ 57.1) sans les nommer.
La Spec 5 doit trancher pour être exécutable. Choix proposé (par défaut, **à confirmer**) :

| Élément | Valeur proposée | Source |
|---|---|---|
| Thème V1 | `MAYA` (Temple maya) | Backlog de thèmes, § 7.1 (1ᵉʳ de la liste) |
| Archétype 1 | `FLOODED_TEMPLE` | Déjà nommé et détaillé au doc (§ 7.3, § 25.2) |
| Archétype 2 | `MECHANICAL_TRAPS` | Déjà nommé au doc (§ 7.3) |

**Impact :** `Declarations/Archetypes.luau`. Purement éditorial (`Q-01` note que le nom commercial
est sans effet sur l'architecture) ; réversible tant que le contenu n'est pas produit en volume.

---

## A3 — Compléter la table de trésors : le sarcophage (§ 12)

**Motif :** le doc cite le « sarcophage » comme exemple d'objet `HEAVY` (`R-GD-13`) mais la table de
référence § 12 ne lui donne ni valeur ni poids. La Spec 5 le liste dans le catalogue.

Ligne proposée (valeurs `[À CALIBRER]`, cohérentes avec statue 2 000 et coffre 5 000) :

| Objet | Classe | Valeur | Poids |
|---|---|---|---|
| Sarcophage | `HEAVY` | 3 500 | — |

**Impact :** `Declarations/LootTable.luau`. Calibrage, sans effet structurel.

---

## A4 — Consigner les défauts de calibrage de la grille de placement (§ 26)

**Motif :** le placement 3D (§ 26) suppose « une grille 3D à pas fixe » et « des étages discrets »
(`R-EN-41`) sans valeurs. La Spec 5 pose des défauts pour être exécutable.

| Constante | Valeur de départ `[À CALIBRER]` | Rôle |
|---|---|---|
| `GRID_STEP` | 4 studs | Pas de la grille de placement |
| `FLOOR_HEIGHT` | 12 studs | Hauteur d'un étage discret |

**Impact :** `Declarations/GridConfig.luau`. Calibrage pur, ajustable par playtest/atelier.

---

## Entrée de changelog proposée (à ajouter en Annexe G une fois ratifié)

| Version | Date | Modification |
|---|---|---|
| `2.1` | (à définir) | **Amendements de préparation d'exécution.** (A1) Formalisation en Annexe B de trois enums de contenu déjà nommés en prose : `MechanismKind`, `HazardFamily`, `EnemyFamily`. (A2) Nommage du thème V1 (`MAYA`) et des deux archétypes (`FLOODED_TEMPLE`, `MECHANICAL_TRAPS`). (A3) Ajout du sarcophage à la table de trésors § 12. (A4) Défauts de calibrage `GRID_STEP` / `FLOOR_HEIGHT` pour le placement § 26. Aucun invariant, contrat de module ou contrat de validateur modifié. |

---

# Amendements de GAMEPLAY (playtest propriétaire, 2026-08-02)

> **⚠️ Portée plus large que A1-A4.** Ces amendements **modifient des règles de gameplay du CORE**
> (R-GD-10/13/14) et **ajoutent un système de mouvement à ressources**. Décidés par le propriétaire
> (concepteur) au playtest du bac à sable PREPARATION. Contrairement à A1-A4, ils ne sont pas de simple
> calibrage : ils **changent le modèle d'interaction et de portage**. À ce titre ils justifient une
> **version majeure** (§ 0.4) une fois ratifiés. Implémentés d'abord dans le runtime P0/PREPARATION,
> à replier dans le CORE à la ratification.

## A5 — Portage universel du butin (remplace « sac » pour LIGHT/MEDIUM)

**Motif :** le propriétaire veut que **tout objet de butin se porte en main** (petit comme grand),
un à la fois, pour matérialiser physiquement les allers-retours (§ 2.4). Cela **remplace** le sac à
poids de `R-GD-13/14` pour les classes `LIGHT`/`MEDIUM`.

- Tout objet de butin (`LIGHT`/`MEDIUM`/`HEAVY`/`RELIC`) est **porté en main**, pris avec une **touche
  maintenue** (ProximityPrompt hold), **un objet à la fois**, **lâchable** à tout moment.
- Il n'y a **plus de sac** ni de capacité en poids `R-GD-10/11` : la contrainte logistique passe de
  « poids dans le sac » à « **un objet occupe les mains + coûte de l'endurance** » (voir A6).
- `HEAVY` conserve ses restrictions de traversée (escalade/nage interdites, R-GD-13) ; le portage à
  deux reste un bonus jamais un verrou (R-GD-15).

**Impact CORE :** réécrit `R-GD-10`, `R-GD-13`, `R-GD-14` (§ 4.2/4.3). **Impact runtime :**
`CarryService` devient le porteur universel ; `InventoryCore`/`InventoryService` (sac) **retirés** de
la boucle ; le score compte la **valeur sécurisée** au dépôt (inchangé, R-GD-07).

## A6 — Système de mouvement à ressources : barres Vitesse + Endurance

**Motif :** le propriétaire veut un mouvement « arcade » à ressources, en plus de la Vie.

- **Trois barres HUD** : **Vie** (PV, §4.4) · **Vitesse** · **Endurance** (0-100 `[À CALIBRER]`).
- **Vitesse** : le **sprint** (Maj / L3) la **consomme** ; elle **remonte** avec le temps et via des
  **items de vitesse**. Sprint **impossible si Vitesse = 0**.
- **Endurance** : **remonte** seule (repos) et via des **items d'endurance** ; elle **se vide en
  portant** un objet (coût proportionnel au poids de l'objet). Porter **impossible si Endurance = 0**
  (et lâche forcé si elle tombe à 0 en portant) → c'est **la nouvelle contrainte des allers-retours**
  (remplace le poids-sac de A5).

**Rapport au CORE :** cohérent avec « endurance réduite » sous charge (l.262) mais la **formalise en
barre**. **Nouveau** : la barre Vitesse (le CORE n'a pas de ressource de vitesse). Ne touche aucun
invariant ni le score officiel (respecte R-GD-65 : c'est une mécanique **en course**, pas de la
progression méta).

**Impact runtime :** `StatsService` (autorité serveur des barres, régénération, drain), `MovementAuthority`
(sprint gouverné par Vitesse ; portage gouverné par Endurance), HUD 3 barres.

## A7 — Consommables ramassés au CONTACT (walk-over)

**Motif :** distinguer le **butin** (touche maintenue, A5) des **consommables** (au passage).

- Les **items de vitesse/endurance** se ramassent **en passant dessus** (contact, `Touched`), **sans
  action** ; ils rechargent la barre correspondante puis disparaissent (respawn possible).
- Le **butin**, lui, se prend **touche maintenue** (A5). Distinction nette : consommable = contact ;
  butin = maintien.

**Impact runtime :** items taggés (`ResourceType = SPEED|ENDURANCE`, `Amount`) ; `StatsService` écoute
`Touched`.

## A8 — Interactions au camp : dépôt par ZONE, extraction maintenue

**Motif :** fluidifier le dépôt sans toucher au caractère volontaire de l'extraction.

- **Dépôt** : **entrer dans la zone du pad** sécurise automatiquement l'objet porté (pas de bouton).
- **Extraction** : reste **maintenir ~3 s** (volontaire et irréversible, **R-GD-45 inchangé**).

**Impact runtime :** `DepositService` écoute `Touched` sur `DepositVolume` ; `ExtractionService` garde
le prompt maintenu.

## A9 — Carte à relief

**Motif :** le CORE exige de la verticalité, pas des sols plats (l.383, D-16). La carte PREPARATION
doit avoir **du relief / des pentes** (wedges, plateformes étagées), pas une dalle plate.

**Impact runtime :** `PreparationMap` reconstruit avec pentes et niveaux.
