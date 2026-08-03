# PROJET EXPEDITION — Document Cœur

> **Statut :** `v2.5` — **Parties I, II, IV, VI, VII : VERROUILLÉES** · **Parties III et V : STABILISÉES**
> _(v2.5 : sas de préparation (PREPARATION rendue physique, Hub→prép→map) + bibliothèque de contenu
> (coffres/dépôt/particules) · v2.4 : respawn borné — budget de vies par map `R-GD-86` (supersede `D-02`) · v2.3 : PROTOTYPE de coquille
> de navigation — hub + portails physiques, workflow live-sync · v2.2 : authoring assets éditables `R-RBX-15`
> · v2.1 : gameplay playtest — portage universel + ressources)_
> **Nom de code :** `EXPEDITION` (nom commercial non arrêté — `Q-01`)
> **Plateforme :** Roblox — Luau
> **Date :** 2 août 2026
>
> **Ce document est la source de vérité unique du projet.** Il remplace et absorbe le contrat technique du validateur, désormais Partie VI. Toute décision de design, d'architecture ou d'implémentation qui le contredit est invalide tant qu'il n'a pas été amendé.

---

## 0. Comment lire et utiliser ce document

### 0.1 Le changement majeur de la v2.0

La v2.0 modifie le statut du système procédural.

> **Le générateur n'est plus un système du jeu. C'est un outil de production.**
>
> Il ne s'exécute jamais sur un serveur Roblox. Il produit hors ligne des cartes que le développeur relit, retouche et publie. Les joueurs ne rencontrent que des cartes validées **et relues**.

Conséquence sur l'ordre de travail, et c'est la raison d'être de ce changement :

> **La première carte peut être construite à la main.** Le générateur sert à produire la onzième à la centième. Il quitte le chemin critique du prototype et rejoint le chemin de la productivité.

Le détail est en Partie III. Les règles rendues caduques figurent en Annexe I.

### 0.2 Conventions normatives

| Terme | Sens |
|---|---|
| **DOIT** / **NE DOIT PAS** | Contrainte absolue. Une implémentation qui la viole est un bug bloquant. |
| **DEVRAIT** | Recommandation forte. Toute dérogation doit être justifiée et tracée. |
| **PEUT** | Optionnel, laissé au jugement de l'implémentation. |
| `[À CALIBRER]` | Valeur de départ, ajustable par playtest sans amender ce document. |
| `[SPIKE T-nn]` | Point technique non tranché, prototype requis. |

### 0.3 Identifiants

Un identifiant est **stable** : jamais réutilisé, jamais renuméroté. Une règle supprimée est marquée `DÉPRÉCIÉE` en Annexe I, jamais effacée.

| Préfixe | Domaine |
|---|---|
| `R-GD-nn` | Règle de game design |
| `R-EN-nn` | Règle du modèle de jeu et du moteur |
| `INV-nn` | Invariant — vérifié par le validateur |
| `R-AT-nn` | Règle de l'atelier (génération hors ligne) |
| `R-MOD-nn` | Contrat de format des modules |
| `R-RBX-nn` | Contrainte plateforme Roblox |
| `R-OBS-nn` | Observabilité et outillage |
| `R-CO-nn` | Compétition et persistance |
| `VC-nn` | Contrat technique du validateur |
| `RC-nn` | Code de raison d'échec de validation |
| `D-nn` | Décision verrouillée |
| `Q-nn` | Question ouverte |
| `T-nn` | Spike technique |

### 0.4 Procédure de modification

1. Toute modification passe par une entrée au changelog (Annexe G), avec date et motif.
2. Une décision verrouillée ne se modifie pas : elle se **remplace** par une décision qui la supersede explicitement.
3. La version majeure change dès qu'un invariant, un contrat de module ou le contrat du validateur est modifié.
4. **Toute modification du schéma de module DOIT incrémenter `schemaVersion` et invalider les modules non migrés.**

---
---

# PARTIE I — LE JEU

## 1. Intention et positionnement

### 1.1 Pitch

> Une équipe pille un monument antique. Elle résout des mécanismes, évite des pièges, affronte ou contourne des gardiens, et rapporte au camp le plus de valeur possible avant que le monument ne se referme.

### 1.2 L'intention centrale

`R-GD-01` — **Le jeu n'est pas un jeu de sortie de labyrinthe. C'est un jeu d'optimisation d'expédition sous risque croissant.**

La question que le joueur doit se poser en permanence :

> « On rentre maintenant avec ce qu'on a, ou on repart chercher la relique au risque de tout perdre ? »

`R-GD-02` — Tout système ajouté au jeu DOIT servir cette question. Un système qui ne l'alimente pas est hors périmètre.

`R-GD-68` — La force de cette question tient à ce qu'elle **n'a pas toujours de bonne réponse**. Aucun système ne DOIT afficher au joueur une recommandation de repli, un seuil de risque optimal ou une estimation de survie. L'ambiguïté est la mécanique.

### 1.3 Identité affichée

`R-GD-69` — L'identité du jeu n'est ni « exploration procédurale » ni « aventure dans un temple ». C'est :

> **Une expédition coopérative où chaque trésor rend le retour plus difficile.**

`R-GD-70` — La communication et les trente premières secondes de jeu DOIVENT montrer, dans cet ordre : le portage d'un objet lourd, le retour au camp, la transformation du monument. Ce sont les trois éléments qui n'appartiennent qu'à ce projet.

### 1.4 Différenciation

L'axe de différenciation est le **dépôt intermédiaire couplé à la logistique du lourd**. Les jeux d'extraction coopératifs existants reposent en général sur une extraction unique en fin de partie ; ici, le butin se sécurise par vagues, et certains objets exigent d'ouvrir une route avant de pouvoir sortir.

`R-GD-71` — Un scan concurrentiel DOIT être refait dans le mois précédant la publication. Le paysage Roblox évolue trop vite pour qu'une analyse antérieure reste fiable, et le risque n'est pas qu'un jeu identique existe : c'est que le projet soit résumé par les joueurs à un mélange de deux titres connus.

### 1.5 Références de ton

Exploration verticale et architecturale : Tomb Raider, Uncharted, Indiana Jones.

**Le mot « labyrinthe » est proscrit du vocabulaire de design** — il induit des couloirs répétitifs, exactement ce que l'architecture modulaire cherche à éviter.

---

## 2. Boucle de jeu

### 2.1 Macro-boucle

```
Spawn au camp
      ↓
Entrée dans le monument
      ↓
┌──► Exploration / puzzles / pièges / ennemis
│         ↓
│    Collecte de butin
│         ↓
│    Retour au camp  ──► Butin sécurisé définitivement
│         ↓
└──── Repartir plus profond ?
      ↓ (non)
Extraction volontaire
      ↓
Écran de score
```

### 2.2 Micro-boucle (30 secondes)

```
Observer une salle → identifier risque et récompense
      → décider : traverser / fouiller / éviter
      → exécuter (déplacement, mécanisme, combat)
      → gérer la charge : garder / déposer / abandonner
```

### 2.3 Stratégies que la boucle doit permettre

`R-GD-72` — Le jeu DOIT rendre viables **plusieurs** styles d'expédition, sans en privilégier un par l'équilibrage :

- retours prudents et fréquents ;
- une seule grosse expédition risquée ;
- un joueur chargé qui rentre pendant que les autres continuent ;
- usage stratégique d'un puits d'extraction ;
- sacrifice pour récupérer le sac d'un mort ;
- abandon d'un objet lourd quand la situation se dégrade.

> C'est le dépôt intermédiaire qui produit cette variété. Sans lui, il n'existe qu'une stratégie : tout ramasser, puis sortir une fois.

### 2.4 Rythme

`R-GD-03` — Le joueur DOIT être à l'intérieur du monument en **moins de 30 secondes** après le début de la partie.

`R-GD-04` — Une partie DEVRAIT durer **10 à 14 minutes** en jeu nominal, extensible par le joueur qui prend des risques `[À CALIBRER]`.

---

## 3. Règles de partie

### 3.1 Phases

| Phase | Description | Durée |
|---|---|---|
| `LOBBY` | Attente, composition d'équipe | — |
| `LOADING` | Chargement de la carte publiée | < 5 s |
| `PREPARATION` | Camp, équipement, briefing | 20-30 s |
| `EXPEDITION` | Cœur de partie, Danger 0 → 4 | 8-12 min |
| `COLLAPSE` | Danger 5, le monument se referme | 60-90 s `[À CALIBRER]` |
| `SCORING` | Résultat, classement | 20 s |

`R-GD-05` — Aucune génération structurelle ne se produit pendant qu'un joueur est présent. La carte est un artefact publié, chargé tel quel (Partie III).

### 3.2 Extraction et fin de partie

`R-GD-45` — **L'extraction est une action volontaire et irréversible.**

```
Au camp
   ↓
Maintenir « Terminer l'expédition »  (canalisation ~3 s)
   ↓
État EXTRACTED — définitif
   ↓
Vue spectateur sur les coéquipiers restants
```

`R-GD-06` — Un joueur est extrait lorsqu'il a exécuté cette action. Le butin qu'il porte est immédiatement versé au butin sécurisé.

Une partie se termine quand **l'une** de ces conditions est vraie :

- tous les joueurs sont soit `EXTRACTED`, soit `DEAD` ;
- la phase `COLLAPSE` arrive à son terme — tout joueur non `EXTRACTED` est perdu.

### 3.3 Résultats

| Résultat | Condition | Effet |
|---|---|---|
| **Victoire parfaite** | Toute l'équipe extraite, relique majeure sécurisée, zéro mort | Bonus multiplicatif majeur |
| **Victoire normale** | Au moins un joueur extrait avec du butin | Score nominal |
| **Victoire héroïque** | Un seul survivant extrait, tous les autres morts | Bonus de panache, score global plus faible |
| **Défaite** | Aucun joueur extrait | Le butin **déjà déposé reste sécurisé et compte**. Le butin porté est perdu. Aucun bonus de temps, de survie ni de résultat. |

`R-GD-46` — **Une défaite n'annule pas le butin déjà déposé.** Une équipe entièrement morte conserve la valeur qu'elle avait sécurisée.

> C'est ce qui donne leur valeur réelle aux allers-retours, y compris dans une expédition qui tourne mal — et c'est ce qui distingue la boucle d'une extraction unique en fin de partie.

`R-GD-47` — Une course est **terminée** si, et seulement si, elle a produit un score strictement positif. Une course sans aucun butin sécurisé vaut zéro et n'est pas classée.

### 3.4 Score

`R-GD-07` — **Seul le butin sécurisé compte.**

```
Score =   Σ valeur(butin sécurisé)
        + Σ bonus(reliques sécurisées)
        + secrets_découverts   × VAL_SECRET
        + temps_restant_s      × COEFF_TEMPS
        + bonus_résultat
        + bonus_coopération
        − morts                × MALUS_MORT
        − pièges_déclenchés    × MALUS_PIEGE
```

`R-GD-08` — Le score DOIT être calculé **exclusivement côté serveur**, jamais à partir d'une valeur transmise par le client.

Valeurs de départ `[À CALIBRER]` :

| Constante | Valeur |
|---|---|
| `VAL_SECRET` | 4 000 |
| `COEFF_TEMPS` | 20 / seconde restante |
| `MALUS_MORT` | 3 000 |
| `MALUS_PIEGE` | 500 |
| `BONUS_PARFAIT` | ×1,25 |
| `BONUS_HEROIQUE` | +6 000 |

`R-GD-61` — **Le bonus de temps DOIT rester secondaire.** Il est plafonné à **10 %** du score typique d'une course réussie `[À CALIBRER]`, et ce plafond DOIT être vérifié à chaque révision d'équilibrage.

> S'il devient significatif, il transforme le jeu en speedrun et contredit directement `R-GD-01` : optimiser le temps deviendrait une réponse objective à une question qui doit rester ambiguë.

---

## 4. Le joueur

### 4.1 Taille d'équipe

`R-GD-09` — Une expédition compte **3 à 4 joueurs**. Le jeu DOIT rester terminable en solo, avec un score maximal atteignable plus faible.

### 4.2 Charge, portage et ressources `[amendé v2.1 — Annexe G]`

> **v2.1 (playtest).** Le modèle « sac à capacité de poids » est remplacé par le **portage universel
> en main** (un objet à la fois, `R-GD-82`) couplé à deux **ressources en course** — **Vitesse** et
> **Endurance** (`R-GD-83`). Le poids n'est plus un budget de sac : c'est le **coût, en vitesse et en
> endurance, de l'objet porté**.

`R-GD-10` `[amendé v2.1]` — La charge est le **poids de l'objet porté en main** (un seul à la fois,
`R-GD-82`). Elle grève la **vitesse** et **draine l'Endurance** proportionnellement à ce poids.

`R-GD-11` `[déprécié v2.1 → R-GD-83]` — *La capacité de sac en poids est remplacée par la barre
d'Endurance (Annexe I).*

Effet du poids porté sur la vitesse `[À CALIBRER]` :

| Poids porté | Effet vitesse |
|---|---|
| Léger | Aucun / faible |
| Moyen | Vitesse réduite |
| Lourd (`HEAVY`) | Vitesse −35 %, **sprint et escalade impossibles** |

`R-GD-12` `[amendé v2.1]` — L'état de charge et les **trois barres** (Vie, Vitesse, Endurance) DOIVENT
être affichés **en clair**. Le joueur ne doit jamais découvrir son état par surprise.

### 4.2bis Portage universel et ressources `[nouveau v2.1]`

`R-GD-82` — **Portage universel.** Tout objet de butin (`LIGHT`/`MEDIUM`/`HEAVY`/`RELIC`) se **porte en
main**, **un objet à la fois**, pris par une **action maintenue**, **lâchable** à tout moment. Il n'y a
plus de sac : la logistique des allers-retours vient de ce qu'un objet occupe les mains et coûte de
l'Endurance. `HEAVY` conserve ses restrictions (deux mains, escalade/nage interdites, `R-GD-13`).

`R-GD-83` — **Deux ressources en course** (0-100 `[À CALIBRER]`), en plus de la Vie :
- **Vitesse** — le **sprint** la consomme ; elle remonte avec le temps et via des **items de vitesse**.
  Sprint impossible à 0.
- **Endurance** — remonte au repos et via des **items d'endurance** ; **se vide en portant** (× poids
  de l'objet). Porter impossible à 0 ; l'objet est **lâché** si l'Endurance tombe à 0 en portant.

Ces ressources sont **en course uniquement** et ne violent pas `R-GD-65` (aucune progression méta ne
les modifie).

`R-GD-84` — **Consommables au contact.** Les items de vitesse/endurance se ramassent **en passant
dessus** (contact, sans action) ; le **butin**, lui, se prend par **action maintenue** (`R-GD-82`).

`R-GD-85` — **Dépôt par zone.** Déposer se fait en **entrant dans la zone du camp** (sans action) ;
l'**extraction** reste une **action maintenue**, volontaire et irréversible (`R-GD-45` inchangé).

### 4.3 Classes de butin

`R-GD-13` — Quatre classes, dont **une seule** contraint le graphe porteur :

| Classe | Portage `[amendé v2.1]` | Contraintes | Exemples |
|---|---|---|---|
| `LIGHT` | Porté en main (1 objet) | Aucune | Pièces, bijoux, gemmes |
| `MEDIUM` | Porté en main (1 objet) | Poids élevé (endurance) | Masques, statuettes |
| `HEAVY` | **Porté à deux mains** | Escalade, nage, grappin, tyrolienne **interdits** | Statue, coffre, sarcophage |
| `RELIC` | Porté en main (1 objet) | Augmente fortement le Danger à la prise | Reliques uniques |

`R-GD-14` `[amendé v2.1]` — Tout objet se porte **en main**, un seul à la fois (`R-GD-82`). Un objet
`HEAVY` occupe **les deux mains** (les autres, une), peut être lâché à tout moment, et définit à lui
seul le graphe porteur (§ 20).

`R-GD-15` — Le portage à deux est un **bonus, jamais un verrou** : il supprime le malus de vitesse. Aucun contenu ne DOIT être rendu inaccessible en solo.

`R-GD-73` — Le portage lourd est la **mécanique signature** du jeu. Sa qualité de sensation — prise en main, poids perçu, animation, contrainte de traversée, abandon — a priorité sur toute autre optimisation de gameplay. Voir § 57.

### 4.4 États du joueur `[amendé v2.4 — Annexe G]`

```
                      ┌──(relevé / kit, GRATUIT)──────────────────────► VIVANT
                      │
VIVANT ──(PV = 0)──► BLESSÉ ──(timer, non relevé)──► MORT ──┬──(vies > 0)──► réapparition CAMP (−1 vie) ──► VIVANT
                                                            └──(vies = 0)──► SPECTATEUR
```

**BLESSÉ** — le joueur rampe, ne combat pas, n'actionne aucun mécanisme. Il peut être relevé, soigné, ou **porté** — en occupant le même emplacement qu'un objet `HEAVY`, avec les mêmes restrictions de traversée. Timer : **60 s** `[À CALIBRER]`.

**MORT** `[amendé v2.4]` — le **butin porté tombe au sol** à l'endroit de la mort (`§12`). Puis, selon le **budget de vies** (`R-GD-86`) : **réapparition au camp** s'il reste des vies, sinon passage en **SPECTATEUR**.

`R-GD-16` `[amendé v2.4 → R-GD-86]` — Le respawn en cours de partie est **borné par un budget de vies par map** (`R-GD-86`), jamais illimité. Il n'existe **aucun respawn une fois ce budget épuisé** : la dernière mort est définitive (SPECTATEUR).

`R-GD-86` `[nouveau v2.4]` — **Budget de vies par map.** Chaque joueur dispose de **N vies** en course, `N` étant un **attribut de la map** (défaut **3** `[À CALIBRER]`). Une **mort réelle** — état BLESSÉ non relevé à la fin du timer, ou mort directe — consomme **une vie** : s'il reste des vies, le joueur **réapparaît au camp** (zone sûre `R-GD-20`) et son **butin porté tombe au sol** là où il est mort (`§12`, pénalité conservée, récupérable) ; à **0 vie**, la mort suivante fait passer en **SPECTATEUR** définitif. Le budget ne se recharge pas et est **en course uniquement** (ne viole pas `R-GD-65` : aucune progression méta ne le modifie).

