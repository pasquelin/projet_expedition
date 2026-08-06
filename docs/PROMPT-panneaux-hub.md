# Prompt de session — LES PANNEAUX DE SCORE DU HUB

> À lire avec `CLAUDE.md`, `docs/EXPEDITION_CORE.md` (§10, §9), `docs/ETAT-ET-SUITE.md` et
> `docs/PROMPT-scores.md` (dont cette session est la **façade visible**).
> Tout ce qui suit a été **mesuré dans la place** (`Workspace.Maps.Hub.Boards`), pas supposé.

---

## 1. Ce qui existe déjà dans le Hub (inventaire exact)

`Workspace.Maps.Hub.Boards` contient **10 panneaux** du kit acheté. Chacun suit le même schéma :
un `Text` (Part) portant un **`BillboardGui`** = le titre flottant, et un **`GUIHolder`** = la surface
d'affichage. Les noms viennent du jeu d'origine du kit (un clicker à pets) : **ils ne veulent rien dire
pour Expedition**.

| Panneau | Surface | Ce qu'il sait déjà faire | Titre actuel |
|---|---|---|---|
| **`TotalClicks`** | `SurfaceGui` Front (50 px/stud) avec **4 `ScrollingFrame` : `Daily` / `Weekly` / `Monthly` / `AllTime`** | un **classement à 4 périodes**, déjà découpé | « Total Taps » |
| **`LiveLB`** | `SurfaceGui` **Back** : `ScrollingFrame` + un **`Template`** (avatar `rbxthumb`, pseudo, texte d'action, image d'objet, rareté, heure) | un **fil d'actualité en direct**, ligne par ligne | « LIVE HATCHING BOARD » |
| `GlobalLuckBoost` | `SurfaceGui` Front + `Holder` (Frame) | une **valeur globale** mise en avant | — |
| `GlobalTapBoost` | idem | idem | — |
| `PetPower`, `RobuxSpent`, `SecretHatched`, `TotalRebirths`, `TotalGems`, `TimePlayed` | `GUIHolder` **sans SurfaceGui** | rien : la surface est à créer | « Total Gems », « Time Played »… |

Autrement dit : **le classement multi-périodes et le fil en direct sont déjà bâtis** (structure + gabarit
de ligne). Six panneaux n'ont qu'un socle et un titre.

Aucun code ne lit `Boards` aujourd'hui — `grep` : zéro occurrence dans `src/`.

---

## 2. Ce que le CORE demande (§10)

- Le score est **calculé exclusivement côté serveur**.
- Il s'affiche sur l'écran de fin **et dans la ZONE DE SCORE du Hub** (roadmap PARTIE IV, non cochée).
- Données à tracker, **arrêtées** : meilleur butin, meilleur temps, parties jouées, rôle le plus joué,
  nombre de morts — **agrégées par jour et par semaine**.
