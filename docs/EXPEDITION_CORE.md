# PROJET EXPEDITION — Ligne de conduite

> Source de vérité **de design**. Toute décision qui contredit ce document est invalide tant qu'il
> n'est pas amendé. Volontairement court : il donne **la ligne conductrice**, pas le détail
> d'implémentation (celui-ci vit dans le code et `CLAUDE.md`).

---

## Comment lire ce document

**DOIT** = obligatoire · **DEVRAIT** = fortement recommandé · **PEUT** = optionnel ·
`[À CALIBRER]` = valeur de départ, à ajuster au playtest.

**Modifier ce document** : (1) écrire la règle ici, (2) si une règle disparaît, dire pourquoi. Le
propriétaire tranche ; les décisions de playtest sont consignées **directement ici** — les specs sont
jetables, cette bible est à jour.

### La grille à passer avant d'ajouter quoi que ce soit

- [ ] Le système sert la question « on pousse pour plus de butin, ou on file au portail ? »
- [ ] Il n'affiche **aucune** recommandation de repli ni seuil de risque — l'ambiguïté est la mécanique
- [ ] Il n'est **jamais requis** pour finir : il accélère, il ne verrouille pas (le solo reste jouable)
- [ ] Il ne tue jamais sans avertissement lisible
- [ ] Il ne modifie **aucune** capacité via la progression persistante — elle ne fait que du cosmétique / honorifique / collection ou du **déblocage d'accès** (jamais un buff)
- [ ] Un joueur peut expliquer en une phrase son effet sur le score

---

# PARTIE I — LE JEU

## 1. Intention et boucle

### 1.1 Pitch

> Une équipe s'enfonce dans un monde antique, pille un maximum de butin en évitant des **pièges de
> plus en plus agressifs**, et doit **ressortir vivante, tous ensemble, avant le chrono**. Le score,
> c'est le butin — mais seulement si l'équipe s'extrait.

### 1.2 L'intention centrale

**Ce n'est pas un jeu de sortie de labyrinthe. C'est un jeu d'optimisation d'expédition sous risque
croissant.** La question permanente, au niveau de l'équipe :

> « On pousse pour plus de butin, ou on file au portail avant de tout perdre ? »

- Tout système ajouté **DOIT** servir cette question.
- Elle **n'a pas toujours de bonne réponse**. Aucun système ne DOIT afficher de recommandation de
  repli ni de seuil de risque : l'ambiguïté **est** la mécanique.
- Les **trente premières secondes** DOIVENT montrer, dans cet ordre : le **portage d'un objet lourd**,
  le **dépôt au camp**, la **pression qui monte**. Ce sont les éléments signature.

### 1.3 La boucle

```
HUB (choix d'un des 12 mondes) ──► marcher dans un PORTAIL
   └─► PRÉPARATION  (l'équipe se rejoint · chacun choisit un rôle · chrono · « GO »)
        └─► LE MONDE  ═══ l'expédition, sous chrono ═══
              · explorer, ramasser le butin, le déposer au CAMP (remplit le dépôt commun)
              · les PIÈGES deviennent de plus en plus agressifs avec le temps (= « le Danger »)
              · chaque joueur a un budget de VIES ; mourir = on lâche ce qu'on portait
              └─► FIN DE PARTIE (3 issues, §1.4)
   ◄─── retour HUB · le score s'affiche dans la ZONE DE SCORE
```

- L'équipe DOIT être dans le monde en **moins de 30 s** après la fin de la préparation.
- Une partie DEVRAIT durer **10 à 15 min** `[À CALIBRER]` ; borne haute = **chrono de la map**.

### 1.4 Fin de partie

Une partie se termine par **l'une** de ces trois issues :

| Issue | Condition | Score |
|---|---|---|
| **Extraction** | Tous les joueurs **encore vivants** ressortent par le **PORTAIL DE SORTIE** | **Butin du dépôt** |
| **Anéantissement** | Toute l'équipe est morte (budget de vies épuisé) | **0** |
| **Chrono écoulé** | Le chrono de la map tombe à zéro | **0** |