`R-GD-87` `[nouveau v2.4]` — **La relève depuis BLESSÉ ne consomme pas de vie.** Un allié — ou soi-même via un kit (`R-GD-48`) — qui relève un joueur BLESSÉ **avant** la fin du timer le ramène à VIVANT **sans coûter de vie**. La fenêtre de sauvetage coopérative (`R-GD-74`) reste intacte et **prime** sur le budget : seule une mort **non évitée** consomme une vie (`R-GD-86`).

`R-GD-74` — L'état `BLESSÉ` DOIT être long, lisible et visible à distance par les coéquipiers. C'est la principale fenêtre de sauvetage du jeu, donc la principale source de moments mémorables — et le principal amortisseur du budget de vies fini (`R-GD-86`).

### 4.5 Kits de réanimation

`R-GD-17` — L'équipe dispose de **2 kits** pour toute l'expédition `[À CALIBRER]`. Ils ne se rechargent pas.

`R-GD-48` — Un kit est **utilisable sur soi-même** en état `BLESSÉ`, avec une canalisation nettement plus longue que sur un coéquipier. Règle identique en solo et en équipe.

### 4.6 Déconnexion

`R-GD-18` — Le personnage reste **5 secondes**, puis disparaît. Sac et équipement tombent au sol. La partie continue.

`R-GD-19` — Il n'existe **aucune notion d'hôte**. Le serveur fait autorité de bout en bout.

---

## 5. Le camp

`R-GD-20` — Le camp est une **zone sûre**. Aucun ennemi, aucun piège, aucun événement structurel ne l'atteint jamais.

Fonctions : spawn, **dépôt de butin définitif**, point d'extraction, racine de calcul de profondeur, racine des deux graphes, ancre géométrique du placement.

`R-GD-21` — **Déposer du butin au camp n'augmente pas le Danger.**

> Faire monter le Danger au dépôt produit l'incitation inverse de l'intention : l'optimum deviendrait d'accumuler et de faire un seul voyage, ce qui supprime la boucle logistique.

`R-GD-40` — Le passage à `SÉCURISÉ` est **irréversible**.

---

## 6. Le Danger

`R-GD-22` — Le Danger est un **entier serveur unique**, de 0 à 5, **monotone croissant**.

### 6.1 Sources

| Source | Contribution |
|---|---|
| Temps écoulé | Base continue |
| Coffre majeur ouvert | Ponctuel |
| Relique prise | Important |
| Piège déclenché | Faible |
| Boss vaincu | Important |
| Dépôt au camp | **0** |

### 6.2 Paliers

| Niveau | Effet |
|---|---|
| 0 | Nominal |
| 1 | Densité d'ennemis accrue, patrouilles élargies |
| 2 | Pièges plus fréquents et plus rapides, ennemis d'élite |
| 3 | Instabilité : secousses, gravats, premiers événements structurels |
| 4 | Effondrements, ruptures de ponts, fermetures de passages, alarme permanente |
| 5 | **`COLLAPSE`** — le monument se referme derrière l'équipe |

`R-GD-23` — En `COLLAPSE`, les fermetures se produisent **en arrière des joueurs**, jamais devant, et passent par la validation transactionnelle (§ 22).

`R-GD-75` — Le passage de Danger 2 à Danger 4 DOIT produire un changement de comportement **observable** chez une équipe qui ne connaît pas le système. Si les joueurs ne modifient pas leur conduite, l'escalade est mal calibrée. C'est un critère de validation du prototype (§ 57).

`R-GD-24` — Le Danger est entièrement serveur.

---

## 7. Le monument

### 7.1 Thème unique

`R-GD-25` — **La V1 expédie UN SEUL thème.**

> Il faut 20 à 30 modules par thème pour que le procédural cesse de se voir. Quinze thèmes représentent 300 à 450 modules — hors de portée en solo, même avec l'atelier.

**Backlog de thèmes :** Temple maya, Pyramide égyptienne, Ville engloutie, Temple sous-marin, Château médiéval, Mine naine, Cathédrale en ruine, Temple japonais, Palais perse, Cité romaine ensevelie, Palais envahi par la jungle, Grotte de cristal, Laboratoire antique, Fort pirate, Temple volcanique.

### 7.2 Variation interne — obligatoire

`R-GD-66` — Un thème unique **n'autorise pas** un monument uniforme. Vingt salles partageant les mêmes murs et le même éclairage rendent le générateur visible en trois minutes.

Le thème V1 DOIT contenir, au minimum :

| Axe de variation | Exigence |
|---|---|
| État d'occupation | Zones sèches, humides, envahies par les racines |
| Échelle | Sanctuaires monumentaux **et** passages de service étroits |
| Verticalité | Salles verticales franches, pas seulement des sols plats |
| Intégrité | Zones intactes et zones détruites |
| Lumière | Alternance marquée de zones très éclairées et très sombres |
| Ambiance | Variations sonores internes |

`R-GD-67` — Le thème DOIT comporter **3 à 5 salles signature** `[À CALIBRER]` : uniques, coûteuses, mémorables, à fréquence d'apparition faible. Ce sont elles que les joueurs décriront.

### 7.3 Archétypes

Un archétype est une configuration nommée appliquée au thème.

- `FLOODED_TEMPLE` — temple partiellement inondé, mécanique d'eau centrale
- `MECHANICAL_TRAPS` — pièges mécaniques dominants
- `INFILTRATION_CRYPT` — combat déconseillé
- `VERTICAL_CITY` — verticalité dominante
- `COLLAPSING_SANCTUARY` — Danger accéléré

Définition formelle : § 25.2.

### 7.4 Topologie

`R-GD-26` — **Hub central avec 3 à 4 branches de profondeur croissante.** Jamais un couloir linéaire.

> Un flux linéaire contredit le pitch d'expédition ouverte et allonge tous les retours, ce qui rend la boucle logistique pénible. Le hub raccourcit les retours et rend les choix de branche significatifs.

`R-GD-27` — Le boss et la relique majeure sont au bout de la **branche la plus profonde**.

`R-GD-28` — Chaque branche DOIT posséder au moins **un raccourci ouvrable** vers le camp, sous forme de porte à sens unique ouvrable depuis le côté profond.

> Les raccourcis ne doivent pas être espérés, ils doivent être garantis. Sans eux, le backtracking devient pénible et la boucle meurt.

### 7.5 Puits d'extraction

`R-GD-29` — Le monument contient des **puits d'extraction à sens unique** permettant d'envoyer au camp un sac, un objet `HEAVY`, ou le sac d'un joueur mort.

`R-GD-30` — Un joueur ne peut **pas** emprunter le puits.

`R-GD-31` — Les puits ne sont pas disponibles partout. Ce sont des découvertes stratégiques.

> Le puits est la soupape qui sauve le cas « l'ascenseur casse pendant qu'on remonte la statue ». Il apparaît dans le graphe porteur comme une arête `DROP_ONLY`.

---

## 8. Déplacements

`R-GD-32` — Chaque verbe est **à la fois** une capacité du joueur **et** une contrainte de génération : ajouter un verbe, c'est ajouter une famille de modules qui doit garantir les conditions de son usage.

`R-GD-33` — Le coût réel d'un verbe n'est pas son animation, mais machine à états + réseau + anti-triche + contrainte de génération. Le catalogue DOIT rester court.

| Verbe | Statut |
|---|---|
| Marche, sprint, saut | **V1** — base `Humanoid` |
| Escalade / échelle | **V1** — contrôleur custom, seul verbe vertical du MVP |
| Nage | **V1** — dépend de `T-01` |
| Pont à reconstruire | **V1** — mécanisme |
| Ascenseur antique | **V1** — mécanisme, pilier du graphe porteur |
| Double saut, grappin, tyrolienne, corde, poulie, plongée, parachute | Backlog |

`R-GD-34` — Toute connexion verticale du MVP DOIT être **bidirectionnelle garantie**. Un saut descendant non remontable casse la boucle d'aller-retour.

---

## 9. Puzzles et mécanismes

### 9.1 Localité

`R-GD-35` — **Les puzzles sont locaux.** Le levier se trouve dans la salle concernée ou dans une salle adjacente.

> C'est la règle qui rend l'ensemble du moteur calculable : elle maintient le graphe d'états quasi plat et supprime la frustration du « revenir vingt salles en arrière ».

### 9.2 Local vs global

| Type | Définition | Dans le vecteur d'état ? |
|---|---|---|
| **Local** | Effet limité à sa salle ou une arête adjacente, réversible | **Non** |
| **Global** | Modifie la traversabilité au-delà de sa salle, ou irréversible | **Oui** |

`R-EN-01` — Mécanismes **globaux** plafonnés par archétype. Plafond général : **12**. Plafond MVP : **4**.

### 9.3 États discrets

`R-EN-02` — Un mécanisme global expose un **enum fermé de 2 à 3 valeurs** : `WATER_LOW | WATER_HIGH`, `BRIDGE_ABSENT | BRIDGE_BUILT`, `ELEVATOR_BROKEN | ELEVATOR_FIXED`, `DOOR_CLOSED | DOOR_OPEN`.

`R-EN-03` — L'eau est un état **de zone**, pas de salle. Maximum **2 zones d'eau** par monument `[À CALIBRER]`.

### 9.4 Catalogue

**V1 :** niveau d'eau (vanne), contrepoids, symboles, levier/pont, ascenseur antique.

**Backlog :** faisceau et miroirs, colonnes pivotantes, horloge, roues synchronisées, porte volcanique, salle sous pression.

`R-GD-36` — Chaque puzzle est **autonome et réutilisable** : il ne connaît que sa salle et son état.

---

## 10. Pièges

`R-EN-04` — Chaque module expose des `HazardSlots` typés. L'atelier ne place jamais un piège incompatible avec la géométrie.

`R-EN-05` — Un `HazardSlot` NE DOIT PAS chevaucher un `ReservedTraversalVolume`.

| Famille | V1 |
|---|---|
| Sol | Dalles cassantes, pics |
| Mur | Flèches |
| Plafond | Chute de blocs |
| Mobile | Boule géante |
| Naturel | Éboulement (via événement) |

`R-GD-37` — Le MVP expédie **6 pièges maximum**.

`R-GD-57` — **Aucune mort ne DOIT survenir sans avertissement lisible.** Tout piège létal DOIT être télégraphié — son, lumière, animation d'amorçage, marque au sol — avec une fenêtre de réaction suffisante pour un joueur qui découvre le jeu.

> Une mort incomprise ne produit pas de la tension, elle produit un abandon. C'est le risque principal de la règle de non-respawn.

---

## 11. Ennemis

| Mode | Comportement |
|---|---|
| `COMBAT` | Attaque à vue |
| `STEALTH` | Patrouille, le bruit attire, zones contournables |
| `MIXED` | Varie par zone |

`R-GD-38` — Le mode est déterminé par l'**archétype**, et **annoncé au joueur avant l'entrée** pour qu'il puisse préparer son équipement.

`R-GD-39` — Le MVP expédie **2 types d'ennemis** et **1 boss**.

`R-EN-06` — Les ennemis actifs simultanément sont plafonnés par le budget (§ 25.3). Le peuplement suit le Danger.

---

## 12. Trésors

| Catégorie | Placement | Valeur |
|---|---|---|
| Visibles | Chemin principal | Faible |
| Cachés | Exploration secondaire | Moyenne |
| Lourds (`HEAVY`) | Zones profondes, soumis au graphe porteur | Élevée |
| Reliques | Protégées par un puzzle ou un gardien | Très élevée |

Table de référence `[À CALIBRER]` :

| Objet | Classe | Valeur | Poids |
|---|---|---|---|
| Pièce d'or | `LIGHT` | 10 | 1 |
| Gemme | `LIGHT` | 60 | 2 |
| Vase | `MEDIUM` | 300 | 8 |
| Masque rituel | `MEDIUM` | 700 | 12 |
| Statue | `HEAVY` | 2 000 | — |
| Coffre | `HEAVY` | 5 000 | — |
| Relique majeure | `RELIC` | 12 000 | 5 |

```
AU SOL ──ramassé──► TRANSPORTÉ ──déposé au camp──► SÉCURISÉ (définitif)
                          │
                          └──mort du porteur──► AU SOL
```

`R-EN-07` — Un objet `HEAVY` n'est plaçable que s'il existe **au moins un état atteignable** dans lequel une route porteur relie sa salle au camp.

> « Au moins un état », et non « l'état initial ». C'est cette formulation qui produit l'objectif secondaire recherché : « avant de voler la statue, remettons l'ascenseur en marche. »

---

## 13. Objets et navigation

**V1 :** torche, kit de soin, kit de réanimation (×2), clé.

**Backlog :** boosters, potion de respiration, dynamite, grappin, parachute, bouclier, pioche, détecteur de pièges, corde.

`R-GD-41` — Aucun objet ne DOIT pouvoir traverser une arête marquée non traversable dans l'état courant.

### 13.1 Navigation

`R-GD-52` — **Il n'y a pas de minimap en V1.** L'orientation repose sur une **boussole**.

`R-GD-53` — La boussole PEUT afficher, et rien d'autre : direction du camp, distance approximative, direction d'un coéquipier `BLESSÉ`, direction d'un raccourci récemment ouvert.

`R-GD-54` — Murs, branches non explorées, salles secrètes, emplacements de butin et topologie restent **inconnus**.

> Une minimap révèle la structure, supprime la sensation d'exploration, est illisible en vertical, et — l'ESP étant la norme sur Roblox — offrirait gratuitement aux joueurs honnêtes ce que les tricheurs ont déjà.

---

## 14. Première expérience

> Le non-respawn est cohérent avec la tension, mais une mort à la deuxième minute produit dix minutes de spectateur. Sur Roblox, avec des inconnus, c'est le premier motif d'abandon définitif. La règle n'est pas supprimée ; la première expérience est protégée.

`R-GD-55` — Le jeu DOIT proposer une **expédition d'initiation** : courte, non classée, à létalité très réduite, jouable seul, montrant explicitement le portage lourd, le dépôt au camp et une transformation du monument.

`R-GD-56` — Sur **toute** carte, les salles de profondeur 0 et 1 ont une létalité réduite : aucun piège à mort immédiate, aucun ennemi d'élite, aucun événement structurel.

`R-GD-58` — Le mode spectateur DOIT être **informatif et confortable** : caméra libre sur les coéquipiers, affichage du butin sécurisé en temps réel, affichage du Danger.

`R-GD-59` — Un joueur mort DOIT pouvoir **quitter proprement et relancer une partie sans attendre son équipe**, sans pénalité et sans message culpabilisant.

`R-CO-68` — Le mode `RANKED` est débloqué après **3 courses terminées en `FREE`** `[À CALIBRER]`.

`R-GD-76` — Ces trois courses DOIVENT être conçues comme un **parcours d'apprentissage**, pas comme une condition administrative : cartes de la bibliothèque choisies pour leur lisibilité, difficulté croissante, chacune introduisant un système.

---

## 15. Lisibilité du score

`R-GD-60` — L'écran de fin affiche **d'abord la valeur sécurisée seule**, en grand, puis le détail après une temporisation.

```
        VALEUR SÉCURISÉE
            18 400
    ────────────────────────
    Relique                +12 000
    Secret découvert        +4 000
    Équipe complète         +5 000
    Temps restant           +1 200
    Morts (1)               −3 000
    ────────────────────────
    SCORE                   37 600
```

`R-GD-77` — Un joueur DOIT pouvoir expliquer, sans aide, pourquoi une course a mieux valu qu'une autre. Si ce n'est pas le cas, la formule est trop riche et DOIT être simplifiée — pas mieux documentée.

> Un classement incompris est perçu comme arbitraire, et un classement perçu comme arbitraire ne retient personne.

---

## 16. Progression méta

> C'est le trou le plus important du document en l'état. Laisser la question ouverte convenait au moteur ; cela ne convient pas à la rétention. Un joueur Roblox doit comprendre rapidement ce qu'il vient de gagner, ce qu'il peut débloquer, et pourquoi revenir demain.

`R-GD-62` — La progression méta est **exclusivement cosmétique, honorifique ou de collection**. Elle ne modifie jamais une capacité de jeu.

`R-GD-63` — **Le musée des reliques est le pilier de la progression.** Le joueur expose dans son camp personnel les objets qu'il a réellement rapportés, pas une monnaie abstraite.

> C'est la forme de progression la plus cohérente avec l'identité du jeu : elle transforme le butin en trace, et donne rétroactivement du sens à chaque décision d'extraction.

`R-GD-64` — Axes autorisés :

- musée des reliques et artefacts de collection ;
- décoration du camp personnel ;
- tenues d'explorateur ;
- skins de torche, de sac, de boussole ;
- titres liés aux exploits ;
- journaux d'expédition ;
- effets visuels d'extraction ;
- badges saisonniers ;
- archives des meilleures expéditions.

`R-GD-65` — Aucun élément de progression ne DOIT modifier vitesse, saut, santé, capacité de portage, endurance, information disponible, ni aucun score officiel. Voir `R-CO-66`, qui verrouille cette frontière pour tous les modes.

`R-GD-78` — La progression méta est **hors périmètre de la première version jouable**, mais son périmètre est verrouillé dès maintenant. Elle ne peut pas être conçue après coup sans risquer de contredire `R-CO-66`.

---
---

# PARTIE II — LE MODÈLE DE JEU

> Cette partie décrit ce qui tourne **sur le serveur Roblox pendant une partie**. C'est le seul moteur qui subsiste au runtime après le passage de la génération hors ligne.

## 17. Principe fondateur

`R-EN-09` — **La géométrie 3D n'est pas la source de vérité.** Elle est une représentation du `MonumentState`. Toute logique de jeu — traversabilité, extraction, événements, score — DOIT être décidée sur le graphe, jamais par une mesure géométrique au runtime.

`R-EN-58` — Le runtime **ne génère rien**. Il charge une carte publiée, en instancie la géométrie, et fait tourner le modèle d'états. Toute logique de génération vit dans l'atelier (Partie III).

---

## 18. `MonumentState`

```
MonumentState
├── Rooms[]              — nœuds : fonction, profondeur, branche
├── Connections[]        — arêtes : capacités par sens, état
├── Mechanisms[]         — globaux uniquement
├── Locks[]              — DAG lock/key
├── RuntimeEvents[]      — historique des événements déclenchés
├── PlayerLocations[]    — salle courante de chaque joueur vivant
├── LootLocations[]      — position et état de chaque objet notable
├── Objectives[]         — objectifs actifs, MANDATORY ou OPTIONAL
└── Budget               — consommation courante vs plafonds
```