- **Classement global compétitif** : le meilleur du jour et de la semaine gagnent une récompense
  **cosmétique / honorifique**. La **formule exacte reste à définir** (le CORE l'assume).
- Garde-fou : « un joueur DOIT pouvoir expliquer pourquoi une course a mieux valu qu'une autre ».

---

## 3. Le blocage à connaître AVANT de commencer

**Il n'y a aucune persistance dans le dépôt** (`grep DataStore` sur `src/` : 0 résultat). Conséquence
directe sur ce qu'on peut afficher :

| Panneau | Marche SANS persistance ? |
|---|---|
| `LiveLB` (fil des extractions) | ✅ oui — événements du serveur courant, en mémoire |
| Valeurs globales (`GlobalTapBoost`…) | ✅ oui si c'est « du serveur courant » ; ❌ si c'est « de tous les temps » |
| Classement `Daily` / `Weekly` / `AllTime` | ❌ **non** — exige `OrderedDataStore` |

→ **Deux stratégies possibles**, à trancher avec le propriétaire :
**(A)** faire d'abord ce qui vit sans persistance (fil en direct + panneaux du serveur courant), pour voir
le Hub s'animer tout de suite ; **(B)** faire la persistance d'abord (`docs/PROMPT-scores.md` étape B),
puis brancher les panneaux dessus. **(A) est recommandé** : c'est immédiatement visible, ça valide les
gabarits du kit, et ça ne jette rien — les mêmes vues se rebrancheront sur les vraies données.

---

## 4. À trancher avec le propriétaire

1. **Quel panneau montre quoi ?** Proposition, alignée sur les données arrêtées du CORE §10 :
   `TotalClicks` (4 périodes) → **classement du meilleur butin extrait** · `LiveLB` → **fil des
   extractions** (« @Joueur a extrait 12 400 · il y a 2 min ») · `TotalGems` → butin total extrait ·
   `TimePlayed` → meilleur temps d'expédition · `TotalRebirths` → parties jouées · `SecretHatched` →
   reliques rapportées (§6.2) · `PetPower` / `RobuxSpent` / `GlobalLuckBoost` / `GlobalTapBoost` → à
   attribuer ou à **masquer** tant qu'ils n'ont pas de sens.
2. **Renommer les panneaux, ou table de correspondance ?**
   **(A)** les renommer en Studio selon la convention du dépôt (`Board_<Stat>`, comme `Loot_<id>`,
   `Orb_<KIND>`, `Portal_<Map>`) : cohérent avec le catalogue, mais c'est **ton travail à la souris** sur
   10 modèles. **(B)** garder les noms du kit et déclarer la correspondance dans un fichier de données.
   ⚠️ (B) laisse des noms mensongers dans l'Explorer pour toujours ; **(A) est recommandé**.
3. **Un panneau « MOI »** (mon total, mon Level, mon meilleur run) en plus des panneaux globaux ? Le CORE
   parle de la « zone de score » sans trancher. Un `SurfaceGui` par joueur n'est pas possible sur une
   surface partagée : il faudrait un panneau personnel (affichage local) ou un écran 2D à l'approche.
4. **Les titres sont en anglais et en dur** (« Total Taps », « LIVE HATCHING BOARD »). Le projet a une
   localisation (`Loc`, `Languages/fr|en`) : tous les libellés doivent passer par des **clés**, pas du
   texte. Confirmer les intitulés français.
5. **Fréquence de rafraîchissement** : le fil en direct est événementiel (à chaque extraction) ; les
   classements, eux, n'ont pas besoin de plus d'un rafraîchissement par minute. À confirmer, ça décide de
   la charge réseau.

---

## 5. Plan proposé (TDD, ⛔ zéro duplication, kit obligatoire)

**A. Couture + déclaration**
- Une déclaration unique (`src/shared/Declarations/Boards.luau`, zone PURE) : pour chaque panneau, sa
  **clé de stat**, son **type d'affichage** (`FEED` / `RANKING` / `VALUE`) et sa **clé de libellé** (`Loc`).
- Le loader de carte pose la couture par nom, comme pour tout le reste (`MapLoader` → `MapProps`) :
  ⛔ ne pas inventer un second mécanisme de reconnaissance.
- **Ajouter la ligne au catalogue du `README.md`** — règle explicite de `CLAUDE.md`, et c'est la doc que
  le propriétaire suit pour éditer le Hub.

**B. Source de vérité serveur**
- Un service unique (`BoardService`) qui **agrège** et **diffuse** ; le calcul de ce qui vaut quoi reste
  dans un **cœur pur** testable, jamais dans le service.
- Le fil : `ScoreService` émet déjà un récap en fin de partie — **s'y abonner** plutôt que de recompter.
- Autorité serveur totale : les panneaux sont **en lecture seule**, le client ne calcule rien.

**C. Rendu**
- Réutiliser les gabarits DÉJÀ dans le kit : le `Template` de `LiveLB` (avatar + pseudo + texte + heure)
  et les 4 `ScrollingFrame` de `TotalClicks`. ⛔ ne pas redessiner ce qui existe.
- Pour les 6 panneaux sans surface : créer le `SurfaceGui` via `Theme`/`UiTemplate` (seul repli autorisé),
  avec la même typographie que le kit (`FredokaOne`, contour noir).
- `rbxthumb://type=AvatarBust&id=<userId>` est déjà utilisé par le gabarit : c'est la bonne façon
  d'afficher un avatar, sans appel HTTP.

**D. Vérification**
`multiplayer_playtest` 2 clients : finir une partie, voir la ligne apparaître dans le fil et les
compteurs bouger. Puis `stylua` + `lune run tools/ci` verte.

---

## 6. Pièges de ce dépôt (coûteux si oubliés)

- **Les cartes ne sont plus live-syncées.** Le Hub vit dans `map.rbxl`. Une modification côté fichier
  n'apparaît **pas** dans la place : la pousser via le MCP (`import_rbxm`) ou rouvrir la place. Dans
  l'autre sens **`Ctrl+S` suffit** (`save-maps --watch` réécrit `assets/maps/Hub.rbxm` tout seul).
- **Un agent ne peut pas faire `Ctrl+S`** : toute édition faite dans Studio est perdue au rechargement
  tant que le propriétaire n'a pas sauvegardé.
- **Rojo se déconnecte à chaque `Play`** : reconnecter avant de conclure quoi que ce soit d'un test.
- **⛔ GUI custom interdite** : tout composant doit venir du kit (`ReplicatedStorage.Assets.UI.ItemShopUI`)
  via `Theme`/`UiTemplate`. Ici, une grande partie du travail visuel est **déjà faite dans les panneaux** :
  le réflexe doit être de remplir les gabarits, pas d'en créer.
- Le Hub porte un **pivot décalé de 43 studs** (antérieur) : ne pas s'appuyer sur `GetPivot()` pour
  positionner quoi que ce soit dans le Hub, prendre la bounding-box ou les parts elles-mêmes.

---

## 7. Dépendance à ne pas oublier

Ce chantier **montre** des données ; il n'en produit pas. Tant que `docs/PROMPT-scores.md` n'est pas fait :
`ScoreCore` reste débranché (le total affiché est le butin brut, sans morts ni bonus), il n'y a ni XP ni
Level, et rien ne survit à la partie. Les panneaux « jour / semaine / all-time » resteront donc vides ou
factices jusqu'à la persistance — **c'est acceptable si c'est assumé**, pas si on l'oublie en route.