> Le butin **ne compte que si l'équipe s'extrait**. Le dépôt **accumule** le butin en cours de partie
> et protège de **sa propre** mort (ce qu'on portait tombe, le déposé reste au pot commun), **mais un
> anéantissement ou un timeout remet tout à 0**. Un mort définitif (spectateur) ne met **pas**
> l'équipe à 0 : les **vivants** qui sortent valident le score. C'est ce qui rend la décision
> « on pousse ou on sort ? » collective et tendue.

---

## 2. Le joueur

Une expédition compte **plusieurs joueurs** ; la **taille d'équipe est un réglage de map** (§8). Le
jeu DOIT rester **terminable en solo** (avec un score maximal atteignable plus faible).

### 2.1 Portage et ressources

**Portage universel.** Tout objet de butin se **porte en main**, **un seul à la fois**, pris par une
**action maintenue**, **lâchable** à tout moment. Il n'y a pas de sac.

Quatre classes de butin ; **une seule** contraint le portage :

| Classe | Portage | Contrainte |
|---|---|---|
| `LIGHT` | une main | aucune |
| `MEDIUM` | une main | draine vite l'Endurance |
| `HEAVY` | **deux mains** | **escalade / nage interdites** |
| `RELIC` | une main | objet rare de grande valeur (§6.2) |

**Trois barres**, affichées **en clair** :

| Barre | Se vide… | Remonte… |
|---|---|---|
| **Vie** | dégâts (§2.2) | relève, kit, orbe de vie |
| **Vitesse** | au **sprint** | avec le temps, orbes de vitesse |
| **Endurance** | **en portant** (× poids de l'objet) | au repos, orbes d'endurance |

Porter est impossible à Endurance 0 ; l'objet est **lâché** si l'Endurance tombe à 0.

**Consommables au contact** : les orbes de vitesse / endurance se ramassent **en passant dessus** ;
le **butin**, lui, se prend par **action maintenue**.

**Aura du porteur (portage assisté).** Un porteur émet une **zone autour de lui** : **tout joueur
dans la zone marche à la vitesse du porteur** (le malus de poids est annulé). C'est un **bonus,
jamais un verrou** — rien n'est inaccessible en solo.

> Le **portage lourd** est la mécanique signature. Sa **sensation** (prise, poids perçu, contrainte
> de traversée, abandon) prime sur toute autre optimisation.

### 2.2 Vie, états, budget de vies

```
                 ┌──(relevé / kit / orbe de vie, SANS COÛT)──────────────► VIVANT
                 │
VIVANT ──(PV=0)──► BLESSÉ ──(timer non relevé)──► MORT ──┬─(vies>0)─► réapparition CAMP (−1 vie) ─► VIVANT
                                                         └─(vies=0)─► SPECTATEUR
```

**Budget de vies par map.** Chaque joueur dispose de **N vies** (attribut de la map, défaut **3**
`[À CALIBRER]`). Une **mort réelle** consomme une vie : s'il en reste, réapparition au camp et
**butin porté lâché** là où on est mort (récupérable) ; à **0 vie**, la mort suivante fait passer en
**SPECTATEUR** définitif. Budget **en course uniquement**, non rechargeable, non modifiable par la
méta.

**BLESSÉ.** À Vie = 0, le joueur ne meurt pas tout de suite : il **rampe** (ne combat pas, n'actionne
rien) pendant un timer `[À CALIBRER]`. **Avant** la fin du timer, il peut :

- être **relevé par un Soigneur** → remonte à ~**50 % de Vie** `[config]` ;
- **ramper jusqu'à un kit / une orbe de vie** (**rares** sur la map) et se soigner ;
- sinon → **mort réelle**.

**La relève ne coûte pas de vie** : la fenêtre de sauvetage coopérative **prime** sur le budget, seule
une mort **non évitée** consomme une vie. L'état BLESSÉ DOIT être **long, lisible, visible à
distance** — c'est la principale source de moments mémorables.

### 2.3 Les rôles

L'équipe dispose de **4 rôles**, **choisis dans la préparation**, **doublons autorisés**, **égaux
pour tous et jamais achetés ni débloqués** :

| Rôle (nom en jeu) | Meilleur à… |
|---|---|
| Éclaireur — **Scout** | repérer les pièges |
| Porteur — **Carrier** | déplacer le lourd |
| Technicien — **Technician** | actionner les mécanismes (plus vite) |
| Soigneur — **Medic** | relever / soigner un BLESSÉ |

Garde-fous stricts :

- Un rôle rend **meilleur / plus rapide**, **jamais le seul** à pouvoir agir.
- **Aucun rôle n'est requis** pour finir ou extraire : sans Technicien (solo, équipe réduite), tout
  le monde actionne les mécanismes — **juste plus lentement**. Idem pour les autres rôles.
- **Jamais de bonus de puissance permanent** : aucun achat, aucun déblocage méta ne modifie une
  capacité.

### 2.4 Momentum (« Élan ») — vitesse en course

**Momentum** est une jauge **en course** qui **augmente la vitesse de course**. Elle se **remplit en
déposant du butin** au camp, persiste **toute la session** (à travers les parties tant que le joueur
reste connecté) et **retombe à 0 quand il quitte le jeu**. Ce n'est **pas** un niveau et elle ne se
**sauvegarde jamais** : un accélérateur temporaire qui passe la grille (jamais requis, ni acheté, ni
persistant). `[À CALIBRER]` : gain par dépôt, paliers, plafond.

---

## 3. Le camp, le dépôt, la sortie

Le camp est une **zone sûre** : aucun piège ne l'atteint. Fonctions : arrivée dans le monde, **dépôt
du butin**, ancre.

**Dépôt par zone.** Déposer se fait en **entrant dans la zone du camp**, sans action : le butin
rejoint le **dépôt commun**. **Déposer n'augmente pas le Danger.**

**Portail de sortie.** Chaque monde contient un **PORTAIL DE SORTIE** ; y entrer avec toute l'équipe
vivante **termine la partie en succès** (§1.4). C'est l'unique « extraction » — physique, pas une
action abstraite.

---

## 4. Le Danger (agressivité des pièges)

**Le Danger n'est pas un compteur abstrait : c'est le niveau d'agressivité des pièges.** Il **monte
avec le temps** : les pièges deviennent **plus fréquents, plus rapides, plus mortels**. Au maximum,
les pièges sont à agressivité maximale — il n'y a **pas** d'effondrement du monde ni de fermeture de
passages.

- La montée d'agressivité DOIT être **observable** : une équipe qui ne connaît pas le système DOIT
  sentir la pression augmenter et modifier sa conduite.
- **Aucune mort sans avertissement lisible** : tout piège létal DOIT être télégraphié (son, lumière,
  amorçage, marque au sol) avec une fenêtre de réaction suffisante.

---

## 5. Les mondes

Le jeu est **multi-thèmes** : **12 mondes** thématisés + **Hub** + **Entraînement** + **Préparation**,
reliés par **portails**. Les mondes viennent d'un **pack** et sont **édités à la main** — plus de
génération procédurale.

*Conseil, plus une règle* : une **bonne** map DEVRAIT avoir des **boucles / raccourcis** vers le camp
pour que les allers-retours ne soient pas pénibles, et de la **variété interne** (échelle,
verticalité, lumière). Ce ne sont plus des contraintes dures.

### 5.1 Déplacements

| Verbe | Statut |
|---|---|
| Marche, sprint, saut | base `Humanoid` |
| Escalade / échelle | verbe vertical |
| Nage | oui |
| Mécanismes (pont, ascenseur…) | §5.3 |

Le catalogue de verbes DOIT rester **court** : chaque verbe est un coût réseau + anti-triche.

### 5.2 Pièges

Familles de pièges (l'agressivité suit le Danger, §4) :

| Famille | Exemples |
|---|---|
| Sol | dalles cassantes, pics |
| Mur | flèches |
| Plafond | chute de blocs |
| Mobile | boule, lame |
| Naturel | éboulement |

Les zones de **début de map** ont une **létalité réduite** (pas de piège à mort immédiate), pour
protéger l'entrée en jeu.

### 5.3 Mécanismes simples

Des **mécanismes locaux et simples** : **ascenseur**, **pont** à activer, **vanne d'eau**, **levier**.
Un interrupteur → un passage s'ouvre ou une zone devient accessible. **Pas de preuve mathématique**
ni de graphe : la cohérence est vérifiée **à la main en Studio**. Le **Technicien** les active plus
vite, mais **tout le monde peut les activer**.

> **Pas d'ennemis humanoïdes, pas de boss.** Le danger est **environnemental** : pièges, chute, chrono.

---

## 6. Trésors et reliques

### 6.1 Butin

| Objet (référence, `[À CALIBRER]`) | Classe | Valeur | Poids |
|---|---|---|---|
| Pièce / gemme | `LIGHT` | 10–60 | 1–2 |
| Vase / masque | `MEDIUM` | 300–700 | 8–12 |
| Statue / coffre | `HEAVY` | 2 000–12 000 | — |

```
AU SOL ──ramassé──► PORTÉ ──déposé au camp──► DANS LE DÉPÔT ──(équipe extraite)──► COMPTÉ
                       └──mort du porteur──► AU SOL (récupérable)
```

### 6.2 Reliques

**Une relique par partie**, au maximum. À chaque partie, une **probabilité** détermine si une relique
apparaît et **laquelle** est tirée dans une **liste** — les probabilités créent la **rareté**. La
relique est **à ramasser physiquement**, placée **au plus loin** dans le monde, et **ne revient qu'à
un seul joueur**. Rapportée (extraite), elle alimente le **musée** (§9). La prendre est un objectif à
haut risque, cohérent avec l'intention centrale.

---

## 7. Navigation

**Pas de minimap.** L'orientation repose sur une **boussole** (bandeau horizontal), qui affiche la
**direction des joueurs** (coéquipiers), la **direction du camp**, et les **points cardinaux N/E/S/O**
(repère d'orientation absolue). Rien d'autre : pas de topologie, pas d'emplacement de butin.

> *Amendement 2026-08-05* : les **points cardinaux N/E/S/O** sont ajoutés à la boussole (décision du
> propriétaire au playtest). Ils donnent une orientation absolue sans révéler ni topologie ni butin —
> compatibles avec l'esprit « pas de minimap ».

---

## 8. Réglages par map

Trois valeurs sont **des attributs de chaque map**, calibrés indépendamment :

| Réglage | Rôle |
|---|---|
| **Chrono** | durée de la partie ; écoulé → fin, score 0 |
| **Vies** | budget de vies par joueur (défaut 3) |
| **Taille d'équipe** | nombre de joueurs admis |
| **XP requise** | Level minimum pour accéder à la map (ex. Map 12 = 200 XP) |

---

# PARTIE II — AUTOUR DU JEU

## 9. Progression méta

La progression **cosmétique / honorifique / de collection** ne modifie **jamais** une capacité. **Le
musée des reliques est le pilier** : le joueur expose les reliques qu'il a **réellement rapportées**.
Axes autorisés : musée, décoration du camp perso, tenues, skins, **titres liés aux exploits**, badges.
Cette couche est **hors périmètre de la première version jouable** — mais son périmètre est
**verrouillé dès maintenant**.

**Level (XP) — accès aux mondes.** Le joueur accumule de l'**XP persistante** (son **Level**) en
**déposant du butin**. L'XP **ne sert qu'à débloquer l'accès aux mondes** : chaque map exige un XP
minimum (config par map, §8 ; ex. Map 12 = 200 XP). Débloquer un accès **n'est pas un buff** — aucune
capacité n'est modifiée. C'est la seule progression **persistante** en dehors du cosmétique.

## 10. Score, statistiques et classements

- **Seul le butin extrait compte** (§1.4).
- Le score est calculé **exclusivement côté serveur**.
- L'écran de fin affiche **d'abord la valeur, en grand**, puis le détail ; le score est aussi affiché
  dans la **ZONE DE SCORE du Hub**.
- Un joueur DOIT pouvoir expliquer pourquoi une course a mieux valu qu'une autre. Sinon la formule est
  **trop riche** et DOIT être **simplifiée**.

**Statistiques serveur (télémétrie).** Le jeu **collecte le maximum de données** par partie et par
joueur, pour alimenter les classements **et** concevoir de futurs types de parties. Données à tracker
(liste ouverte) : **meilleur butin, meilleur temps, nombre de parties jouées, rôle le plus joué,
nombre de morts**, agrégées **par jour et par semaine**.

**Classement global compétitif** entre joueurs. **Le meilleur du jour gagne une récompense**, idem
**chaque semaine** — récompenses **cosmétiques / honorifiques** uniquement.

> **Modèle de classement précis = à définir.** Les **données à collecter** sont, elles, arrêtées. On
> tranchera la formule et les catégories une fois les stats en place.

## 11. Première expérience

Le jeu DOIT proposer une **map d'entraînement** : courte, **non classée**, **létalité très réduite**,
jouable seul, montrant explicitement le **portage lourd**, le **dépôt** et une **pression qui monte**.

Un joueur mort DOIT pouvoir **quitter et relancer** sans attendre son équipe, sans pénalité ni message
culpabilisant.

---

# PARTIE III — CONTRAT TECHNIQUE

**Autorité serveur** pour tout ce qui touche score / butin / vies / Danger / XP. Il n'existe **aucune
notion d'hôte**.

**Wording en jeu = anglais.** Le texte joueur (UI, labels) est en **anglais** ; ce document de design
reste en français et donne les termes joueur en anglais (rôles : Scout / Carrier / Technician / Medic ·
vitesse en course : Momentum · progression d'accès : XP / Level).

**Deux couches d'authoring.** Le **visuel** retouchable vit en assets `.rbxm` / `.rbxmx` (`assets/`),
éditable à la souris ; la **logique** vit en **code** (`src/`). Le **contrat** entre les deux =
**noms + tags** : les assets ne portent que du visuel, les métadonnées (tags, attributs) sont
appliquées **en code au chargement, par nom** — jamais figées dans l'asset.

**Catalogue des noms de couture** (contrat propriétaire ↔ code) : voir `README.md` § « Éditer une
carte », à tenir à jour à chaque nouvel objet reconnu (`Loot_<id>`, `DepositPad`, `Portal`,
`ExitPortal`, `SpawnPoint`, orbes…).

**Conventions de code** (détail dans `CLAUDE.md`) :

- `--!strict` partout
- **zéro duplication** — une règle / valeur = une source (`Core/`, `Declarations/`, helper)
- cœurs **purs** testés sous Lune, runtime en requires par instance
- TDD, un commit par tâche, `lune run tools/ci` vert avant commit

---

# PARTIE IV — ROADMAP

> **Feuille de route vivante.** On **coche** une case dès que la feature est livrée (et vérifiée en
> Studio). Le propriétaire tranche l'ordre. Détail d'état courant : `docs/ETAT-ET-SUITE.md`.

### Fondations & socle

- [x] Toolchain (rokit / rojo / lune / darklua / selene / stylua) + CI + tests
- [x] Architecture assets éditables (couture par nom : `MapLoader` / `MapProps`)
- [x] Dév live `./tools/dev` (live-sync Studio)

### Monde & navigation

- [x] Hub + 12 mondes + Entraînement + Préparation montés (pack, `assets/maps/`)
- [x] Portails du Hub (marche → téléport) + **sas de PRÉPARATION** (chrono / GO / Return)
- [x] **Portail de SORTIE** dans les mondes (couture `ExitPortal`)
- [x] Boussole (joueurs + camp)

### Boucle de jeu (le gros chantier)

- [x] Brancher l'**EXPÉDITION à l'arrivée** sur un monde (chrono + Danger + vies)
- [x] **Fin de partie 3 issues** : extraction équipe / anéantissement / chrono → score
- [x] **Config par map** : chrono, vies *(taille d'équipe = attribut, à faire respecter en brique 3)* (§8)
- [ ] **Zone de score du Hub** (écran de fin ✓ ; panneau Hub à venir)

### Joueur & rôles

- [x] Portage universel + 3 barres + aura du porteur
- [x] Consommables au contact / butin à l'action maintenue
- [x] Dépôt par zone + sprint
- [x] Chute → BLESSÉ → relève / kit → mort (bac à sable)
- [x] **Budget de vies** branché en partie réelle (respawn camp / drop / spectateur)
- [~] **Les 4 rôles** (Scout / Carrier / Technician / Medic) : **choix en préparation ✓** ; effets à venir (dépendent du contenu)
- [ ] **Momentum (Élan)** : jauge de vitesse en course (gagnée au dépôt, reset à la déconnexion)

### Contenu des mondes

- [x] Bibliothèque de base : chests par taille, orbes, `DepositPoint`, `Portal`
- [ ] **Danger = pièges à agressivité croissante**
- [ ] **Mécanismes simples** : ascenseur / pont / vanne / levier
- [ ] **Reliques** : 1 / partie, probabilité, liste, au plus loin, une par joueur
- [ ] **Peupler les 12 mondes** : loot, dépôt, pièges, mécanismes, relique, portail de sortie
- [ ] Compléter la bibliothèque de prefabs (chests Medium / Small, objets, orbes de vie)

### Autour du jeu

- [ ] **Stats / télémétrie serveur** (toutes les data) + persistance
- [ ] **Level / XP** persistant (gagné au dépôt) + **accès aux mondes par XP** (seuil config par map)
- [ ] **Classement global** + récompenses jour / semaine — modèle à définir
- [ ] **Musée des reliques** + cosmétiques
- [ ] Onboarding : map d'**entraînement** finalisée

### Dette / ménage

- [x] **Supprimer** le validateur + services orphelins (récupérable via git — voir Annexe C/D)
- [x] Nettoyer les enums du code : `GamePhase` = PREPARATION/EXPEDITION/SCORING, `PlayerStatus` sans `EXTRACTED`

---

# ANNEXES

## Annexe A — Enums fermés

```lua
LootClass    = "LIGHT" | "MEDIUM" | "HEAVY" | "RELIC"
ResourceKind = "VITESSE" | "ENDURANCE"          -- orbes / barres en course
PlayerState  = "ALIVE" | "DOWNED" | "DEAD" | "SPECTATING"
Role         = "SCOUT" | "CARRIER" | "TECHNICIAN" | "MEDIC"
GamePhase    = "PREPARATION" | "EXPEDITION" | "SCORING"
```

Ces enums sont **fermés**. Ajouter une valeur est un amendement de ce document.

## Annexe B — Glossaire

| Terme | Définition |
|---|---|
| **Camp** | Zone sûre du monde ; lieu du dépôt commun. |
| **Danger** | Niveau d'agressivité des pièges, croissant avec le temps. |
| **Dépôt** | Butin accumulé au camp ; compté **seulement** si l'équipe s'extrait. |
| **Portail de sortie** | Sortie physique d'un monde ; l'équipe vivante y entre pour extraire (fin en succès). |
| **Relique** | Objet rare tiré par probabilité, un par partie, pour un seul joueur ; alimente le musée. |
| **Rôle** | Éclaireur / Porteur / Technicien / Soigneur — accélère une action, jamais requis. |
| **Aura du porteur** | Zone autour d'un porteur : les joueurs dedans marchent à sa vitesse. |
| **Momentum (Élan)** | Jauge en course qui augmente la vitesse ; gagnée au dépôt, retombe à 0 à la déconnexion. |
| **Level (XP)** | Progression persistante gagnée au dépôt ; débloque l'accès aux mondes (jamais un buff). |

## Annexe C — Décisions verrouillées

| Décision | Pourquoi |
|---|---|
| Jeu d'extraction, pas de sortie de labyrinthe | Toute la tension vient de « pousser ou sortir » |
| Fin par extraction d'équipe (portail) ; wipe / timeout = 0 | Rend la décision de sortie collective et tendue |
| Respawn borné par un budget de vies par map | Garde la tension sans rendre le solo trop punitif |
| Aura du porteur = bonus, jamais verrou | Une exigence dure casse le solo |
| Danger = agressivité croissante des pièges | Le jeu se fait main ; la pression environnementale suffit, sans machinerie formelle |
| Rôles asymétriques dans le périmètre, sous garde-fous | Apporte de la coop sans dépendance de composition |
| Mondes multi-thèmes fabriqués main (pack) | Le procédural n'a plus lieu d'être |
| Reliques rares tirées par probabilité, une par partie | Crée la rareté et donne un objectif à haut risque cohérent avec l'intention |
| Suppression du modèle d'états + validateur runtime | Sans générateur, la preuve formelle d'accessibilité n'a plus d'objet (code **supprimé**, récupérable via git) |
| Progression méta cosmétique, centrée sur le musée | Transforme le butin en trace, sans toucher à l'équité |
| Déposer du butin nourrit tout : score + Momentum (course) + XP (accès) | Récompense l'action-clé sans jamais buffer une capacité |
| Aucune mort sans avertissement lisible | Une mort incomprise produit l'abandon |

## Annexe D — Ce qui a été retiré (et pourquoi)

Le jeu a **quitté sa vision d'origine** (monument unique généré procéduralement, compétition
hebdomadaire sur une bibliothèque de cartes). Retirés :

- le **générateur / atelier procédural** ;
- le **modèle d'états formel + validateur runtime** (code **supprimé**, récupérable via git) ;
- les **ennemis / boss** ;
- la phase **d'effondrement** ;
- l'**extraction individuelle volontaire** (remplacée par le portail de sortie) ;
- le détail de la **compétition hebdomadaire** ;
- le **sac** (remplacé par le portage universel en main).

Ce qui reste, c'est le noyau : une **expédition coopérative où chaque trésor rend le retour plus
difficile**.