### 18.1 Vecteur d'état

`R-EN-11` — Le **vecteur d'état global** est la concaténation des valeurs de tous les mécanismes globaux.

`R-EN-12` — Les **états atteignables** se calculent par BFS en avant depuis l'état courant, où une transition est l'actionnement d'un mécanisme global **accessible dans l'état courant**. Ce n'est jamais une énumération des 2ⁿ combinaisons.

`R-EN-53` — Le nombre d'états réellement atteignables DOIT rester ≤ `MAX_REACHABLE_STATES`.

```
MVP-0 :  32
V1    :  128        [À MESURER]
```

`R-EN-54` — Un dépassement est **rejeté** avec le code `RC-STATES-EXCEEDED`.

> Plafonner les mécanismes globaux à 12 ne borne rien : douze mécanismes binaires autorisent 4 096 états potentiels, davantage avec des enums ternaires. Le nombre de mécanismes est une protection de première ligne ; le nombre d'états atteignables est la **mesure normative**, parce que c'est lui qui détermine le coût du validateur runtime.

### 18.2 États d'arête

`R-EN-13` — Une connexion expose un état parmi : `OPEN`, `LOCKED`, `FLOODED`, `DESTROYED`, `TEMP_BLOCKED`.

`R-EN-14` — Chaque connexion, **dans un état donné et un sens donné**, expose un ensemble de capacités :

```
TraversalCapability = WALK | CLIMB | SWIM | HEAVY | DROP_ONLY
```

`DROP_ONLY` = franchissable par un objet lâché, jamais par un joueur.

---

## 19. Le graphe à états

`R-EN-59` — Le monument est modélisé comme un graphe `(salle × vecteur d'état)`. Les transitions sont soit des déplacements dans une salle voisine, soit des actionnements de mécanismes globaux accessibles.

C'est cette structure, et elle seule, qui permet de répondre aux trois questions dont dépend l'intégrité du jeu :

1. **Solvabilité** — le sanctuaire est-il atteignable ?
2. **Non-piégeage** — depuis tout état atteignable, le camp reste-t-il atteignable ?
3. **Logistique** — existe-t-il un état dans lequel ce trésor lourd peut sortir ?

---

## 20. Les deux projections

`R-EN-15` — Le graphe de navigation et le graphe porteur ne sont **pas deux structures**. Ce sont deux projections du même graphe à états.

```
NavGraph(state)     = arêtes traversables par un joueur non chargé
CarrierGraph(state) = arêtes traversables avec un objet HEAVY,
                      + arêtes DROP_ONLY
```

`R-EN-16` — Table normative de traversabilité :

| Liaison | État | Passage normal | Passage lourd |
|---|---|---|---|
| Escalier | intact | Oui | **Oui** |
| Escalier | effondré | Non | Non |
| Ascenseur | cassé | Non | Non |
| Ascenseur | réparé | Oui | **Oui** |
| Tunnel | sec | Oui | **Oui** |
| Tunnel | inondé | Oui (nage) | **Non** |
| Échelle / corniche | — | Oui | **Non** |
| Tyrolienne | active | Oui | **Non** |
| Pont | construit | Oui | **Oui** |
| Pont | absent | Non | Non |
| Puits d'extraction | actif | **Non** (joueur) | **Oui** (objet seul) |

Cette table vit en **données**, jamais en conditions dispersées dans le code.

---

## 21. Invariants

> Cette section est le cœur normatif du document. Un invariant violé est un bug bloquant, jamais un « cas rare ».

### 21.1 Invariants structurels — vérifiés à la publication d'une carte

| ID | Invariant |
|---|---|
| `INV-01` | **Retour au camp.** Depuis toute salle atteignable et tout état atteignable, il existe un chemin vers le camp. |
| `INV-02` | **Solvabilité.** Le sanctuaire et la relique majeure sont atteignables par une succession d'états valides. |
| `INV-03` | **Absence d'état mort.** Aucune transition atteignable ne produit un état sans sortie. |
| `INV-04` | **Ordre des mécanismes.** Tout mécanisme requis pour la progression est accessible dans un état où il peut être actionné. |
| `INV-05` | **Logistique du lourd.** Tout objet `HEAVY` possède, dans au moins un état atteignable, une route porteur vers le camp. |
| `INV-06` | **Verticalité bidirectionnelle.** Toute connexion verticale du chemin d'exploration est franchissable dans les deux sens. |
| `INV-07` | **Raccourcis garantis.** Chaque branche possède au moins un raccourci ouvrable vers le camp. |
| `INV-08` | **Budget.** Aucun plafond n'est dépassé. |
| `INV-09` | **Intégrité géométrique.** Aucun chevauchement, tous les connecteurs appariés, tous les couloirs fermés. |

### 21.2 Invariants de runtime — vérifiés avant chaque événement

| ID | Invariant |
|---|---|
| `INV-10` | **Non-piégeage.** Après l'événement, chaque joueur vivant conserve au moins une route vers le camp. |
| `INV-11` | **Aucun joueur supprimé.** Aucun joueur ne se trouve dans une salle supprimée ou rendue inaccessible. |
| `INV-12` | **Objectif préservé.** Tout objectif obligatoire en cours reste réalisable. |
| `INV-13` | **Élément d'énigme préservé.** Aucun élément indispensable à un puzzle en cours ne devient inaccessible. |
| `INV-14` | **Lourd non découvert.** Il continue d'exister au moins un état futur atteignable offrant une route porteur. |
| `INV-15` | **Lourd découvert, non déplacé.** Le moyen de restaurer une route porteur reste disponible. |
| `INV-16` | **Lourd en transport.** L'événement ne supprime pas l'unique route porteur du trajet en cours, sauf si une soupape `DROP_ONLY` reste accessible depuis la position du porteur. |
| `INV-17` | **Sanctuaire du camp.** Aucun événement ne peut atteindre le camp ni couper sa dernière arête entrante. |

### 21.3 Exception `COLLAPSE`

`R-EN-21` — En phase `COLLAPSE`, `INV-13`, `INV-14` et `INV-15` sont **suspendus**, et `INV-12` est **restreint aux objectifs `MANDATORY`**. `INV-10`, `INV-11`, `INV-16` et `INV-17` restent actifs.

> Le monument peut condamner du butin ; il ne peut jamais enfermer un joueur.

---

## 22. Événements transactionnels

`R-EN-22` — **Un événement n'est pas une couche visuelle. C'est une mutation du graphe.**

| Événement | Conséquence logique |
|---|---|
| Pont détruit | Suppression d'une arête |
| Salle effondrée | Suppression / désactivation d'un nœud |
| Eau montante | Changement des capacités d'une zone |
| Ascenseur cassé | Suppression d'une arête porteur |
| Porte verrouillée | `TEMP_BLOCKED` + durée |
| Passage ouvert | Création ou activation d'une arête |
| Éboulement | Ajout d'un coût ou d'une condition |

> C'est le point le plus dangereux du système. Un événement invalide au runtime la validation faite à la publication. Sans validation transactionnelle, enfermer une équipe ou rendre une relique inextractable n'est pas un cas rare : c'est le comportement par défaut.

`R-EN-19` — **Le moteur ne détruit jamais directement un pont.** Il demande d'abord : « puis-je détruire ce pont sans casser les invariants ? »

```lua
local candidate = EventDirector:Propose(currentState)
local simulated = StateReducer.simulate(currentState, candidate)

local report = Validator.validate(monument, simulated, runtimeContext, Policies[phase])

if report.ok then
    currentState = StateReducer.commit(currentState, candidate)
else
    EventDirector:Reject(candidate, report.failures)
end
```

`R-EN-23` — Le système de Danger ne tire jamais un événement au hasard. Il choisit parmi les événements **actuellement admissibles**.

Procédure de fermeture en `COLLAPSE` :

```
1. Lister les salles quittées par tous les joueurs
2. Prioriser les zones en arrière de la progression
3. Simuler la fermeture
4. Vérifier INV-10, INV-11, INV-16, INV-17
5. Déclencher uniquement si la validation réussit
6. Sinon : reporter, et tenter le candidat suivant
```

`R-EN-24` — Si **aucun** candidat n'est admissible, le système ne force rien : il attend le tick suivant. Un monument qui se referme trop lentement est un problème de rythme ; un monument qui enferme un joueur est un bug bloquant.

`R-EN-20` — Le coût de cette validation est borné (§ 55). Elle PEUT être exécutée à chaque tentative de déclenchement.

---
---

# PARTIE III — L'ATELIER

> **Génération procédurale hors ligne.** Cette partie remplace intégralement le pipeline de génération runtime de la v1.

## 23. Changement de statut du procédural

### 23.1 La décision

`R-AT-01` — **Le générateur procédural est un outil de production, pas un système du jeu.** Il ne s'exécute jamais sur un serveur Roblox et n'est jamais dans le chemin d'exécution d'une partie.

`R-AT-02` — Les joueurs ne rencontrent que des cartes **générées, validées, relues par un humain et publiées**.

### 23.2 Ce que cela change

| Aspect | Avant (v1) | Après (v2) |
|---|---|---|
| Lieu d'exécution | Serveur Roblox | Poste du développeur |
| Budget de temps | < 2 s | Illimité |
| Échec de génération | Reseed en production, plafonné, graphe de repli | On relance, c'est gratuit |
| Seed pathologique | Atteint un joueur | Va à la poubelle |
| Qualité d'une carte | Celle du générateur | Générateur **plus** revue humaine |
| Retouche possible | Aucune | Oui, puis revalidation |
| Statut pour le prototype | **Bloquant** | **Optionnel** |
| Rôle du harnais 10 000 seeds | Filet de sécurité | Entonnoir de candidats |

### 23.3 La conséquence qui compte

`R-AT-03` — **La première carte jouable peut être construite entièrement à la main.** Le générateur sert à produire la onzième à la centième.

> C'était le risque majeur du projet : passer plusieurs mois à obtenir un générateur parfait avant de savoir si transporter une statue jusqu'au camp est amusant. Ce risque disparaît. Le plaisir se teste sur une carte manuelle, et le générateur devient un investissement de productivité qu'on fait quand on sait déjà que le jeu vaut la peine d'être produit en volume.

> **Justification (`D-43`) :** les joueurs ne percevront jamais la sophistication du générateur. Ils percevront une animation de portage, une eau crédible, un effondrement spectaculaire, un puzzle lisible. Le générateur ne produit aucune de ces qualités — il produit du **volume**. Le placer sur le chemin critique revenait à financer le volume avant d'avoir validé la qualité.

### 23.4 Ce que cela ne change pas

`R-AT-04` — Le **validateur reste indispensable, et son importance augmente**. Trois raisons :

1. les événements runtime invalident toujours la validation de publication (§ 22) ;
2. la **retouche manuelle est une nouvelle source de violation d'invariant** — un humain qui déplace une salle ou ajoute un trésor peut casser `INV-01` ou `INV-05` sans s'en apercevoir ;
3. il devient la **porte de publication** : rien ne sort de l'atelier sans un rapport favorable.

> Déplacer la génération hors ligne ne veut pas dire alléger la vérification. Cela veut dire que la vérification passe d'un garde-fou d'exécution à un contrôle qualité de production — plus exigeant, pas moins.

---

## 24. La chaîne atelier

```
 1. Choix d'un archétype + budgets
 2. Génération de N candidats           (N grand, coût nul)
 3. Validation automatique              (INV-01 → INV-09)
 4. Filtrage par critères structurels
 5. Classement des candidats survivants
        ↓
 6. REVUE HUMAINE                       ← le goulot d'étranglement réel
 7. Retouche manuelle
 8. REVALIDATION COMPLÈTE               ← obligatoire après toute retouche
 9. Sérialisation du snapshot
10. Publication dans la bibliothèque
```

`R-AT-05` — Les étapes 1 à 5 sont **entièrement automatiques**. Les étapes 6 et 7 sont humaines. L'étape 8 est automatique et **non contournable**.

`R-AT-06` — **Toute retouche manuelle invalide le rapport de validation précédent.** La republication exige une revalidation complète, pas incrémentale.

> C'est la règle la plus importante de l'atelier. Sans elle, la retouche humaine devient le moyen le plus rapide de publier une carte cassée.

### 24.1 Le harnais devient un entonnoir

`R-AT-07` — Le harnais 10 000 seeds change de fonction : il ne protège plus les joueurs des mauvaises seeds, il **réduit le temps de revue humaine** en ne présentant que les meilleurs candidats.

Métrique de départ `[À CALIBRER]` :

```
10 000 candidats générés
   ↓ validation automatique
 ~3 000 valides
   ↓ filtrage structurel
   ~200 conformes à l'archétype
   ↓ classement
    20 présentés à la revue
   ↓ revue humaine
   2 à 5 publiés
```

`R-AT-08` — Le filtre automatique DOIT être suffisamment agressif pour que la revue hebdomadaire tienne en **moins d'une heure de travail humain**. Si ce n'est pas le cas, c'est le filtre qu'on renforce, jamais la revue qu'on raccourcit.

### 24.2 Le taux d'échec cesse d'être un risque

`R-AT-09` — Un taux d'échec de génération élevé — 40 %, 70 % — est **acceptable**. Il coûte du temps machine, jamais de l'expérience joueur.

> C'est ce qui dé-risque le problème technique le plus difficile du projet : la fermeture de boucle et le pathfinding de couloir. En v1, un taux d'échec de 40 % était une crise. En v2, c'est une ligne dans un rapport.

---

## 25. Le générateur

### 25.1 Structure logique

`R-EN-29` — Le graphe est construit **avant toute géométrie** : hub central, branches, cycles autorisés.

`R-EN-30` — Les cycles sont souhaitables — routes alternatives = allers-retours supportables — mais ils sont le cas dur du placement 3D : la **fermeture de boucle**. Le taux d'échec de fermeture DOIT être instrumenté.

`R-EN-31` — Le verrouillage progressif est encodé explicitement comme un système lock/key, généré comme un **DAG avant le placement**.

`R-GD-42` — Au départ, **30 à 40 %** du monument est accessible `[À CALIBRER]`.

`R-EN-32` — Le rythme se pilote par **profondeur depuis le camp**, jamais par ordre topologique.

> Une règle du type « éviter trois combats d'affilée » suppose un parcours séquentiel. Ce jeu est non linéaire par construction : l'ordre topologique ne décrit pas ce que le joueur vit.

`R-EN-33` — Une salle a **une seule fonction complexe**.

```
RoomFunction = CAMP | ENTRANCE | HUB | TRAVERSAL | COMBAT
             | PUZZLE | TREASURE | REST | SECRET | BOSS | SANCTUARY
```

### 25.2 Archétype

`R-EN-25` — Le Director **ne tente pas d'estimer la durée ni la difficulté**. Il applique un archétype configuré à la main.

```lua
local FLOODED_TEMPLE = {
    roomCount            = { min = 14, max = 18 },
    branchCount          = { min = 2,  max = 3  },
    globalMechanismLimit = 4,

    requiredStates = { "WATER_LOW", "WATER_HIGH" },
    allowedHazards = { "SPIKES", "FALLING_BLOCKS", "DROWNING" },
    enemyFamilies  = { "GUARDIAN", "AQUATIC" },
    combatMode     = "MIXED",

    heavyLootCount     = 1,
    extractionShafts   = { min = 1, max = 2 },
    signatureRooms     = { min = 1, max = 2 },
    dangerRampMultiplier = 1.0,
}
```

> Viser « 22 minutes, difficulté 3/5 » suppose un modèle de coût capable de prédire la durée d'une carte — modèle qui exige des données de jeu réelles. Implémenté maintenant, ce serait un optimiseur qui optimise des nombres inventés.

### 25.3 Budgets

`R-EN-26` — L'archétype est l'**unique allocateur de budget**. Toutes les couches consomment ce budget et DOIVENT refuser de le dépasser.

```
Budget du monument
├── Nombre de salles
├── Nombre d'instances
├── Triangles visibles
├── Objets avec collision
├── Mécanismes globaux
├── Ennemis actifs simultanés
├── Sources lumineuses
├── Sons actifs
├── Émetteurs de particules
└── Décoration
```

| Couche | Part `[À CALIBRER]` |
|---|---|
| Structure | 35 % |
| Mécanismes | 15 % |
| IA | 15 % |
| Pièges | 10 % |
| Loot | 5 % |
| Décoration | 20 % |

`R-EN-27` — **La décoration est la première couche dégradable.**

`R-EN-28` — Deux budgets distincts sont suivis : le **budget total** et le **budget de la zone simultanément chargée et visible** — le seul qui protège le framerate mobile.

### 25.4 Contraintes de liaison

`R-EN-34` — Le graphe **ne choisit jamais un verbe de déplacement**. Il exprime des contraintes ; le verbe est choisi une fois le module réellement placé.

```
LinkConstraint = HORIZONTAL | VERTICAL_UP | VERTICAL_DOWN | GAP | AQUATIC
Flags          = HEAVY_REQUIRED | RETURN_REQUIRED | LOCKED_BY(key)
```

> C'est le module qui décide de ce qui est physiquement possible. Une salle verticale de 30 m ne se franchit pas avec une échelle de 6 m.

### 25.5 Profils de connecteurs

`R-EN-35` — Le matching repose sur **une clé discrète unique**, comme une prise électrique.

```lua
export type ConnectorProfile =
      "DOOR_M"     -- ouverture moyenne, passage horizontal standard
    | "GALLERY_L"  -- grande galerie horizontale
    | "SHAFT_V"    -- connexion verticale, puits ou cage d'ascenseur
    | "WATER_S"    -- petit passage aquatique
    | "SERVICE_S"  -- passage étroit, secrets et raccourcis
```

`R-EN-36` — Le profil **implique** dimensions, orientation locale, marge de dégagement et familles de couloirs compatibles. Ces valeurs ne sont jamais déclarées librement sur un module.

`R-EN-37` — Deux connecteurs sont compatibles si les profils sont identiques, **ou** si un module adaptateur explicite existe (`DOOR_M → GALLERY_L`, `SHAFT_V → DOOR_M`).

`R-EN-38` — Tout attribut participant au matching DOIT tenir dans un enum fermé et petit. Direction, état aquatique, capacité de portage, difficulté et thème **ne participent pas** au matching.

> Sept attributs indépendants font s'effondrer la probabilité qu'un module candidat soit compatible, et rendent l'authoring ingérable.

---

## 26. Placement 3D

`R-EN-39` — **Les salles sont des modules fixes faits à la main. Les couloirs sont procéduraux et élastiques.**

> Probablement la décision la plus rentable du projet : les couloirs absorbent tout le décalage géométrique, ce qui rend la fermeture de boucle réalisable. Un couloir quelconque passe visuellement ; une salle quelconque non. Et cela divise par 2 à 3 le nombre de modules à créer.

`R-EN-40` — Le placement **part du camp** et s'étend vers les zones profondes.

`R-EN-41` — Le monde est discrétisé sur une **grille 3D à pas fixe**, avec des étages discrets.

`R-EN-42` — Les connexions verticales passent uniquement par des **modules « puits » autorisés**, garantis bidirectionnels.

`R-EN-46` — L'indépendance des couches n'est pas automatique. Trois fuites bloquées explicitement :

| Fuite | Blocage |
|---|---|
| Pièges → navigation | `ReservedTraversalVolume` interdits aux couches supérieures |
| Décor → collision | `CanCollide = false` par défaut, whitelist explicite |
| Décor → perf | Budget d'instances par module, meshes plutôt qu'assemblages |

`R-EN-47` — L'élagage ne supprime **pas** les salles inaccessibles dans l'état initial. Il supprime uniquement la géométrie inatteignable dans **tout** état atteignable.

`R-EN-51` — Le bruit procédural (Perlin, Simplex) intervient **uniquement en fin de chaîne** et ne DOIT jamais influencer la jouabilité.

---

## 27. Échecs

`R-EN-10` — Le générateur **NE DOIT PAS** être un solveur CSP générique ni un WFC. La stratégie est **glouton + backtracking borné + relance**, explicable et traçable.

`R-EN-44` — Deux catégories, strictement distinguées :

**Échec local — réparable.** Collision d'un module, absence de candidat pour un connecteur, couloir minimal trop court, rotation impossible. → autre module, autre rotation, connecteur secondaire, couloir plus long, retour d'un ou deux placements.

**Échec structurel — relance.** Boucle infermable, volumes réservés bloquants, camp non ancrable, graphe exigeant plus de connexions que les modules n'en offrent, budget dépassé quelle que soit la variante. → nouvelle seed.

`R-EN-43` — Le backtracking DOIT être **borné en profondeur** (départ : 3 placements `[À CALIBRER]`).

`R-AT-10` — Il n'existe **plus** de plafond de relances ni de graphe de repli. L'atelier relance autant que nécessaire ; seul le temps machine est consommé.

---

## 28. Revue et retouche

`R-AT-11` — La revue humaine porte sur ce que l'automatique ne sait pas mesurer :

| Critère | Question posée au relecteur |
|---|---|
| Lisibilité | Comprend-on où aller sans explication ? |
| Silhouette | Les salles sont-elles distinguables les unes des autres ? |
| Rythme ressenti | Y a-t-il des zones mortes, des enchaînements de combats ? |
| Salle signature | Y en a-t-il une, et tombe-t-elle au bon moment ? |
| Longueur de retour | Le trajet vers le camp depuis le point profond est-il supportable ? |
| Puzzle | Est-il lisible sans texte ? |
| Scène du lourd | La route porteur produit-elle une situation intéressante ? |

`R-AT-12` — Retouches autorisées : déplacer ou remplacer un module, ajuster un couloir, déplacer un emplacement de butin, de piège ou d'ennemi, ajouter ou retirer une décoration, renommer.

`R-AT-13` — Retouches **interdites sans repasser par le générateur** : modifier la topologie du graphe logique, ajouter ou retirer un mécanisme global, changer le DAG lock/key. Ces opérations ont trop de conséquences pour être faites à la main de manière fiable.

`R-AT-14` — Après toute retouche, la carte repasse **l'intégralité** de `INV-01` à `INV-09`. Une carte dont la revalidation échoue n'est pas publiable, quel que soit le travail investi.

---

## 29. Publication et versionnage

### 29.1 L'artefact

`R-CO-07` — **C'est l'artefact généré qui est publié, pas la seed.**

Le `snapshot` contient la sortie complète et sérialisée : graphe logique, modules placés avec leurs transforms, couloirs, mécanismes, verrous, emplacements de pièges, d'ennemis et de butin.

> Publier une seed reviendrait à définir la carte comme une **fonction du code du générateur**. Le moindre correctif changerait silencieusement des cartes déjà jouées. La seed reste conservée, uniquement pour le débogage.

### 29.2 Versions de carte

`R-AT-15` — Une carte possède des **versions**. Chaque version publiée est immuable.

```
MAP_042
├── v1  — publiée semaine 18, archivée semaine 23
├── v2  — publiée semaine 23   (couloir de retour raccourci)
└── v3  — publiée semaine 31   (salle signature ajoutée)
```

`R-AT-16` — Une version **en rotation classée active ne peut pas être modifiée**. Une amélioration produit une nouvelle version, publiée au cycle suivant.

> C'est ce qui concilie l'amélioration continue voulue par l'atelier avec l'immuabilité exigée par la compétition (`R-CO-08`).

`R-AT-17` — Chaque version conserve : `mapId`, `version`, `seed`, `generatorVersion`, `schemaVersion`, archétype, snapshot, `maxExtractableValue`, rapport de validation, date de publication, **et la liste des retouches manuelles appliquées**.

`R-AT-18` — Les classements sont attachés au couple `(mapId, version)`. Deux versions d'une même carte ne partagent jamais un classement.

### 29.3 Rythme

`R-AT-19` — Rythme de publication cible : **2 à 5 nouvelles cartes ou versions par semaine** `[À CALIBRER]`. La bibliothèque croît ; elle n'est pas remplacée.

`R-AT-20` — La chaîne complète — génération, filtrage, revue, retouche, revalidation, publication — DOIT tenir en **moins d'une heure de travail humain hebdomadaire**. C'est une contrainte de conception de l'outillage, pas un objectif.

---

## 30. Langage et exécution de l'atelier

`R-AT-21` — Le générateur et le validateur sont écrits en **Luau**, exécutés hors ligne via un runtime Luau en ligne de commande.

> **Justification (`D-44`) :** le validateur doit tourner aux deux endroits — hors ligne comme porte de publication, et sur le serveur Roblox pour les événements transactionnels. Écrire le générateur dans un autre langage obligerait soit à dupliquer le validateur, soit à maintenir deux implémentations d'une même logique d'invariants. Deux implémentations divergent toujours, et une divergence sur les invariants est exactement le type de bug que ce système existe pour empêcher. Un langage unique élimine la question.

`R-AT-22` — L'atelier n'a **aucune** dépendance à l'API Roblox : ni `Instance`, ni `game`, ni `workspace`. Son entrée est une configuration, sa sortie est un snapshot sérialisé.

`R-RBX-01` — Le générateur DOIT rester **reproductible à la seed**. Bien que l'échec ne soit plus critique, la reproductibilité reste indispensable au débogage et à la comparaison de versions du générateur.

`R-RBX-02` — `Random.new(seed)` exclusivement. **`math.random` global est interdit.**

`R-RBX-03` — **`pairs()` est interdit dans le générateur et le validateur.** L'ordre d'itération des tables Lua n'est pas garanti. Toute itération influençant un résultat se fait sur une liste ordonnée avec `ipairs`.

`R-RBX-04` — Générateur et validateur sont des **modules Luau purs**. L'instanciation Roblox est une couche séparée qui consomme leur sortie.

---
---

# PARTIE IV — CONTRAT DE PRODUCTION

## 31. Format des modules

`R-MOD-01` — Un module **n'est pas un modèle Roblox**. C'est un prefab **auto-descriptif** portant ses métadonnées. Le générateur ne DOIT jamais avoir à comprendre la géométrie.

```
Module
├── schemaVersion
├── moduleId
├── category                   — ROOM | CORRIDOR | ADAPTER | CAMP | SHAFT
├── theme
├── variant                    — DRY | WET | OVERGROWN | RUINED | SIGNATURE
├── gridBounds
├── Connectors[]               — Attachments nommés + attributs
├── NavigationVolumes[]
├── ReservedTraversalVolumes[]
├── MechanismSlots[]
├── HazardSlots[]
├── EnemySlots[]
├── LootSlots[]                — typés LIGHT / MEDIUM / HEAVY / RELIC
├── DecorationSlots[]
├── WaterVolumes[]             — optionnel, empreinte fixe
├── LightVolumes[]
├── SoundVolumes[]
└── RuntimeMetadata            — budget d'instances, coût estimé
```

```
Attachment : Connector_01
Attributes :
  Profile       = "DOOR_M"
  ConnectorId   = "NorthEntrance"
  SchemaVersion = 3
```

### 31.1 Règles vérifiées par le linter

| ID | Règle |
|---|---|
| `R-MOD-02` | La bounding box DOIT être un multiple du pas de grille. |
| `R-MOD-03` | Tous les connecteurs DOIVENT se situer dans la bounding box déclarée. |
| `R-MOD-04` | Un connecteur DOIT porter un `Profile` de l'enum fermé. |
| `R-MOD-05` | Les éléments décoratifs sont `CanCollide = false` **par défaut**. |
| `R-MOD-06` | Toute collision autorisée DOIT être marquée explicitement. |
| `R-MOD-07` | Un `HazardSlot` NE DOIT PAS chevaucher un `ReservedTraversalVolume`. |
| `R-MOD-08` | Un `LootSlot` de type `HEAVY` DOIT être atteignable par un `NavigationVolume` compatible portage. |
| `R-MOD-09` | Un module dont le `schemaVersion` est obsolète est **refusé**, pas migré silencieusement. |
| `R-MOD-10` | Aucun avertissement critique du linter ne DOIT pouvoir être ignoré. |
| `R-MOD-11` | Toute géométrie DOIT être `Anchored`. |
| `R-MOD-12` | Le budget d'instances déclaré DOIT correspondre au contenu réel. |
| `R-MOD-15` | Un module DOIT déclarer son `variant` (`R-GD-66`). Le générateur s'en sert pour garantir la variation interne du thème. |

`R-MOD-13` — Le format des métadonnées changera de nombreuses fois. Le `schemaVersion` est obligatoire dès le premier module.

`R-MOD-14` — **Le camp n'est jamais tiré comme un module ordinaire.** Catégorie propre, validation propre, ancre du placement, racine des deux graphes.

---

## 32. Contraintes Roblox — runtime

`R-RBX-07` — `StreamingEnabled` DOIT être activé.

`R-RBX-08` — Privilégier les **MeshParts** aux assemblages de nombreuses Parts.

`R-RBX-09` — Toute la géométrie statique DOIT être `Anchored`.

`R-RBX-10` — **Les plateformes physiques non-`Anchored` avec des joueurs dessus sont interdites.** Tout mouvement de plateforme, ascenseur ou pont se fait par `CFrame` / `Tween` sur une pièce ancrée.

`R-RBX-14` — Le chargement d'une carte publiée DOIT tenir en **moins de 5 secondes** sur un appareil mobile de milieu de gamme `[À MESURER]`.

`R-RBX-15` — **Le visuel éditable vit en assets, la logique en code.** Toute géométrie ou UI destinée à
être retouchée à la main (cartes, props, écrans) est un asset `.rbxmx` monté par Rojo (arbre `assets/`),
éditable à la souris dans Studio. Les **métadonnées de jeu** (tags, attributs, identifiants) ne sont
**jamais** figées dans l'asset : elles sont appliquées **au chargement, en code**, par nom/tag — c'est la
couture `R-EN-09` (la géométrie est une représentation, pas la source de vérité). Un asset ne porte que du
visuel ; le code ne recrée jamais un visuel éditable. Frontière : le propriétaire édite l'asset, le code
lit la couture ; ni l'un ne casse l'autre. Détail d'arborescence (`ui/`, `maps/`, `models/`) dans `CLAUDE.md`.

### 32.1 Anti-triche

`R-RBX-11` — Fly, noclip et ESP sont la norme sur Roblox. Les opérations suivantes DOIVENT être **strictement serveur** :

ramassage d'un objet · dépôt au camp et passage à `SÉCURISÉ` · extraction · ouverture d'un coffre · déclenchement d'un piège · actionnement d'un mécanisme · calcul du score · progression du Danger.

`R-RBX-12` — La position des reliques et trésors cachés NE DOIT PAS être répliquée avant l'entrée du joueur dans la salle.

`R-RBX-13` — Le serveur DOIT valider la plausibilité de tout déplacement déclaré : distance, vitesse, franchissement d'arête non traversable dans l'état courant.

---

## 33. Observabilité

`R-OBS-01` — L'observabilité n'est pas un confort. Le temps passé à comprendre pourquoi une carte est bizarre dépassera le temps passé à écrire le générateur.

### 33.1 Rapport de génération

```
Seed: 814027
Archetype: FLOODED_TEMPLE
Generator: 0.7.2   Schema: 3

Logical rooms:        16      Placed rooms:  16
Generated corridors:  19      Cycles:         2
Variants: DRY 7 / WET 5 / OVERGROWN 3 / SIGNATURE 1

Placement attempts:   41      Local backtracks:  7
Structural retries:    1

Reachable states:     23      Dead states:  0
Normal extraction paths:  3   Heavy extraction states:  4

Generation time:     284 ms
Final instance budget: 71 %
```

### 33.2 Codes d'échec

```
NO_MODULE_FOR_PROFILE      CORRIDOR_PATH_NOT_FOUND
LOOP_CLOSURE_FAILED        STATE_GRAPH_UNSOLVABLE
HEAVY_ROUTE_UNAVAILABLE    DEAD_STATE_DETECTED
RETURN_PATH_BROKEN         BUDGET_EXCEEDED
SCHEMA_OUTDATED            ANCHOR_PLACEMENT_FAILED
REACHABLE_STATES_EXCEEDED  VARIANT_QUOTA_UNMET
```

### 33.3 Métriques permanentes

`R-OBS-03` — Instrumentation dès le premier jour : taux d'échec par étape · relances moyennes par carte retenue · distribution des temps de génération · distribution des tailles · taux d'échec de fermeture de boucle · distribution du nombre d'états atteignables · **taux de candidats retenus après filtre automatique** · **temps de revue humaine par carte publiée**.

> Les deux dernières sont les métriques de l'atelier : ce sont elles qui disent si `R-AT-20` est tenu.

### 33.4 Outils

`R-OBS-04` — Font partie du périmètre V1 :

| Outil | Fonction |
|---|---|
| Rejeu de seed | Régénérer une carte en un clic |
| Vue graphe logique | Dump texte + visualisation |
| Overlay connecteurs | Profils et appariements |
| Overlay volumes de nav | Navigation et volumes réservés |
| Overlay routes | Routes normales vs porteur, par état |
| Sélecteur d'état | Basculer eau et mécanismes à la volée |
| Simulateur d'événement | Proposer un événement et voir le verdict |
| **Explication de refus** | Voir **quel invariant** a rejeté un événement |
| Trace de génération | Journal étape par étape |
| Linter de module | Valider un prefab, refuser le non conforme |
| **Éditeur de retouche** | Modifier une carte générée puis revalider (`R-AT-06`) |
| **Comparateur de versions** | Différence entre deux versions d'une carte |

`R-OBS-05` — Le harnais DOIT exécuter le générateur sur **10 000 seeds** et vérifier `INV-01` à `INV-09` pour chacune.

`R-OBS-06` — Aucune carte n'est publiée si sa validation signale une seule violation.

---
---

# PARTIE V — BIBLIOTHÈQUE ET COMPÉTITION

## 34. La bibliothèque

`R-CO-77` — Le jeu expose une **bibliothèque de cartes publiées**, qui s'enrichit chaque semaine et n'est jamais remplacée.

| Mode | Cartes | Tentatives | Classement |
|---|---|---|---|
| **Libre** (`FREE`) | Toute la bibliothèque | Illimitées | Aucun |
| **Classé** (`RANKED`) | Les 10 cartes de la rotation hebdomadaire | Pool de 30, max 3 par carte et catégorie | Complet |

`R-CO-02` — `FREE` est le mode par défaut et le mode d'entrée.

`R-CO-03` — `RANKED` est un mode d'optimisation assumé : le joueur y apprend la carte, c'est le principe.

> **Conséquence de la v2.0.** Le contenu n'est plus infini mais **accumulé et contrôlé**. Chaque carte a été relue. Une bibliothèque de cinquante cartes soignées vaut mieux qu'une infinité de cartes que personne n'a jamais regardées — et c'est ce que permet l'atelier.

`R-CO-69` — Le classement d'une carte est **masqué jusqu'à la première tentative** du joueur sur cette carte.

`R-CO-78` — La rotation hebdomadaire DOIT mêler cartes nouvelles et cartes anciennes de la bibliothèque. Une rotation entièrement neuve interdirait toute maîtrise ; une rotation figée épuiserait l'intérêt.

---

## 35. Cycle hebdomadaire

`R-CO-04` — Chaque semaine, **10 cartes** composent la rotation classée.

`R-CO-05` — La rotation DOIT couvrir plusieurs archétypes.

`R-CO-06` — La rotation a lieu le **lundi à 08:00 UTC**.

`R-CO-72` — **Toute logique serveur liée au cycle est exprimée exclusivement en UTC** : fermeture, gel des classements, publication, récompenses, décompte des tentatives.

`R-CO-73` — Le client convertit en heure locale **pour l'affichage uniquement**.

`R-CO-08` — Une version de carte en rotation est **immuable**.

`R-CO-09` — Si un défaut bloquant est découvert, la carte est **retirée du classé** et son classement annulé. Elle n'est jamais corrigée en place ; une nouvelle version est publiée au cycle suivant.

`R-CO-70` — Lorsqu'une carte est retirée, le plafond hebdomadaire passe à **9 000 pour tous**, sans redistribution.

---

## 36. Tentatives

`R-CO-10` — Pool hebdomadaire de **30 tentatives** `[À CALIBRER]`, plafond de **3 par carte et par catégorie**.

`R-CO-11` — Seul le **meilleur score valide** est conservé.

`R-CO-60` — **Point de consommation :** une tentative est consommée à l'instant où tous les joueurs ont chargé la carte et où la phase `EXPEDITION` commence.

> Sans point précis, un joueur quitte après quelques secondes et relance jusqu'à obtenir des conditions à son goût.

`R-CO-61` — En escouade, chaque membre DOIT disposer d'une tentative, et **toutes sont consommées simultanément**.

`R-CO-74` — **Remboursement — liste fermée :** plantage du serveur · échec de chargement de la carte · fermeture de session par Roblox avant le début de `EXPEDITION` · erreur serveur invalidant officiellement la course.

`R-CO-75` — **Aucun remboursement :** déconnexion volontaire · mort rapide · composition d'équipe défavorable · carte jugée difficile · abandon après le début.

`R-CO-76` — Un joueur sans tentative disponible ne peut pas entrer en `RANKED`. Son escouade PEUT lancer la même carte en `FREE`.

`R-CO-13` — Les tentatives NE DOIVENT JAMAIS être achetables ni rechargeables.

---

## 37. Équité et score

`R-CO-24` — Ce qui est exigé n'est pas le déterminisme d'exécution — impossible sur Roblox, où physique, réseau, framerate et ordonnancement de l'IA ne le sont pas — mais **l'équité des conditions initiales**.

**Identique pour tous :** structure, mécanismes, verrous, états initiaux, emplacement et type de chaque piège, points d'apparition et types d'ennemis, emplacement/classe/valeur de chaque butin, courbe de Danger, catalogue d'événements admissibles.

**Autorisé à varier :** issues de combat, trajectoires de patrouille, physique fine, choix d'un événement parmi les candidats admissibles.

`R-CO-25` — **Aucun tirage aléatoire ne DOIT affecter la valeur du butin ni sa présence.**

`R-CO-17` — La formule de score est **unique** pour les deux modes (`R-GD-07`).

`R-CO-18` — **Aucun « bonus de difficulté ».** Un terme constant appliqué à tous les scores d'une même carte ne change aucun classement.

`R-CO-19` — **Aucun malus sur l'usage des kits de réanimation.** La rareté des kits est déjà leur coût, et un malus contredirait le bonus de coopération.

`R-CO-20` — À score égal, départage par **horodatage serveur de soumission**, le plus ancien l'emportant.

### 37.1 Majorant extractible

`R-CO-21` — Chaque carte expose `maxExtractableValue`, calculée à la publication.

`R-CO-22` — C'est un **majorant**, pas un optimum : la somme des valeurs de tout le butin possédant, dans au moins un état atteignable, une route d'extraction valide.

> Le véritable optimum — quel sous-ensemble une équipe peut extraire compte tenu de la capacité, du temps et du Danger — est combinatoirement difficile et sans intérêt pratique.

`R-CO-23` — Tout score supérieur au majorant majoré des bonus maximaux est **automatiquement rejeté**. C'est le meilleur signal anti-triche du système : exact, serveur, incontournable.

---

## 38. Classements

`R-CO-26` — Chaque carte possède son classement, par catégorie, attaché au couple `(mapId, version)`.

`R-CO-27` — Le premier reçoit le titre de **champion de carte**.

`R-CO-28` — Les scores bruts NE DOIVENT JAMAIS être additionnés entre cartes.

`R-CO-30` — Barème **continu**, pas par paliers :

```
Rang 1 à 10 — table fixe :
  1er : 1000   2e : 950   3e : 910   4e : 875   5e : 845
  6e :  820    7e : 800   8e : 785   9e : 770  10e : 760

Rang 11 à N, si N > 11 :
  p      = (rang - 11) / (N - 11)
  points = 100 + 660 × (1 - p)^1.6

Cas particulier N = 11 : rang 11 = 760

Carte terminée mais mal classée : jamais moins de 100
Carte non tentée, ou sans butin sécurisé : 0
```

Le raccord est exactement continu : au rang 11, `p = 0`, donc 760.

> Un barème par paliers laisserait la majorité de la population à exactement 100 points semaine après semaine — aucun signal de progression, donc aucune raison de rejouer.

`R-CO-62` — Le barème DOIT être simulé sur **20, 100, 1 000 et 10 000** joueurs avant verrouillage.

`R-CO-31` — Score hebdomadaire = somme des points sur les 10 cartes. Plafond 10 000, plancher de participation complète 1 000.

`R-CO-32` — Les 10 cartes comptent. Une carte non jouée rapporte zéro.

`R-CO-33` — Catégories V1 : **`SOLO`** et **`SQUAD`** (2 à 4).

> Quatre catégories × dix cartes = 40 classements. Sur une population de lancement, la plupart compteraient une poignée d'entrées, où « top 10 » signifierait « tout le monde ».

`R-CO-36` — **Le classement officiel est centré sur le joueur.** Chaque joueur éligible reçoit le score de la course et les points correspondants.

`R-CO-63` — La composition d'escouade est un **record secondaire**, sans classement cumulé.

`R-CO-34` — Un joueur PEUT changer de coéquipiers librement.

`R-CO-35` — Chaque tentative enregistre : participants, catégorie, score, `(mapId, version)`, `generatorVersion`, durée, horodatage, événements notables.

---

## 39. Éligibilité et intégrité

`R-CO-64` — **Le score est un attribut de la course, pas du joueur.** Une course produit un score unique, attribué à chaque joueur **éligible**.

`R-CO-37` — Un joueur est éligible si : présent à l'entrée · présent au moins **70 %** de la durée `[À CALIBRER]` · état serveur final complet · aucun signal d'exploitation.

> L'extraction détermine **ce qui entre dans le score**. La présence détermine **s'il en reçoit l'attribution**. Deux questions distinctes.

`R-CO-38` — La contribution NE DOIT JAMAIS être évaluée par les ennemis tués, les trésors portés ou les dégâts infligés — ces métriques défavorisent les rôles de soutien et de portage, précisément ceux que le jeu valorise.

`R-CO-39` — **Une déconnexion n'est pas une faute.** Elle produit deux effets déjà couverts : le joueur n'est pas extrait, et son temps de présence cesse de courir.

`R-CO-65` — Un joueur déconnecté au-delà du seuil de présence **reste éligible**.

`R-CO-40` — Un free-rider occasionnel est un coût accepté.

`R-CO-42` — Le score est calculé et soumis **exclusivement par le serveur**.

`R-CO-44` — Toute course d'une durée inférieure au plancher physique calculé est **signalée**.

`R-CO-45` — La télémétrie des **20 meilleures courses par carte et catégorie** est conservée jusqu'à l'archivage.

`R-CO-46` — Un score invalidé après publication est retiré et le classement recalculé.

`R-CO-47` — Les scores `FREE` n'alimentent **jamais** un classement officiel.

---

## 40. Clôture, récompenses, persistance

`R-CO-48` — Clôture, dans cet ordre : fermeture des soumissions → invalidations en attente → recalcul → verrouillage → récompenses → enregistrement des champions → archivage → nouvelle rotation.

`R-CO-49` — Une fenêtre de gel de quelques minutes sépare la fermeture du verrouillage.

`R-CO-50` — Les cartes retirées de la rotation **restent jouables en `FREE`**. Le travail de génération n'est jamais jeté.

`R-CO-71` — Les **classements** archivés sont conservés sur une fenêtre glissante de **12 semaines** `[À CALIBRER]`. Les **cartes**, elles, restent dans la bibliothèque indéfiniment.

`R-CO-51` — Toutes les récompenses sont **cosmétiques ou honorifiques**.

`R-CO-52` — **Aucun achat ne DOIT influencer un score officiel.**

`R-CO-66` — **Frontière économique générale, tous modes confondus.** Aucun achat, aucune monnaie et aucune récompense publicitaire ne DOIT jamais : modifier un score ou un classement · accorder ou recharger une tentative · permettre de franchir une arête non traversable · contourner un mécanisme, un verrou ou un puzzle · révéler une information non gratuite · modifier une capacité de déplacement, de portage, de survie ou d'endurance.

> Cette frontière est verrouillée **avant** que l'économie n'existe, parce qu'elle est impossible à rétablir après coup.

`R-CO-53` — Un bonus n'est admissible en `RANKED` que s'il est appliqué à l'identique et automatiquement à tous les participants.

### 40.1 Volumétrie

```
10 cartes × 2 catégories   = 20 OrderedDataStore
+ 2 classements généraux   =  2
+ historiques joueur       =  1 DataStore
+ bibliothèque de cartes   =  1 DataStore (snapshots versionnés)
+ progression méta          =  1 DataStore
────────────────────────────────────
Total actif                ≈ 25 stores
```

`R-CO-55` — Les écritures de classement se font **uniquement en fin de course**.

`R-CO-56` — Toute écriture DOIT être idempotente et porter un identifiant de course unique.

`R-CO-57` — Un snapshot de version est **immuable une fois écrit**, chargé une fois au démarrage du serveur.

`R-CO-67` — Les compositions d'escouade sont des attributs de course, pas des classements.

---
---

# PARTIE VI — CONTRAT TECHNIQUE DU VALIDATEUR

> Absorbe le document `VALIDATOR_CONTRACT.md` v1.0. Définit l'API, les types, les algorithmes et le format de sortie du validateur `(salle × états)`.

## 41. Principes

| ID | Principe |
|---|---|
| `VC-03` | **Pureté.** `validate` est pure : mêmes entrées → même rapport, bit pour bit. Aucun accès à `game`, `workspace`, `Instance`, `task`, ni à aucun état global mutable. |
| `VC-04` | **API unique.** Pas de `GenerationValidator` et de `RuntimeValidator` séparés. Une fonction, paramétrée par une politique. |
| `VC-05` | **Une seule représentation d'arête.** Aucun `NavGraph` ni `CarrierGraph` matérialisé. Les parcours sont des filtres. |
| `VC-06` | **Faits d'abord, invariants ensuite.** Les parcours coûteux sont calculés une fois. Un invariant ne lance jamais son propre BFS. |
| `VC-07` | **Verdict conçu avant les algorithmes.** Le format de refus est un type de premier ordre. |
| `VC-08` | **Déterminisme strict.** Aucune itération sur table associative ne DOIT influencer un résultat. |
| `VC-09` | **Immutabilité.** `simulate` ne modifie jamais l'état source. |
| `VC-10` | **Séparation erreur / échec.** Un invariant violé est un résultat normal. Une entrée malformée lève une assertion. |
| `VC-02` | Le validateur ne dépend d'**aucun spike**. L'eau n'existe pour lui que comme symbole. |

---

## 42. Types

```lua
export type RoomId       = string
export type ConnectionId = string
export type MechanismId  = string
export type LootId       = string
export type ObjectiveId  = string
export type PlayerId     = string

export type InvariantId  = string    -- "INV-01" .. "INV-17"
export type EncodedState = number    -- entier exact, clé de table
export type StateKey     = string    -- forme lisible canonique
```

`VC-11` — Tous les identifiants sont des chaînes **stables et triables**. Le tri lexicographique est le seul ordre canonique.

```lua
export type Monument = {
    monumentId : string,
    mapVersion : number,
    schemaVersion : number,
    campRoomId : RoomId,

    -- Listes ORDONNÉES par identifiant.
    rooms : { Room }, connections : { Connection },
    mechanisms : { Mechanism }, loot : { LootItem }, objectives : { Objective },

    -- Index dérivés. Lecture seule, jamais itérés.
    roomIndex : { [RoomId]: number },
    connectionIndex : { [ConnectionId]: number },
    connectionsByRoom : { [RoomId]: { ConnectionId } },

    mechanismOrder : MechanismOrder,
    initialState : GlobalState,
}

export type Room = {
    id : RoomId, fn : RoomFunction, depth : number, branchId : string?,
}

export type Connection = {
    id : ConnectionId,
    fromRoomId : RoomId, toRoomId : RoomId,
    baseProfile : ConnectorProfile,
    mechanismId : MechanismId?,
    properties : ConnectionProperties,
}

export type ConnectionProperties = {
    forwardBase : TraversalMask,
    backwardBase : TraversalMask,
    stateOverrides : { [string]: { forward: TraversalMask, backward: TraversalMask } }?,
}
```

`VC-12` — **Une connexion porte deux masques, un par sens.** Point le plus subtil du contrat : § 44.1.

```lua
export type Mechanism = {
    id : MechanismId,
    roomId : RoomId,           -- salle où il est actionnable
    scope : "GLOBAL",
    values : { string },       -- domaine ORDONNÉ, 2 ou 3 valeurs
    initial : string,
    transitions : { { from: string, to: string } },
    precondition : ((state: GlobalState) -> boolean)?,
}
```

`VC-13` — `values` est **ordonné et figé**. Son ordre détermine l'encodage et ne DOIT jamais changer après publication d'une version de carte.

`VC-14` — Une transition **irréversible** s'exprime par l'absence de la transition inverse. Aucun autre marqueur.

```lua
export type LootItem = {
    id : LootId, roomId : RoomId,
    class : "LIGHT" | "MEDIUM" | "HEAVY" | "RELIC",
    value : number,
}

export type Objective = {
    id : ObjectiveId,
    kind : "REACH_ROOM" | "ACTIVATE_MECHANISM" | "EXTRACT_LOOT",
    priority : "MANDATORY" | "OPTIONAL",
    targetRoomId : RoomId?, targetMechanismId : MechanismId?, targetLootId : LootId?,
}
```

`VC-15` — La distinction `MANDATORY` / `OPTIONAL` est **obligatoire** : c'est elle qui permet à `INV-12` de rester actif en `COLLAPSE` sans bloquer tous les effondrements (§ 47.3).

```lua
export type GlobalState = { [MechanismId]: string }

export type ValidationContext = {
    phase : ValidationPhase,
    playerRooms : { [PlayerId]: RoomId }?,
    playerOrder : { PlayerId }?,
    activeObjectives : { ObjectiveId }?,
    discoveredHeavyLoot : { LootId }?,
    carriedHeavyLoot : { { lootId: LootId, carrierId: PlayerId } }?,
    placementReport : PlacementReport?,
}
```

`VC-16` — `GlobalState` est associative, donc **jamais itérée directement**. Toute lecture ordonnée passe par `mechanismOrder`.

`VC-17` — Toute donnée du contexte destinée à être itérée est accompagnée d'une liste ordonnée.

---

## 43. Encodage des états

```lua
export type MechanismOrderEntry = {
    mechanismId : MechanismId,
    values : { string },
    valueIndex : { [string]: number },   -- 0-based
    domainSize : number,
    radixWeight : number,                -- produit des domaines précédents
}
```

`VC-18` — `mechanismOrder` est construit **une fois**, en triant par `mechanismId` croissant, puis figé et sérialisé avec la carte.

> Ce tri est la source unique du déterminisme de l'encodage. Sans lui, deux exécutions produiraient des clés différentes pour le même état, et le harnais deviendrait non reproductible sans que rien ne le signale.

```lua
function StateCodec.encode(state: GlobalState, order: MechanismOrder): EncodedState
    local code = 0
    for _, e in ipairs(order) do
        local index = e.valueIndex[state[e.mechanismId]]
        assert(index ~= nil, "VC-10: valeur de mécanisme inconnue")
        code += index * e.radixWeight
    end
    return code
end

function StateCodec.decode(code: EncodedState, order: MechanismOrder): GlobalState
    local state = {}
    for _, e in ipairs(order) do
        local index = math.floor(code / e.radixWeight) % e.domainSize
        state[e.mechanismId] = e.values[index + 1]
    end
    return state
end
```

`VC-19` — L'espace d'encodage DOIT être vérifié à la construction : `capacity = Π domainSize` et `capacity <= 2^53`.

> Marge réelle : 12 mécanismes ternaires donnent 3¹² = 531 441 codes, contre 2⁵³ ≈ 9 × 10¹⁵ représentables exactement par un `number` Luau. La contrainte n'est pas la précision — c'est `MAX_REACHABLE_STATES`.

`VC-20` — `EncodedState` est un `number` : clé de table directe, comparaison par `==`, sans allocation.

```lua
function StateCodec.toKey(state, order): StateKey
    local parts = table.create(#order)
    for i, e in ipairs(order) do
        parts[i] = e.mechanismId .. "=" .. state[e.mechanismId]
    end
    return table.concat(parts, ";")
end
```

Exemple : `"ELEVATOR=BROKEN;WATER=HIGH"`

`VC-21` — La `StateKey` est **canonique** : composants dans l'ordre de `mechanismOrder`.

`VC-22` — La `StateKey` sert **exclusivement** aux rapports, journaux et outillage. Jamais comme clé de calcul.

---

## 44. Résolution des capacités

### 44.1 Directionnalité

`VC-23` — **Une capacité de traversée est toujours relative à un sens.**

```lua
export type TraversalDirection = "FORWARD" | "BACKWARD"
-- FORWARD  : fromRoomId → toRoomId
-- BACKWARD : toRoomId   → fromRoomId
```

> **Pourquoi c'est indispensable.** Le monument contient par construction des arêtes asymétriques : raccourcis à sens unique ouvrables depuis le côté profond (`R-GD-28`), puits `DROP_ONLY` franchissables par un objet et jamais par un joueur (`R-GD-30`), mécanismes actionnables d'un seul côté, chutes non remontables.
>
> Un parcours inverse qui retournerait simplement toutes les arêtes produirait des chemins de retour **qui n'existent pas**. `INV-01` validerait alors des monuments dans lesquels une équipe se retrouve enfermée — précisément le bug que le validateur existe pour empêcher.

```lua
function Traversal.resolveCapabilities(
    connection : Connection, state : GlobalState, direction : TraversalDirection
): TraversalMask
```

`VC-24` — Cette fonction est **pure et sans allocation**. C'est le seul point du système qui traduit `(arête, état, sens)` en capacités. Toute règle de `R-EN-16` y est encodée, et nulle part ailleurs.

### 44.2 Masque et prédicats

```lua
local CAP = { WALK = 1, CLIMB = 2, SWIM = 4, HEAVY = 8, DROP_ONLY = 16 }

function Traversal.canTraverseNormally(mask)   -- joueur non chargé
    return bit32.band(mask, CAP.WALK + CAP.CLIMB + CAP.SWIM) ~= 0
end

function Traversal.canTraverseWithHeavy(mask)  -- joueur portant un HEAVY
    return bit32.band(mask, CAP.HEAVY) ~= 0
end

function Traversal.canMoveHeavyObject(mask)    -- l'objet progresse, porté OU lâché
    return bit32.band(mask, CAP.HEAVY + CAP.DROP_ONLY) ~= 0
end
```

`VC-25` — Ces trois prédicats sont **distincts et non interchangeables**. `canTraverseNormally` et `canTraverseWithHeavy` excluent `DROP_ONLY` ; seul `canMoveHeavyObject` l'inclut. Confondre les deux derniers ferait passer des joueurs par les puits.

### 44.3 Table normative en masques

| Liaison | État | `forward` | `backward` |
|---|---|---|---|
| Escalier | intact | `WALK + HEAVY` | `WALK + HEAVY` |
| Escalier | effondré | `0` | `0` |
| Ascenseur | `BROKEN` | `0` | `0` |
| Ascenseur | `FIXED` | `WALK + HEAVY` | `WALK + HEAVY` |
| Tunnel | `WATER_LOW` | `WALK + HEAVY` | `WALK + HEAVY` |
| Tunnel | `WATER_HIGH` | `SWIM` | `SWIM` |
| Échelle / corniche | — | `CLIMB` | `CLIMB` |
| Pont | `BUILT` | `WALK + HEAVY` | `WALK + HEAVY` |
| Pont | `ABSENT` | `0` | `0` |
| Raccourci unidirectionnel | fermé | `0` | `WALK` |
| Raccourci unidirectionnel | ouvert | `WALK + HEAVY` | `WALK + HEAVY` |
| Puits d'extraction | actif | `DROP_ONLY` | `0` |

`VC-26` — Cette table vit en **données**, chargée depuis la définition de connexion.

---

## 45. Accessibilité

### 45.1 Les quatre ensembles

| Ensemble | Parcours | Prédicat | Sert à |
|---|---|---|---|
| `reachable` | **avant**, depuis le camp | `canTraverseNormally` | Ce que l'équipe atteint |
| `returnable` | **arrière**, vers le camp | `canTraverseNormally` | `INV-01`, `INV-10` |
| `heavyCarry` | **arrière**, vers le camp | `canTraverseWithHeavy` | `INV-16` — route du porteur |
| `heavyExtract` | **arrière**, vers le camp | `canMoveHeavyObject` | `INV-05`, `INV-14`, `INV-15` — soupapes incluses |

`VC-27` — `heavyExtract` ⊇ `heavyCarry` par construction. Cette inclusion modélise exactement `R-GD-29` : un trésor peut sortir par un puits même si aucun joueur ne peut le porter jusqu'au camp.

### 45.2 Parcours avant

```lua
function Reachability.forwardFrom(monument, state, originId, predicate): RoomSet
    local visited = { [originId] = true }
    local queue = { originId }
    local head = 1

    while head <= #queue do
        local roomId = queue[head]; head += 1
        for _, cid in ipairs(monument.connectionsByRoom[roomId]) do
            local c = monument.connections[monument.connectionIndex[cid]]
            local neighbourId, direction
            if c.fromRoomId == roomId then
                neighbourId, direction = c.toRoomId, "FORWARD"
            else
                neighbourId, direction = c.fromRoomId, "BACKWARD"
            end
            if not visited[neighbourId] then
                if predicate(Traversal.resolveCapabilities(c, state, direction)) then
                    visited[neighbourId] = true
                    queue[#queue + 1] = neighbourId
                end
            end
        end
    end
    return visited
end
```

### 45.3 Parcours arrière — la transposition correcte

`VC-28` — Le parcours arrière **ne retourne pas les arêtes**. Il demande, pour chaque voisin `N` de la salle courante `X` : *« existe-t-il une traversée de `N` vers `X` ? »*

```lua
function Reachability.backwardTo(monument, state, targetId, predicate): RoomSet
    local visited = { [targetId] = true }
    local queue = { targetId }
    local head = 1

    while head <= #queue do
        local roomId = queue[head]; head += 1
        for _, cid in ipairs(monument.connectionsByRoom[roomId]) do
            local c = monument.connections[monument.connectionIndex[cid]]
            -- On cherche le sens qui MÈNE à roomId.
            local predecessorId, direction
            if c.toRoomId == roomId then
                predecessorId, direction = c.fromRoomId, "FORWARD"
            else
                predecessorId, direction = c.toRoomId, "BACKWARD"
            end
            if not visited[predecessorId] then
                if predicate(Traversal.resolveCapabilities(c, state, direction)) then
                    visited[predecessorId] = true
                    queue[#queue + 1] = predecessorId
                end
            end
        end
    end
    return visited
end
```

> **La différence tient en deux lignes.** En avant, on regarde le sens qui *quitte* la salle. En arrière, le sens qui *arrive*. Un puits (`forward = DROP_ONLY`, `backward = 0`) apparaît ainsi dans `heavyExtract` en remontant depuis le camp, et n'apparaît jamais dans `returnable`.

`VC-29` — Les violations de `INV-01` se calculent par une **différence ensembliste** :

```
violations(INV-01, state) = reachable(state) \ returnable(state)
```

Une seule différence par état, et non un parcours par salle. Le coût passe de `O(R × (R + C))` à `O(R + C)`.

---

## 46. Parcours imbriqué des états

```lua
function Facts.exploreStates(monument, startState, limits): StateExploration
    local order = monument.mechanismOrder
    local startCode = StateCodec.encode(startState, order)

    local visited = { [startCode] = true }
    local ordered = { startCode }        -- ordre canonique de sortie
    local queue   = { startState }
    local head    = 1

    local reachableRoomsByState, actionableByState = {}, {}

    while head <= #queue do
        local state = queue[head]; head += 1
        local code  = StateCodec.encode(state, order)

        local reachable = Reachability.forwardFrom(
            monument, state, monument.campRoomId, Traversal.canTraverseNormally)
        reachableRoomsByState[code] = reachable

        local actionable = {}
        for _, mechanism in ipairs(monument.mechanisms) do
            -- PRÉCONDITION STRUCTURELLE : la salle doit être accessible.
            if reachable[mechanism.roomId] then
                local current = state[mechanism.id]
                for _, t in ipairs(mechanism.transitions) do
                    if t.from == current
                       and (mechanism.precondition == nil or mechanism.precondition(state))
                    then
                        actionable[#actionable + 1] = mechanism.id
                        local nextState = StateReducer.applyMechanism(state, mechanism.id, t.to)
                        local nextCode  = StateCodec.encode(nextState, order)
                        if not visited[nextCode] then
                            if #ordered >= limits.maxReachableStates then
                                return { ok = false, reasonCode = "RC-STATES-EXCEEDED",
                                         countedStates = #ordered }
                            end
                            visited[nextCode] = true
                            ordered[#ordered + 1] = nextCode
                            queue[#queue + 1] = nextState
                        end
                    end
                end
            end
        end
        actionableByState[code] = actionable
    end

    return { ok = true, reachableStates = ordered,
             reachableRoomsByState = reachableRoomsByState,
             actionableByState = actionableByState }
end
```

`VC-30` — **Un mécanisme situé dans une salle inaccessible dans l'état courant ne produit jamais de transition.**

> C'est l'erreur la plus coûteuse possible sur ce module, parce qu'elle est **silencieuse**. Parcourir simplement tous les mécanismes produit des états que l'équipe ne peut pas atteindre. `INV-05` déclare alors extractible un trésor dont la route ne s'ouvre que dans un état fantôme, `INV-14` autorise des effondrements sur la foi d'états futurs inaccessibles — et le monument enferme des joueurs sans qu'aucun test ne l'ait signalé. Le validateur validerait du vide, avec une confiance parfaite.

`VC-31` — La précondition structurelle **précède** la précondition métier. L'ordre n'est pas interchangeable : la seconde lit l'état, jamais la topologie.

`VC-32` — L'exploration s'arrête **dès** que `MAX_REACHABLE_STATES` est atteint. Elle ne calcule jamais l'ensemble complet pour le mesurer ensuite.

`VC-33` — Trois règles de déterminisme, sans exception :

1. `mechanisms` et `rooms` sont **triés par identifiant** et parcourus par `ipairs` ;
2. `visited` est **jamais itérée** — l'ordre de sortie vient de la liste `ordered` ;
3. la file est un tableau consommé par index croissant, jamais `table.remove(queue, 1)`.

`VC-34` — **`pairs()` est interdit dans tout le module validateur**, y compris le code de rapport. Un lint le vérifie.

---

## 47. Faits, invariants, politiques

### 47.1 `ValidationFacts`

```lua
export type RoomSet = { [RoomId]: boolean }

export type ValidationFacts = {
    order : MechanismOrder,
    reachableStates : { EncodedState },              -- LISTE ordonnée

    reachableRoomsByState : { [EncodedState]: RoomSet },
    returnableRoomsByState : { [EncodedState]: RoomSet },
    heavyCarryRoomsByState : { [EncodedState]: RoomSet },
    heavyExtractRoomsByState : { [EncodedState]: RoomSet },
    actionableMechanismsByState : { [EncodedState]: { MechanismId } },

    everReachableRooms : RoomSet,
    everHeavyExtractRooms : RoomSet,

    metrics : FactsMetrics,
}
```

`VC-35` — `buildFacts` est appelé **une fois** par invocation de `validate`.

> Sans cette séparation, dix-sept invariants recalculeraient les mêmes parcours. Le coût serait multiplié par dix-sept, et deux invariants pourraient diverger sur ce qui est atteignable — produisant un rapport interne contradictoire.

`VC-36` — Table de lecture normative :

| Invariant | Faits lus |
|---|---|
| `INV-01` | `reachableRoomsByState`, `returnableRoomsByState` |
| `INV-02` | `reachableStates`, `reachableRoomsByState`, `objectives` |
| `INV-03` | `reachableStates`, `actionableMechanismsByState` |
| `INV-04` | `actionableMechanismsByState`, `objectives` |
| `INV-05` | `everHeavyExtractRooms`, `loot` |
| `INV-06` | `connections` (analyse statique des masques) |
| `INV-07` | `reachableRoomsByState`, `rooms.branchId` |
| `INV-08` | `monument.budget` |
| `INV-09` | `context.placementReport` |
| `INV-10` | `returnableRoomsByState`, `context.playerRooms` |
| `INV-11` | `reachableRoomsByState`, `context.playerRooms` |
| `INV-12` | `reachableRoomsByState`, `context.activeObjectives` |
| `INV-13` | `reachableRoomsByState`, `mechanisms` |
| `INV-14` | `everHeavyExtractRooms`, `context.discoveredHeavyLoot` |
| `INV-15` | `everHeavyExtractRooms`, `context.discoveredHeavyLoot` |
| `INV-16` | `heavyCarryRoomsByState`, `heavyExtractRoomsByState`, `context.carriedHeavyLoot` |
| `INV-17` | `connections`, `campRoomId` |

`VC-37` — Au runtime, les faits de l'**état courant validé** PEUVENT être mis en cache. Ceux d'un état simulé ne le sont jamais : ils sont jetés si l'événement est refusé, et remplacent le cache s'il est accepté.

### 47.2 Registre

```lua
export type InvariantModule = {
    id : InvariantId,
    label : string,
    factsUsed : { string },
    check : (monument: Monument, facts: ValidationFacts, context: ValidationContext)
            -> { InvariantVerdict },   -- vide si conforme
}
```

`VC-38` — Un invariant retourne une **liste** de verdicts. Un monument peut violer `INV-01` dans trois états distincts ; les trois DOIVENT apparaître.

`VC-39` — Un invariant est **pur** et n'écrit jamais dans `facts`.

`VC-40` — Ajouter un invariant consiste à créer un module et à l'inscrire au registre ordonné. Aucun autre fichier n'est modifié. C'est le critère qui valide l'architecture.

### 47.3 Politiques

```lua
export type ValidationPhase = "GENERATION" | "PRE_LAUNCH" | "RUNTIME" | "COLLAPSE"
export type InvariantPolicy = { [InvariantId]: boolean }
```

| Invariant | `GENERATION` | `PRE_LAUNCH` | `RUNTIME` | `COLLAPSE` |
|---|:--:|:--:|:--:|:--:|
| `INV-01` à `INV-08` | ✅ | ✅ | — | — |
| `INV-09` Intégrité géométrique | — | ✅ | — | — |
| `INV-10` Non-piégeage | — | — | ✅ | ✅ |
| `INV-11` Aucun joueur supprimé | — | — | ✅ | ✅ |
| `INV-12` Objectif préservé | — | — | ✅ | ⚠️ `MANDATORY` seulement |
| `INV-13` Élément d'énigme | — | — | ✅ | ❌ suspendu |
| `INV-14` Lourd non découvert | — | — | ✅ | ❌ suspendu |
| `INV-15` Lourd découvert | — | — | ✅ | ❌ suspendu |
| `INV-16` Lourd en transport | — | — | ✅ | ✅ |
| `INV-17` Sanctuaire du camp | — | — | ✅ | ✅ |

`VC-41` — Une politique DOIT être **exhaustive** : chaque invariant du registre y figure explicitement. Une clé manquante lève une erreur de contrat, jamais un `false` implicite.

> Un `false` implicite désactiverait silencieusement tout nouvel invariant dans les politiques existantes.

`VC-42` — **`INV-12` en `COLLAPSE` : restreint aux objectifs `MANDATORY`.** Le seul objectif obligatoire en effondrement est l'extraction. Maintenir l'invariant sur les objectifs optionnels ferait rejeter presque tous les effondrements, alors que `R-EN-21` autorise le monument à condamner du butin.

`VC-43` — **`INV-13` en `COLLAPSE` : suspendu.** Les puzzles n'ont plus d'objet ; si un mécanisme conditionne la sortie, il est couvert par `INV-10`, qui reste actif.

> Sans ces deux restrictions, `R-EN-24` ferait que le monument cesserait simplement de se refermer, et la pression finale du jeu disparaîtrait sans qu'aucune erreur ne soit levée.

---

## 48. Verdict et rapport

```lua
export type InvariantVerdict = {
    ok : boolean,
    invariantId : InvariantId,
    reasonCode : ValidationReasonCode?,
    message : string?,               -- lisible, jamais analysé par du code
    context : ValidationFailureContext?,
}

export type ValidationReport = {
    ok : boolean,
    phase : ValidationPhase,
    checkedInvariants : { InvariantId },     -- ordonné
    failures : { InvariantVerdict },
    metrics : ValidationMetrics,
}

export type ValidationMetrics = {
    reachableStateCount : number, roomCount : number, connectionCount : number,
    bfsRuns : number, durationMs : number, factsCacheHit : boolean,
}
```

`VC-44` — `checkedInvariants` liste ce qui a été **réellement vérifié**, pas ce qui existe. Un rapport favorable sous politique restrictive ne DOIT pas pouvoir être confondu avec un rapport favorable complet.

```lua
export type ValidationFailureContext =
      RoomFailureContext | ConnectionFailureContext | StateFailureContext
    | MechanismFailureContext | LootFailureContext | PlayerFailureContext

export type LootFailureContext = {
    kind : "HEAVY_LOOT",
    lootId : LootId, roomId : RoomId, stateKey : StateKey,
    blockingConnections : { ConnectionId },
}
```

`VC-45` — Le champ `blockingConnections` est **obligatoire** partout où il a un sens. C'est lui qui permet de surligner l'arête fautive plutôt que d'afficher un message.

`VC-46` — Un code de raison est **stable** et ne change jamais de signification. Le `message` est destiné à l'humain ; le code au tri, aux métriques et aux tests.

`VC-47` — Le rapport DOIT suffire, **seul**, à alimenter l'outil « voir pourquoi un événement est refusé », sans rappel du validateur ni recalcul.

---

## 49. Simulation transactionnelle

```lua
StateReducer.applyMechanism(state: GlobalState, id: MechanismId, value: string): GlobalState
StateReducer.simulate(state: MonumentRuntimeState, event: Event): MonumentRuntimeState
StateReducer.commit(state: MonumentRuntimeState, event: Event): MonumentRuntimeState
```

`VC-48` — `applyMechanism` et `simulate` retournent **toujours une nouvelle table**. Un test dédié compare l'état source avant et après appel.

> Un `simulate` qui muterait produirait un état corrompu à chaque événement refusé — c'est-à-dire dans le cas nominal, puisque le refus est un régime de fonctionnement normal.

`VC-49` — `commit` n'est **jamais** appelé avant un rapport favorable. Aucun chemin de code ne DOIT permettre l'inverse.

`VC-50` — Deux natures d'anomalie, strictement distinguées :

| Nature | Exemple | Comportement |
|---|---|---|
| **Échec de validation** | `INV-01` violé dans l'état 7 | `report.ok = false`, verdict détaillé |
| **Erreur de contrat** | Connexion vers une salle inexistante, camp absent, `schemaVersion` obsolète, politique incomplète | `assert` immédiat |

> Traiter une entrée malformée comme un échec d'invariant masquerait un bug du générateur derrière un rejet de carte.

---

## 50. Budget de performance

`VC-51` — Coût dominant, pour `S` états, `R` salles, `C` connexions : `O(S × 4 × (R + C))`.

Cible V1 : `S = 128`, `R = 45`, `C ≈ 60` → environ 54 000 visites d'arête.

| Contexte | Budget |
|---|---|
| Validation de publication complète | < 20 ms |
| Validation `RUNTIME` d'un événement | **< 5 ms** |
| Harnais, 10 000 seeds | < 5 min |

`VC-52` — Le budget `RUNTIME` est le seul contraignant : il est payé à chaque événement proposé, y compris ceux qui seront refusés. S'il n'est pas tenu, la réponse est de réduire `MAX_REACHABLE_STATES`, **jamais** d'affaiblir un invariant.

---

## 51. Structure des modules

```
Validator/
├── init.lua                    -- validate()
├── Types.lua
├── ReasonCodes.lua
├── StateCodec.lua
├── Traversal.lua
├── Reachability.lua
├── Facts.lua
├── StateReducer.lua
├── Policies.lua
└── Invariants/
    ├── init.lua                -- registre ordonné
    ├── INV01_ReturnToCamp.lua
    └── ...
```

`VC-53` — Aucun fichier de ce dossier ne DOIT contenir `game`, `workspace`, `Instance`, ni `pairs`. Un test le vérifie par analyse de source.

---

## 52. Plan de tests

**Encodage.** Deux états identiques → même clé · l'ordre de construction de la table ne change pas la clé · valeurs distinctes → codes distincts · `decode(encode(s)) == s` sur tout le domaine · `StateKey` canonique · dépassement signalé par `RC-STATES-EXCEEDED` · espace hors précision → assertion.

**Capacités et direction.** Masque symétrique · raccourci fermé : `backward` seul · puits : `canMoveHeavyObject` vrai en `FORWARD`, `canTraverseNormally` faux dans les deux sens · tunnel inondé : normal oui, portage non · ascenseur `FIXED`/`BROKEN` · surcharge d'état appliquée pour chaque valeur.

**Accessibilité.** Chemin simple vers le camp · **salle atteignable sans retour possible** · branche à raccourci unidirectionnel · `heavyExtract` ⊇ `heavyCarry` avec puits · salle isolée absente des quatre ensembles · **le parcours arrière ne remonte jamais un puits**.

**Transitions.** Mécanisme accessible → transition produite · **mécanisme inaccessible → transition absente** (`VC-30`) · précondition fausse → transition absente · transition réversible · irréversible · cycle sans boucle infinie · deux exécutions → `reachableStates` identiques, même ordre.

**Invariants.** `VC-54` — **Au minimum un test positif et un test négatif par invariant.** Un invariant sans test négatif n'est pas considéré comme implémenté.

| Invariant | Scénario obligatoire |
|---|---|
| `INV-01` | Violation dans un état seulement, pas dans l'état initial |
| `INV-01` | Violation due à une arête unidirectionnelle, pas à une arête détruite |
| `INV-05` | Statue extractible **uniquement après réparation de l'ascenseur** |
| `INV-05` | Statue extractible uniquement via un puits, jamais portée |
| `INV-10` | Événement enfermant un joueur → refus |
| `INV-14` | Dernière route lourde future encore activable → acceptation |
| `INV-14` | Dernière route lourde future supprimée → refus |
| `INV-16` | Route du porteur détruite **sans** soupape → refus |
| `INV-16` | Route du porteur détruite **avec** puits accessible → acceptation |
| `INV-17` | Fermeture de la dernière arête entrante du camp → refus |

**Politiques.** Structurels actifs en `GENERATION`, runtime inactifs · l'inverse en `RUNTIME` · `INV-13`/`INV-14`/`INV-15` réellement ignorés en `COLLAPSE` · `INV-12` restreint aux `MANDATORY` · politique incomplète → erreur de contrat · `checkedInvariants` reflète la politique · même état et politique → rapport identique.

**Transactionnalité.** `simulate` ne modifie pas la source (comparaison profonde) · `commit` inatteignable après rapport défavorable · deux appels de `validate` → rapports identiques · aucun `pairs` ni symbole Roblox dans les sources.

`VC-55` — Le harnais 10 000 seeds consomme ce module **sans instancier une seule `Part`**. C'est le critère d'acceptation final.

---

## 53. Ordre de travail du validateur

| # | Livrable | Critère de sortie |
|---|---|---|
| 1 | `Types.lua`, `StateCodec.lua` | Tests d'encodage verts |
| 2 | `Traversal.lua` — table pure de capacités | Tests de direction verts |
| 3 | `Reachability.lua` — avant et arrière | Puits correctement traité |
| 4 | `Facts.lua` — parcours imbriqué | `VC-30` couvert |
| 5 | `Facts.lua` — quatre ensembles + unions | Métriques conformes au budget |
| 6 | `Invariants/` — les 17 modules | Un test positif et un négatif chacun |
| 7 | `Policies.lua` | Tests de politique verts |
| 8 | `StateReducer.lua` | Tests de transactionnalité verts |
| 9 | `init.lua` — rapport et explications | Rapport suffisant pour l'outillage |
| 10 | Harnais automatisé | 10 000 seeds, zéro violation, zéro `Part` |

`VC-56` — Aucune étape ne commence avant que la précédente ne soit verte. Chaque étape consomme la précédente.

---
---

# PARTIE VII — PLAN DE CONSTRUCTION

> Le passage du procédural hors ligne réordonne entièrement cette partie. La question n'est plus « quand le moteur sera-t-il fiable ? » mais « quand saura-t-on si le jeu est amusant ? ».

## 54. `P0` — Le prototype de plaisir

`R-GD-79` — Le premier livrable jouable est un prototype **sans générateur, sans validateur, sans compétition, sans décor**. Une seule carte, construite entièrement à la main.

> C'était impossible en v1 : la carte était un produit du générateur, donc le générateur était sur le chemin critique. Ce n'est plus le cas. `P0` peut exister avant la première ligne du moteur.

### 54.1 Contenu

| Élément | Détail |
|---|---|
| Carte | Une seule, à la main, laide, ~8 salles |
| Camp | Fonctionnel, dépôt définitif |
| Branche | Quelques salles, une profondeur réelle |
| Mécanisme d'eau | Une vanne, `WATER_LOW` / `WATER_HIGH` |
| Mécanisme d'ascenseur | À réparer, ouvre une route porteur |
| Objet `HEAVY` | Une statue |
| Joueur `BLESSÉ` | Transportable, mêmes règles que le lourd |
| Raccourci | Une porte à sens unique |
| Puits d'extraction | Un |
| Danger | 0 → 5, avec effondrement final scripté |
| Décision réelle | Déposer maintenant, ou repartir chercher la relique |

### 54.2 Les cinq questions

`R-GD-80` — `P0` existe pour répondre à cinq questions, dans cet ordre. Aucune ne se répond sur document.

1. **Est-ce agréable de ramasser et transporter une statue ?**
2. **Une équipe comprend-elle d'elle-même qu'elle devrait retourner au camp ?**
3. **Le passage de Danger 2 à Danger 4 modifie-t-il réellement son comportement ?**
4. **Une partie perdue donne-t-elle immédiatement envie d'en relancer une ?**
5. **Les joueurs racontent-ils spontanément ce qui leur est arrivé ?**

`R-GD-81` — **Si `P0` n'est pas amusant à quatre, aucun ajout de thème, de salle, d'invariant ou de carte ne le sauvera.** Le projet s'arrête ou se reconçoit à ce point, pas plus tard.

> C'est le seul point du plan où l'arrêt est un résultat acceptable. Découvrir la même chose après six mois de moteur ne le serait pas.

---

## 55. `MVP-1` — Le modèle d'états

Une fois `P0` validé, le runtime passe de scripté à piloté par le graphe.

**Contenu :** `MonumentState` complet · vecteur d'état · les quatre parcours · les 17 invariants · validateur runtime (Partie VI) · événements transactionnels · Danger pilotant des événements admissibles.

**Critère de sortie :** l'effondrement d'un pont est correctement **refusé** quand il violerait un invariant, et l'outil explique lequel.

---

## 56. `MVP-2` — L'atelier

**Contenu :** format de module + linter · générateur (graphe, lock/key, placement salles fixes / couloirs élastiques) · harnais 10 000 seeds · chaîne de filtrage · éditeur de retouche + revalidation · sérialisation et publication.

**Critères de sortie :**

- 10 000 seeds sans violation d'invariant ;
- le filtre automatique produit ≥ 20 candidats présentables sur 10 000 ;
- une carte peut être générée, retouchée, revalidée et publiée **en moins de 30 minutes de travail humain** ;
- une carte publiée par l'atelier est indistinguable, en jeu, d'une carte faite à la main.

`R-AT-23` — Le dernier critère est le seul qui compte vraiment. Si les cartes générées se reconnaissent, l'atelier a produit du volume sans qualité, ce qui est exactement ce qu'il devait éviter.

---

## 57. Périmètre V1

### 57.1 Dans le périmètre

| Domaine | Contenu |
|---|---|
| Thèmes | **1**, avec variation interne obligatoire (`R-GD-66`) |
| Modules | 20 à 30, dont 3 à 5 salles signature |
| Archétypes | 2 |
| Puzzles | 5 — eau, contrepoids, symboles, pont, ascenseur |
| Pièges | 6 |
| Ennemis | 2 types + 1 boss |
| Verbes | Marche, sprint, saut, escalade/échelle, nage |
| Mécaniques | Sac poids/valeur, `HEAVY` porté, Danger 0-5, blessé/mort, kits ×2, puits, dépôt définitif, boussole |
| Onboarding | Expédition d'initiation, létalité réduite en profondeur 0-1, spectateur confortable |
| Moteur runtime | Modèle d'états, 17 invariants, événements transactionnels |
| Atelier | Générateur, harnais, filtre, retouche, publication versionnée |
| Bibliothèque | Cartes publiées cumulatives, 2 à 5 nouvelles par semaine |
| Compétition | `FREE` + `RANKED`, rotation de 10, pool de 30 tentatives, 2 catégories, classements, points, archives |

### 57.2 Hors périmètre — explicitement

Grappin, tyrolienne, corde, poulie, double saut, plongée, parachute · 14 thèmes supplémentaires · puzzles à miroirs, horloge, colonnes, roues synchronisées · **rôles et talents asymétriques** · **progression méta** (périmètre verrouillé, implémentation reportée) · matchmaking avancé · Director optimisateur de durée et de difficulté.

### 57.3 Rôles

`R-GD-49` — **Les rôles et talents asymétriques sont hors périmètre V1. Tous les personnages ont des capacités strictement identiques.**

> Un rôle asymétrique crée une dépendance de composition — « il nous faut un Médecin » — qui contredit `R-GD-15`.

`R-GD-50` — Les mentions de « rôles de soutien » ou de « Porteur » désignent des **styles de jeu émergents**, jamais des classes formelles.

Backlog V2, si des rôles sont introduits — talents accélérateurs, jamais conditions :

| Rôle | Talent admissible | Interdit |
|---|---|---|
| Porteur | Encombrement réduit | Être seul à pouvoir déplacer un `HEAVY` |
| Éclaireur | Indices de pièges plus lisibles | Être seul à pouvoir détecter |
| Médecin | Relèvement plus rapide | Être seul à pouvoir relever |
| Technicien | Activation plus rapide | Être seul à pouvoir activer |

`R-GD-51` — Aucun rôle, présent ou futur, ne DOIT être nécessaire pour terminer une expédition ou extraire un trésor.

---

## 58. Ordre de construction

| # | Livrable | Pourquoi ici |
|---|---|---|
| **1** | **`P0` — carte manuelle jouable** | Répond aux cinq questions. Aucun moteur n'est requis. |
| **2** | Sensation du portage lourd, du blessé, du dépôt | La mécanique signature. Tout le reste en dépend. |
| **3** | Danger scripté 0 → 5, effondrement final | Vérifie que l'escalade change le comportement |
| **4** | **Validateur `(salle × états)`** — Partie VI | Sert à l'atelier, aux événements **et** au Danger. La pièce la plus rentable. |
| **5** | Modèle d'états runtime + événements transactionnels | `MVP-1` |
| **6** | Format de module + linter Studio | Tout le reste consomme ce contrat |
| **7** | Générateur : graphe, lock/key, placement | `MVP-2` |
| **8** | Harnais 10 000 seeds + filtre automatique | Transforme les bugs en compteurs |
| **9** | Éditeur de retouche + revalidation | Ferme la boucle de l'atelier |
| **10** | Outils Studio (rejeu, overlays, simulateur, comparateur) | Indispensables dès que l'atelier tourne |
| **11** | Contenu : modules, variantes, salles signature, pièges, ennemis, boss | Le générateur en a besoin pour produire de la variété |
| **12** | Décoration, bruit cosmétique, polish mobile | |
| **13** | Onboarding, expédition d'initiation, spectateur | Avant toute ouverture publique |
| **14** | Bibliothèque, publication versionnée, cycle hebdomadaire | |
| **15** | Score serveur, majorant, anti-triche | Le majorant est le meilleur signal anti-triche |
| **16** | Classements, points, clôture, récompenses | Inutile sans population |
| **17** | Progression méta (musée des reliques) | Périmètre déjà verrouillé, implémentation la plus tardive |

`R-GD-44` — Le contenu vient **après** le moteur, mais le **plaisir vient avant tout**. C'est le seul réordonnancement introduit par la v2.0, et c'est le plus important.

---
---

# ANNEXES

## Annexe A — Glossaire

| Terme | Définition |
|---|---|
| **Archétype** | Configuration nommée appliquée à un thème : quotas, états requis, familles autorisées. |
| **Atelier** | Chaîne hors ligne de génération, validation, revue, retouche et publication des cartes. |
| **Bibliothèque** | Ensemble cumulatif des cartes publiées, jouables en `FREE`. |
| **Camp** | Zone sûre, racine des deux graphes, ancre du placement, lieu de sécurisation du butin. |
| **Danger** | Entier serveur 0-5, monotone croissant, pilotant la pression et les événements. |
| **Graphe porteur** | Projection ne conservant que les arêtes franchissables avec un `HEAVY`, plus les `DROP_ONLY`. |
| **Invariant** | Propriété qui doit rester vraie ; sa violation est un bug bloquant. |
| **Majorant extractible** | Somme des valeurs du butin possédant une route d'extraction dans au moins un état atteignable. |
| **Mécanisme global** | Effet dépassant sa salle ou irréversible ; entre dans le vecteur d'état. |
| **Mécanisme local** | Réversible, effet confiné ; hors du vecteur d'état. |
| **Module** | Prefab auto-descriptif : géométrie + métadonnées + connecteurs. |
| **Profil de connecteur** | Clé discrète déterminant la compatibilité physique de deux connecteurs. |
| **Puits d'extraction** | Arête `DROP_ONLY` permettant d'envoyer un objet au camp sans y aller. |
| **Salle signature** | Salle unique, coûteuse, mémorable, à fréquence d'apparition faible. |
| **Snapshot** | Sortie sérialisée et immuable d'une version de carte, faisant foi. |
| **Variant** | Axe de variation interne d'un thème : `DRY`, `WET`, `OVERGROWN`, `RUINED`, `SIGNATURE`. |
| **Vecteur d'état** | Concaténation des valeurs de tous les mécanismes globaux. |
| **Version de carte** | Itération publiée et immuable d'une carte ; les classements y sont attachés. |

---

## Annexe B — Enums fermés

```lua
RoomFunction = "CAMP" | "ENTRANCE" | "HUB" | "TRAVERSAL" | "COMBAT"
             | "PUZZLE" | "TREASURE" | "REST" | "SECRET" | "BOSS" | "SANCTUARY"

ConnectorProfile = "DOOR_M" | "GALLERY_L" | "SHAFT_V" | "WATER_S" | "SERVICE_S"

ModuleCategory = "ROOM" | "CORRIDOR" | "ADAPTER" | "CAMP" | "SHAFT"
ModuleVariant  = "DRY" | "WET" | "OVERGROWN" | "RUINED" | "SIGNATURE"

LinkConstraint = "HORIZONTAL" | "VERTICAL_UP" | "VERTICAL_DOWN" | "GAP" | "AQUATIC"
LinkFlag       = "HEAVY_REQUIRED" | "RETURN_REQUIRED" | "LOCKED_BY"

EdgeState = "OPEN" | "LOCKED" | "FLOODED" | "DESTROYED" | "TEMP_BLOCKED"
TraversalCapability = "WALK" | "CLIMB" | "SWIM" | "HEAVY" | "DROP_ONLY"
TraversalDirection  = "FORWARD" | "BACKWARD"

LootClass   = "LIGHT" | "MEDIUM" | "HEAVY" | "RELIC"
PlayerState = "ALIVE" | "DOWNED" | "DEAD" | "SPECTATING" | "EXTRACTED"
CombatMode  = "COMBAT" | "STEALTH" | "MIXED"

GamePhase = "LOBBY" | "LOADING" | "PREPARATION" | "EXPEDITION" | "COLLAPSE" | "SCORING"
ValidationPhase = "GENERATION" | "PRE_LAUNCH" | "RUNTIME" | "COLLAPSE"

GameMode     = "FREE" | "RANKED"
TeamCategory = "SOLO" | "SQUAD"

EventType = "BRIDGE_COLLAPSE" | "ROOM_COLLAPSE" | "WATER_RISE" | "ELEVATOR_BREAK"
          | "DOOR_LOCK" | "PASSAGE_OPEN" | "HAZARD_ESCALATION"

RunRejectReason = "SCORE_ABOVE_CAP" | "DURATION_BELOW_FLOOR" | "INCOMPLETE_SERVER_STATE"
                | "PRESENCE_INSUFFICIENT" | "EXPLOIT_FLAGGED" | "MAP_WITHDRAWN"
```

`R-EN-52` — Ces enums sont **fermés**. Ajouter une valeur est un amendement de ce document.

---

## Annexe C — Codes de raison de validation

```
RC-NO-RETURN-PATH          RC-UNREACHABLE-OBJECTIVE
RC-DEAD-STATE              RC-MECHANISM-UNREACHABLE
RC-HEAVY-NO-EXTRACTION     RC-HEAVY-ROUTE-DESTROYED
RC-CARRIER-STRANDED        RC-PLAYER-TRAPPED
RC-PLAYER-IN-DELETED-ROOM  RC-VERTICAL-ONE-WAY
RC-NO-SHORTCUT-ON-BRANCH   RC-CAMP-ISOLATED
RC-BUDGET-EXCEEDED         RC-STATES-EXCEEDED
RC-PLACEMENT-INCOMPLETE
```

---

## Annexe D — Registre des décisions verrouillées

| ID | Décision | Justification |
|---|---|---|
| `D-01` | Jeu d'extraction, pas de sortie de labyrinthe | Toute la tension vient de « rentrer ou continuer » |
| `D-02` | ~~Aucun respawn en cours de partie~~ **superseded par `D-51` (v2.4)** | Le respawn immédiat détruit la tension — conservé comme **borne** : le respawn reste **fini et punitif** |
| `D-03` | Seul le butin sécurisé compte | Sans risque de perte, la boucle logistique disparaît |
| `D-04` | Portage à deux = bonus, jamais verrou | Une exigence dure casse le solo et les déconnexions |
| `D-05` | Le dépôt au camp n'augmente pas le Danger | Sinon l'optimum devient « un seul voyage » |
| `D-06` | Un seul thème en V1 | 15 thèmes = 300-450 modules, hors de portée en solo |
| `D-07` | Topologie hub + branches | Raccourcit les retours, rend les choix significatifs |
| `D-08` | Raccourcis garantis par le générateur | Espérés, ils n'existent pas |
| `D-09` | Puzzles strictement locaux | Rend le graphe d'états calculable |
| `D-10` | Director = sélecteur d'archétype, pas optimiseur | Optimiser une durée sans données, c'est optimiser des nombres inventés |
| `D-11` | Lock/key en DAG avant placement | Poser les leviers après coup produit des impossibilités |
| `D-12` | Pacing par profondeur | Le jeu est non linéaire : l'ordre topologique ne décrit pas le vécu |
| `D-13` | Le graphe exprime des contraintes, pas des verbes | Le module décide de ce qui est physiquement possible |
| `D-14` | Un seul enum de profil pour le matching | Sept attributs libres = échecs permanents + authoring ingérable |
| `D-15` | Salles fixes, couloirs élastiques | Rend la fermeture de boucle réalisable, divise le nombre de modules |
| `D-16` | Verticalité par modules « puits » bidirectionnels | Un saut non remontable casse la boucle d'aller-retour |
| `D-17` | `schemaVersion` obligatoire, module obsolète refusé | Sinon casses aléatoires et non reproductibles |
| `D-18` | Glouton + backtracking borné, pas de CSP/WFC | Un solveur générique est un projet en soi, aux échecs opaques |
| `D-19` | Validation après placement et états | Avant, elle ne valide rien de réel |
| `D-20` | Le validateur est un service runtime permanent | Les événements invalident la validation de publication |
| `D-21` | Générateur et validateur en Luau pur | Condition du harnais et de l'exécution hors ligne |
| `D-22` | Le moteur est infrastructure, le contenu est additif | Justifie l'ordre de construction |
| `D-23` | Deux modes séparés : `FREE` et `RANKED` | Une carte figée rejouable détruit la boucle de risque |
| `D-24` | On publie l'artefact sérialisé, pas la seed | Sinon un correctif modifie rétroactivement des cartes jouées |
| `D-25` | Tentatives limitées | Illimitées, le classement devient un concours de temps disponible |
| `D-26` | 2 catégories d'équipe au lancement | 40 classements sur une petite population = prestige dilué |
| `D-27` | Équité des conditions initiales, pas déterminisme | Physique, réseau et IA ne sont pas déterministes sur Roblox |
| `D-28` | Barème de points continu | Des paliers laissent la majorité sans signal de progression |
| `D-29` | Aucun achat n'influence un score officiel | Un classement à l'intégrité douteuse ne vaut rien |
| `D-30` | Rôles asymétriques hors V1 | Un rôle obligatoire contredit `D-04` |
| `D-31` | Extraction volontaire et irréversible | Supprime la circularité, renforce la décision centrale |
| `D-32` | Le butin déposé survit à la défaite | Donne leur valeur réelle aux allers-retours |
| `D-33` | Pool de 30 tentatives, plafond 3 par carte et catégorie | Plafonne sans verrouiller la catégorie |
| `D-34` | `MAX_REACHABLE_STATES` est la mesure normative | 12 mécanismes binaires = 4 096 états potentiels |
| `D-35` | Classement centré joueur | Seul modèle cohérent avec des équipes non fixes |
| `D-36` | Score = attribut de course, présence = attribution | Sépare deux questions confondues |
| `D-37` | Kits utilisables sur soi-même | Sans quoi ils n'ont aucun usage en solo |
| `D-38` | Frontière économique verrouillée avant l'économie | Un avantage vendu ne peut plus être retiré |
| `D-39` | Tentative consommée au début de `EXPEDITION` | Sans point exact, l'abandon précoce contourne le plafond |
| `D-40` | Boussole, pas de minimap | Révélerait le procédural et annulerait le dernier avantage des honnêtes |
| `D-41` | Cycle entièrement en UTC | Les bugs de fuseau surviennent deux fois par an et corrompent des classements |
| `D-42` | Verrouillage par parties | Le prototype ne dépend pas de la persistance |
| **`D-43`** | **Le générateur est un outil de production, pas un système du jeu** | **Les joueurs ne perçoivent pas le générateur, ils perçoivent une sensation. Le placer sur le chemin critique finance le volume avant d'avoir validé la qualité.** |
| **`D-44`** | **Atelier en Luau, exécuté hors ligne** | **Le validateur doit tourner aux deux endroits ; deux implémentations divergeraient sur les invariants** |
| **`D-45`** | **Toute retouche manuelle exige une revalidation complète** | **La retouche est une nouvelle source de violation d'invariant** |
| **`D-46`** | **Les versions de carte sont immuables ; l'amélioration produit une nouvelle version** | **Concilie l'amélioration continue avec l'immuabilité exigée par la compétition** |
| **`D-47`** | **`P0` — prototype de plaisir avant tout moteur** | **Le seul point du plan où l'arrêt est un résultat acceptable** |
| **`D-48`** | **Progression méta cosmétique, centrée sur le musée des reliques** | **Transforme le butin en trace plutôt qu'en monnaie abstraite, sans toucher à l'équité** |
| **`D-49`** | **Variation interne obligatoire du thème unique** | **Vingt salles identiques rendent le générateur visible en trois minutes** |
| **`D-50`** | **Aucune mort sans avertissement lisible** | **Une mort incomprise ne produit pas de la tension, elle produit un abandon** |
| **`D-51`** | **Respawn borné par un budget de vies par map (supersede `D-02`)** | **Le no-respawn strict rend le solo/sans-soigneur trop punitif. Un budget de vies FINI et param. par map garde la tension (vies limitées, butin porté perdu à la mort, Danger toujours croissant vers l'effondrement) tout en rendant le jeu accessible. Décidé par le propriétaire.** |

---

## Annexe E — Questions ouvertes

| ID | Question | Note |
|---|---|---|
| `Q-01` | Nom du jeu | Décision d'édition, sans effet sur l'architecture. |
| `Q-15` | Rythme réel de publication de l'atelier | 2 à 5 cartes/semaine en hypothèse. Ne se mesure qu'une fois l'atelier construit. |
| `Q-16` | Taille cible de la bibliothèque avant ouverture publique | Assez pour que `FREE` ne s'épuise pas, assez peu pour que chaque carte reste soignée. Probablement 15 à 25. |
| `Q-17` | Composition de la rotation hebdomadaire | Quelle proportion de cartes nouvelles vs anciennes (`R-CO-78`). À régler après observation. |

> **Questions résolues depuis la v1.3 :** `Q-06` (économie méta) est tranchée par `R-GD-62` à `R-GD-65` et `R-CO-66`. `Q-08` (minimap) par `R-GD-52`. `Q-09` (bascule UTC) par `R-CO-06`. `Q-02`, `Q-03`, `Q-04`, `Q-05`, `Q-07`, `Q-10` à `Q-14` l'étaient déjà.

---

## Annexe F — Spikes techniques

| ID | Sujet | Statut |
|---|---|---|
| `T-01` | **Implémentation de l'eau** — Terrain voxelisé vs volume custom. Ne bloque **ni** le validateur **ni** `P0` si l'eau y est scriptée. | Bloquant `MVP-2` |
| `T-02` | Contrôleur d'escalade / échelle | Bloquant `P0` |
| `T-03` | Ascenseur ancré piloté par `CFrame` avec joueur dessus | Bloquant `P0` |
| `T-04` | Pathfinding de couloir sur grille 3D | Bloquant `MVP-2` |
| `T-05` | Coût de `StreamingEnabled` sur mobile bas de gamme | Avant V1 |
| `T-07` | Taille sérialisée d'un snapshot vs limites DataStore | Bloquant bibliothèque |
| `T-08` | Budgets de requêtes `OrderedDataStore` aux heures de pointe | Bloquant compétition |
| `T-09` | Chaîne de publication en moins d'une heure humaine (`R-AT-20`) | Bloquant atelier |
| `T-10` | **Sensation du portage lourd** — prise, poids perçu, animation, abandon | **Bloquant `P0`, priorité absolue** |
| `T-11` | Runtime Luau en ligne de commande pour l'atelier | Bloquant `MVP-2` |

`T-06` — `DÉPRÉCIÉ` (découpage `task.wait()` de la génération). Sans objet depuis `D-43`.

---

## Annexe G — Changelog

| Version | Date | Modification |
|---|---|---|
| `2.5` | 2026-08-03 | **Sas de préparation + bibliothèque d'objets de contenu (playtest, décidé par le propriétaire).** (1) **SAS DE PRÉPARATION** : passer un portail du Hub n'emmène plus directement sur la map de jeu, mais sur une **map intermédiaire `Preparation`** — la phase PREPARATION (`§3.1`) rendue **PHYSIQUE**. Destination retenue **par joueur** (portée par l'attribut `Destination` du portail du Hub) ; à l'arrivée, **chrono ~60 s** `[À CALIBRER]` + départ anticipé en **marchant dans le Portal de sortie** (« GO to play »), ou **retour Hub** (« Return to hub »). Coordinateur serveur `PrepFlow` ; **couture portail unifiée `PortalScan`** (Hub + prép) : un `Model Portal` + attribut `Destination` (valeur sentinelle `@CHOISI` = map choisie par le joueur / autre valeur = téléport direct, ex. `Hub`). ⚠️ Le sas **amène** à la map ; la **boucle EXPEDITION→COLLAPSE→SCORING + budget de vies (`R-GD-86`) reste à brancher à l'arrivée** (cible du prochain chantier). (2) **BIBLIOTHÈQUE DE CONTENU** (`assets/models/`, prefabs éditables `R-RBX-15`) : objets ramassables (`R-GD-82`) rangés **par taille** `Chests/{Small,Medium,Large}` ↔ classes de butin **LIGHT/MEDIUM/HEAVY** (`LootTable`) ; 3 coffres Large (Daily/Group/VIP, meshes **soudés** en un bloc porté, racine `Loot_<id>`, valeurs distinctes) ; **`DepositPoint`** (plateforme + coffre + zone `DepositPad`, `R-GD-85`) ; particules Vitesse/Endurance (`Particles/`). **Convention : prefabs recentrés à l'origine, pivot au centre** (jamais aux coords de leur source). Props de test `Model_Caisse`/`Model_Statue` retirés. Aucun invariant / contrat de module / validateur modifié (§0.4 pt3 : pas de bump majeur). |
| `2.4` | 2026-08-03 | **Respawn borné — budget de vies par map (playtest, décidé par le propriétaire).** Amende `R-GD-16` et supersede `D-02` : le no-respawn strict devient un **budget de N vies par joueur, attribut de la map** (défaut 3, `R-GD-86`). Une **mort réelle** réapparaît au camp en **−1 vie** et **lâche le butin porté** (`§12`) ; à **0 vie** → **SPECTATEUR** définitif. La **relève depuis BLESSÉ ne coûte pas de vie** (`R-GD-87` : la coop `R-GD-74` prime). Nouvelle décision `D-51` supersede `D-02` (respawn **fini et punitif**, jamais illimité). Motif : le no-respawn strict rend le solo / sans-soigneur trop punitif ; la borne préserve la tension (vies finies, butin perdu, Danger croissant) tout en rendant le jeu accessible. Aucun invariant / contrat de module / contrat de validateur modifié (§0.4 pt3 : pas de bump majeur). |
| `2.3` | 2026-08-03 | **Prototype de coquille de navigation + bascule d'authoring (playtest, exploratoire).** (1) **HUB + PORTAILS physiques** : suppression du menu 2D et du verrouillage de mode ; on spawne sur une carte `Launch` (hall) et on **presse un bloc `Portal_<Map>`** (action « carré » manette / `E` clavier, prompt) pour se **téléporter** vers une carte de `Workspace.Maps` (`Entrainement`, `Jouer`, `Score`). Les cartes coexistent dans le monde ; **masquage par joueur** des cartes voisines (`MapVisibility`, `LocalTransparencyModifier` + labels). ⚠️ **PROTOTYPE, NON verrouillé** : le flux de phases (`§3.1`) et le mode « Jouer » de la tranche 1 (Session/SelectMode/no-respawn/extraction/spectateur, déjà codés) restent la **cible** et devront être re-branchés sur les portails (le hall ne remplace pas la boucle PREPARATION→EXPEDITION→SCORING). (2) **Workflow dév = live-sync unique** `tools/dev` (`rojo sourcemap` + `darklua` en `--watch` + `rojo serve`) ; cartes/UI vivent dans `Workspace.Maps`/`ReplicatedStorage.Assets` (full-sync + `$ignoreUnknownInstances` → les ajouts Studio du propriétaire persistent) ; **atelier `.rbxl` supprimé**, dossier généré **caché** (`.build/`). (3) Murs uniformes sur les 4 cartes. Aucun invariant/contrat de module/validateur modifié (§0.4 pt3 : pas de bump majeur). Piloté par le propriétaire. |
| `2.2` | 2026-08-02 | **Architecture d'authoring (assets éditables).** Ajout de `R-RBX-15` : le visuel retouchable (cartes, props, UI) vit en assets `.rbxmx` montés par Rojo (`assets/{ui,maps,models}`), éditable à la souris dans Studio ; les métadonnées (tags/attributs/ids) sont appliquées **en code au chargement** (couture `R-EN-09`), jamais figées dans l'asset. Premier chantier livré : 4 props (`Model_Caisse`, `Model_Statue`, `Orbe_Vitesse`, `Orbe_Endurance`) + loader `MapProps`. Aucun invariant/contrat de module/validateur modifié (§0.4 pt3 : pas de bump majeur). Détail d'arborescence dans `CLAUDE.md`. Décidé par le propriétaire. |
| `2.1` | 2026-08-02 | **Amendements de gameplay (playtest PREPARATION).** (1) **Portage universel** (`R-GD-82`) : tout objet se porte en main, un à la fois, action maintenue ; suppression du sac (`R-GD-11` déprécié, `R-GD-10/13/14` amendés). (2) **Deux ressources en course** Vitesse + Endurance (`R-GD-83`) : le sprint consomme la Vitesse, le portage draine l'Endurance ; trois barres HUD avec la Vie (`R-GD-12` amendé). (3) **Consommables au contact** vs butin à l'action maintenue (`R-GD-84`). (4) **Dépôt par zone**, extraction toujours maintenue (`R-GD-85`, `R-GD-45` inchangé). (5) Carte à relief. Aucun invariant, contrat de module ni contrat de validateur modifié (§ 0.4 pt 3 : pas de refonte majeure). Décidé par le propriétaire. |
| `2.0` | 2026-08-02 | **Refonte majeure.** (1) **Le générateur devient un outil de production hors ligne** (`D-43`) : nouvelle Partie III « L'atelier », suppression de la génération runtime, versionnage des cartes (`D-46`), revalidation obligatoire après retouche (`D-45`), atelier en Luau hors ligne (`D-44`). (2) **Fusion** du contrat technique du validateur, désormais Partie VI. (3) **Réordonnancement du plan** autour de `P0`, prototype de plaisir sans moteur (`D-47`). (4) **Intégration des retours produit** : progression méta et musée des reliques (`D-48`), variation interne du thème (`D-49`), avertissement obligatoire avant toute mort (`D-50`), onboarding et confort du spectateur (§ 14), lisibilité du score et plafonnement du bonus de temps (§ 15), positionnement et identité affichée (§ 1.3). (5) `FREE` devient une bibliothèque cumulative de cartes relues plutôt qu'un flux de seeds aléatoires. Règles dépréciées en Annexe I. |
| `1.3` | 2026-08-02 | Verrouillage par parties. Consommation et remboursement des tentatives (`D-39`). Boussole (`D-40`). Cycle UTC (`D-41`). |
| `1.2` | 2026-08-02 | Passe d'audit : extraction volontaire, butin déposé survivant à la défaite, formule de points recalée, pool de 30 tentatives, `MAX_REACHABLE_STATES`, classement centré joueur, rôles hors V1. |
| `1.1` | 2026-08-02 | Ajout de la compétition et de la persistance, avec douze corrections. |
| `1.0` | 2026-08-02 | Consolidation initiale des quatre documents de conception. |

---

## Annexe H — État de verrouillage

### H.1 Verrouillé

**Parties I, II, IV, VI, VII** — jeu, modèle runtime, contrat de production, contrat du validateur, plan. Toute production en dérive exclusivement.

- [x] Décisions structurantes arbitrées (`D-01` à `D-50`)
- [x] Invariants définis et bornés (`INV-01` à `INV-17`, `R-EN-53`)
- [x] Contrat de module versionné
- [x] Contrat du validateur complet, tests spécifiés
- [x] Périmètre V1 arrêté, hors-périmètre explicite
- [x] Ordre de construction accepté
- [ ] `T-02`, `T-03`, `T-10` — bloquants `P0`
- [ ] Valeur V1 de `MAX_REACHABLE_STATES` mesurée

### H.2 Stabilisé

**Partie III (atelier)** — les règles sont cohérentes, mais le rythme réel et le taux de filtrage ne se mesurent qu'une fois l'outil construit (`Q-15`, `T-09`, `T-11`).

**Partie V (bibliothèque et compétition)** — en attente de `T-07`, `T-08`, `R-CO-62` et `Q-16`.

### H.3 Point de départ

`P0` peut commencer **immédiatement**. Il ne dépend d'aucun spike non levé hormis `T-02`, `T-03` et `T-10`, qui font partie de son périmètre. Le validateur (étape 4) ne dépend d'aucun spike.

---

## Annexe I — Règles dépréciées

> Conservées conformément au § 0.3. Ne jamais réutiliser un identifiant déprécié.

| ID | Règle | Motif |
|---|---|---|
| `R-GD-11` (v2.0) | « Capacité de sac de base : 100 unités » | Déprécié v2.1 : plus de sac (portage universel `R-GD-82`) ; la contrainte passe à la barre d'Endurance (`R-GD-83`). |
| `R-GD-05` (v1) | « La phase `GENERATION` DOIT être terminée avant l'arrivée du premier joueur » | Reformulée : il n'y a plus de génération runtime (`D-43`). |
| `R-EN-08` | « Le générateur résout un problème sous contraintes et a le droit d'échouer » | Absorbée par `R-AT-09` : l'échec n'est plus un risque, c'est du temps machine. |
| `R-EN-45` | Plafond de relances + graphe de repli simplifié | Sans objet hors ligne (`R-AT-10`). |
| `R-EN-48` | Élagage des résidus de placement | Fusionnée dans `R-EN-47`. |
| `R-EN-49` | « La validation logique est en 9, après le placement » | Absorbée par la chaîne atelier (§ 24). |
| `R-EN-50` | « Il existe un point d'échec explicite avec reseed » | Absorbée par `R-AT-09` et `R-AT-10`. |
| `R-EN-55`, `R-EN-56` | Annonce du prochain livrable | Sans objet : le contrat est désormais la Partie VI. |
| `R-EN-57` | « `T-01` ne bloque pas le validateur » | Absorbée par `VC-02`. |
| `R-RBX-05` | Découpage de la génération par `task.wait()` | Plus de génération sur serveur. |
| `R-RBX-06` | Génération sur reserved server avant l'arrivée des joueurs | Idem. |
| `R-CO-14` | « La génération hebdomadaire est un processus outillé hors production » | Remplacée par toute la Partie III. |
| `R-CO-71` (v1.3) | Purge des snapshots après 12 semaines | Corrigée : seuls les **classements** sont purgés ; les cartes restent dans la bibliothèque. |
| `T-06` | Découpage `task.wait()` de la génération | Sans objet. |
