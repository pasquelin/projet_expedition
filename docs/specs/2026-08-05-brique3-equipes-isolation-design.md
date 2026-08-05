# Spec — Brique 3 : équipes persistantes + isolation par serveurs réservés

> **Statut** : design (brainstorming 2026-08-05). Source de vérité de design = `docs/EXPEDITION_CORE.md`.
> Cette spec **remplace la « brique 3 »** esquissée dans `docs/specs/2026-08-05-boucle-expedition-design.md`
> (§« Isolation par serveurs réservés »). **Non testable en Studio** (voir §12) : validation en jeu publié.
>
> **Spec jetable** : une fois livré et coché, la vérité repasse dans le code + le CORE.

---

## 1. Objectif & décisions verrouillées

Passer du **serveur unique partagé** (brique 2) à un modèle **équipes persistantes + isolation** :

- **Hub PUBLIC** (sharded, on voit les inconnus) = **porte d'entrée / matchmaking / social**. On y forme et
  garde son équipe, on choisit les maps (portails des mondes).
- **Expédition ISOLÉE** : entrer sur une map = partir dans une **salle réservée** (privée). Un joueur **sans
  équipe** part **seul** ; une **équipe** part **ensemble** ; **aucun inconnu** dans une expédition.
- **Équipe (party) PERSISTANTE** : elle te suit partout (Hub ↔ maps), survit aux parties — **on n'invite
  qu'une fois**. On la quitte **volontairement** uniquement. **Max 4. Pas de chef.**
- **Référent** : l'équipe n'a **qu'une partie en cours à la fois**, définie par le **1er membre parti**.
- **Regroupement fiable malgré le sharding** : un **carnet d'équipe cross-serveur** + un bouton
  **« Rejoindre mon équipe »** garantissent qu'on retrouve toujours les siens (aucune dépendance à « quel
  Hub »).
- **Une seule place** publiée ; le rôle (Hub public vs serveur de match réservé) est décidé au boot via
  `game.PrivateServerId`.

Décisions de brainstorming (verrouillées) : une place + serveurs réservés ; Hub public avec inconnus ;
serveur-d'abord/invite (l'invité rejoint l'équipe) ; équipe persistante ; référent sans chef ; popup
Rejoindre/Quitter ; rejoindre uniquement pendant la préparation de l'équipe.

---

## 2. Architecture des serveurs (une place, deux rôles)

| | **Serveur HUB** (`game.PrivateServerId == ""`) | **Serveur MATCH** (`PrivateServerId ~= ""`) |
|---|---|---|
| Rôle | Public, sharded. Accueil, social, portails, invitations, regroupement. | Réservé, privé. Une **prépa + expédition** pour UNE équipe (ou un solo). |
| Boucle | **Pas** de boucle de match. | La boucle existante **inchangée** (`PrepFlow`→`MatchController`→`ExpeditionStart`→`MatchResolver`), transport-indépendante (déjà conçue ainsi). |
| Entrées | (a) un joueur entre dans un portail de monde ; (b) un joueur arrive (nouveau / invité / « Rejoindre »). | Lit son contexte dans le TeleportData (partyId, accessCode, dest). |
| Sorties | Réserve un serveur MATCH + téléporte. | Fin de match → **téléporte le groupe** vers le Hub public. |

> Les deux rôles vivent dans la **même place** (donc le même code / `Workspace.Maps` avec Hub + maps).
> `Main.server` **branche** au boot selon `game.PrivateServerId`. La logique de match ne parle **jamais**
> directement à `TeleportService` (cf. §5).

### 2bis. Mode DEV LOCAL (dégradation gracieuse) — le dev en Studio reste possible

`ReserveServer`/`TeleportAsync`/`MemoryStore`/`MessagingService` **n'existent pas en Studio**. Pour garder le
**workflow dév live** (`./tools/dev` + Studio « Play with N players »), tout le transport et le carnet ont un
**MODE LOCAL** (détecté via `RunService:IsStudio()`, sinon probe) :

| | Publié (LIVE) | Studio / non-publié (LOCAL) |
|---|---|---|
| `Transport` | réserve + téléport cross-serveur | **téléport DANS le même serveur** (`PortalService`), pas de réservation |
| `Party` | carnet cross-serveur (MemoryStore) | carnet **en mémoire, un seul serveur** |
| Boot | branchement Hub/Match | **comportement brique 2 actuel** (tout dans un serveur, jouable) |

**Conséquences** : en Studio on teste **toute la boucle + toute la logique d'équipe/UI** (former une équipe,
rôles, popups §6, référent, quitter/rejoindre) — les N joueurs locaux partagent le serveur, comme aujourd'hui.
**Seule l'isolation réelle** (serveurs séparés) ne se teste qu'en publié. **Le chemin Studio reste identique
au comportement actuel** → construire la brique 3 **ne casse pas** le jeu jouable en local. Le mode LIVE vs
LOCAL est décidé **une fois** dans `Transport`/`Party` (⛔ zéro `IsStudio()` dispersé).

---

## 3. Découpage du code (zones pures testables vs live)

**Testable hors ligne (frktest sous Lune)** — la *décision* est pure, seul le *transport* est live :

- **`src/shared/Core/PartyRouteCore.luau`** (ZONE PURE) : à partir de l'état (suis-je en équipe ? état de la
  partie en cours de l'équipe : aucune / préparation / expédition ; map visée = même/autre), renvoie
  **l'ACTION** : `GO_SOLO | GO_REFERENT | JOIN_PREP | WAIT | POPUP_JOIN_OR_LEAVE | POPUP_LEAVE_OR_CANCEL`.
  C'est le **tableau §6** encodé en fonction pure → tests unitaires exhaustifs.
- **`src/shared/Core/PartyCore.luau`** (ZONE PURE) : règles de membership pures (ajout/retrait, cap 4,
  invariants « un membre = une seule équipe », « partie en cours = salle où est ≥1 membre »).

**Live (runtime Roblox, non testable en Studio)** :

- **`src/server/Transport.luau`** : SOURCE UNIQUE du transport (§5).
- **`src/server/Party.luau`** : le **carnet d'équipe** cross-serveur (§4), au-dessus de `PartyCore`.
- **`src/server/HubGateway.luau`** : logique du serveur HUB (portails, invitations, regroupement) au-dessus
  de `PartyRouteCore`.
- **`src/server/Main.server.luau`** : **branchement de boot** Hub vs Match.
- **`src/client/PartyHud.luau`** : UI d'équipe (roster, bouton Invite existant, **Quitter**, **Rejoindre mon
  équipe**, **popup** Rejoindre/Quitter).
- Remotes `Party*` ajoutés au registre `Net`.

---

## 4. Le carnet d'équipe (`Party`, cross-serveur)

Une équipe existe **au-delà d'un serveur** → son état vit dans un **store cross-serveur**
(`MemoryStoreService`, ephemeral, rapide ; TTL rafraîchi tant qu'un membre est en ligne).

**Enregistrement** (clé = `partyId`) :
```
{
  partyId: string,
  members: { userId },              -- max 4
  currentGame: nil | {              -- « la partie en cours » de l'équipe
    accessCode: string,             -- serveur MATCH réservé
    privateServerId: string,
    dest: string,                   -- map
    phase: "PREPARATION" | "EXPEDITION",
  },
  memberLoc: { [userId]: {kind: "HUB", jobId} | {kind: "MATCH"} },  -- où est chacun (regroupement)
}
-- Option (non requise) : chaque instance Hub inscrit {jobId, playerCount, maxPlayers} (heartbeat) pour
-- PRÉFÉRER une instance avec de la place au regroupement. La correction vient de `regroupToHub` (§5), pas
-- de ce compteur (toujours un peu périmé).
```

**Opérations** (serveur) : `create(owner)`, `invite/join(partyId, user)` (cap 4), `leave(user)` (dissout si
vide), `get(user)`, `setCurrentGame/clearCurrentGame`, `setPhase`, `updateMemberLoc`. La *logique* pure
(cap, invariants) est dans `PartyCore` ; `Party` n'ajoute que le store + le TTL + `MessagingService` pour
notifier les serveurs concernés (« l'équipe part sur X », « rejoins-moi »).

> **Pas de chef** : `owner` n'est qu'un identifiant de l'enregistrement, il ne **décide** rien. N'importe
> quel membre invite/part.

---

## 5. `Transport` — abstraction (zéro-dup, frontière brique 2→3)

Encapsule **tout** le Roblox-transport. `HubGateway`, `PrepFlow`, `MatchReturn` l'appellent ; ils ne
touchent **jamais** `TeleportService` directement (source unique) :

- `reserveMatch(dest) -> {accessCode, privateServerId}` (`ReserveServer`).
- `sendToMatch(players, accessCode, dataTable)` (`TeleportToPrivateServer` + TeleportData).
- `regroupToHub(players)` — **primitive capacity-safe** (`TeleportAsync` de GROUPE vers la place, **sans**
  cibler d'instance) : Roblox place tout le groupe **ensemble** dans un serveur **avec de la place** (neuf si
  besoin). Sert au **retour d'expédition** ET au **regroupement** (« Rejoindre mon équipe »).
- `tryJoinInstance(player, jobId)` — **best-effort** (`TeleportToPlaceInstance`, ex. invité vers TON Hub) ;
  sur échec/plein (`TeleportInitFailed`), **fallback** = `regroupToHub` de l'équipe.
- `readArrivalData(player) -> {partyId?, accessCode?, dest?, intent?}` (TeleportData + LaunchData d'invite).

> **Capacité (limite Roblox)** : il n'existe PAS d'API fiable pour lire les places libres d'une instance
> arbitraire avant téléport. On l'évite en ne **ciblant pas** d'instance pour regrouper : `regroupToHub`
> co-localise le groupe dans un serveur qui a de la place. Cibler une instance (`tryJoinInstance`) est un
> confort best-effort avec fallback. *(Option non requise : chaque Hub inscrit son `playerCount/maxPlayers`
> dans le carnet — §4 — pour préférer une instance avec place et éviter d'en créer une inutilement.)*

---

## 6. Flux « entrer dans un portail de monde » (cœur `PartyRouteCore`)

Décision **pure** selon l'état de la partie en cours de l'équipe (cf. §9 pour la liste complète) :

| État partie équipe | Map visée | ACTION |
|---|---|---|
| Pas d'équipe (solo) | une map | `GO_SOLO` → salle réservée solo |
| Aucune partie en cours | une map | `GO_REFERENT` → réserve + prépa (devient référent) |
| Équipe en **PRÉPARATION** | **même** | `JOIN_PREP` → rejoint leur salle réservée |
| Équipe en **PRÉPARATION** | **autre** | `POPUP_JOIN_OR_LEAVE` → **Rejoindre** (leur prépa) · **Quitter** (ta map, solo) |
| Équipe en **EXPÉDITION** | **même** | `WAIT` → « déjà lancée », reste au Hub (toujours en équipe) |
| Équipe en **EXPÉDITION** | **autre** | `POPUP_LEAVE_OR_CANCEL` → **Quitter et partir** · **Annuler** (attendre) |

Le serveur HUB exécute l'action : réserve+téléporte (`GO_*`), route vers la salle de l'équipe (`JOIN_PREP`),
affiche le popup (client) puis applique le choix, ou notifie « attends » (`WAIT`).

---

## 7. Invitation & regroupement (le filet anti-sharding)

- **Invite** (bouton existant, dispo Hub/prépa) → `SocialService:PromptGameInvite` + LaunchData `{partyId}`.
  L'ami accepte → arrive dans **un** serveur HUB → lit le LaunchData → est **ajouté au carnet** et
  **routé vers l'équipe** (= comme « Rejoindre mon équipe »). Résout S3 : il atterrit **avec** l'équipe.
- **Bouton « Rejoindre mon équipe »** (toujours dispo) : lit le carnet →
  - équipe en Hub → `tryJoinInstance(moi, jobId d'un membre)` ; si plein/échec → `regroupToHub(équipe)`
    (co-localisation dans un serveur avec place — **jamais bloqué par une instance pleine**) ;
  - équipe en **préparation** → `sendToMatch(moi, accessCode)` ;
  - équipe en **expédition** → refus doux « déjà lancée, attends » (`WAIT`).
  C'est le **filet universel** : peu importe le sharding **et la capacité**, on retrouve les siens.
- **Retour d'expédition** → `regroupToHub(participants)` (ensemble, capacity-safe). Un membre resté en
  arrière n'est **jamais éjecté** ; il presse « Rejoindre mon équipe » au besoin.

---

## 8. Isolation d'expédition, snapshot, retour

- Serveur MATCH = **une équipe/solo**. La boucle existante tourne dedans **inchangée** ; `ExpeditionStart`
  snapshoote les **participants présents au GO** (⊆ équipe : ceux qui ont suivi).
- **Membre resté au Hub** = dans l'équipe, **pas** participant de cette run ; il attend, non éjecté (§9-E4).
- **Fin (3 issues)** → Scoring → `MatchReturn` devient `Transport.regroupToHub(participants)` (capacity-safe).
- `Party.clearCurrentGame` quand plus aucun membre n'est dans la salle → la « partie en cours » se libère.
- **Spawn « sur la tête »** : disparaît (solo = seul ; équipe = `campSpawns` répartit déjà les spawns).

---

## 9. Liste exhaustive des cas (référence)

**Solo** : S1 portail→salle solo ; S2 invite→équipe ; S3 accepte invite→rejoint (routé, §7).
**Équipe** : T1 invite Hub ; T2 invite en prépa→arrive en prépa ; T3 invite en expédition→ajouté, **attend
au Hub** ; T4 équipe pleine (4)→refus ; T5 hors-ligne/non-ami→impossible ; T6 « Quitter » (Hub/prépa, pas en
expédition) ; T7 déconnexion→retiré.
**Portail** : P1–P6 = tableau §6.
**Préparation** : R1 rôles+prêts→GO+snapshot ; R2 timer→GO auto ; R3 coéquipier rejoint pendant prépa ; R4
tous quittent→salle meurt, partie libérée ; R5 solo lance.
**Expédition** : E1 3 issues→scoring→retour Hub ; E2 mort→respawn/spectateur ; E3 déco en expédition→sort,
retiré ; E4 membre resté au Hub→**attend, jamais éjecté**.
**Retour Hub** : H1 réunion (avec ceux restés) ; H2 partie en cours libérée ; H3 changer de map (=P2).
**Référent** : C1 1er parti définit la partie ; C2 « partie en cours » = salle où est ≥1 membre (pas une
personne) ; C3 plus aucun membre en partie→effacée.
**Échecs** : X1 ReserveServer échoue→Hub+avis ; X2 téléport échoue→Hub+avis ; X3 serveur plein→Hub+avis ;
X4 invité, équipe partie/dissoute→Hub+avis (ou route si rejoignable ; **défaut Hub**) ; X5 deux référents
simultanés→1er qui réserve gagne, l'autre reçoit le popup ; **X6 instance de Hub pleine au
regroupement**→`regroupToHub` co-localise l'équipe dans une instance **neuve** (jamais bloqué par une
instance pleine ; §5/§7).

---

## 10. UI client (`PartyHud`)

- **Roster** de l'équipe (jusqu'à 4) + états (en Hub / en prépa / en expédition).
- **Invite** (existant), **Quitter l'équipe**, **Rejoindre mon équipe**.
- **Popups** de portail (`POPUP_JOIN_OR_LEAVE`, `POPUP_LEAVE_OR_CANCEL`) — libellés exacts §6.
- Cross-platform (Scale, manette/TV), cohérent avec `PrepHud`/`Theme`.

---

## 11. Découpage de BUILD (même si spec unique)

On **spécifie tout** ici, mais on **construit et publie par phases** (chaque phase = valeur livrée + test en
jeu publié) :

- **Phase A — Isolation + solo** : `Transport` + boot Hub/Match + portail→salle réservée (solo) + retour Hub.
  Livre l'isolation « uninvited = ton serveur » et le fix « spawn sur la tête ». (`PartyRouteCore` réduit à
  `GO_SOLO`/`GO_REFERENT`.)
- **Phase B — Équipe + invitation + regroupement** : `Party`/`PartyCore` (carnet) + invite→rejoint +
  « Rejoindre mon équipe » + Quitter + roster.
- **Phase C — Référent + règles de portail** : `PartyRouteCore` complet + popups + WAIT + snapshot partiel.
- *(Phase D ultérieure, hors cette spec : persistance score/XP en DataStore.)*

---

## 12. Contraintes de test

- **`ReserveServer` / `TeleportService` / `MemoryStoreService` / `MessagingService` ne fonctionnent pas en
  Studio local** (« Play with N players » = un seul serveur local). L'**isolation réelle** (serveurs séparés)
  se valide donc **en jeu publié** (API access activé, téléports autorisés).
- **Le dev local reste jouable** grâce au **mode LOCAL (§2bis)** : en Studio, `Transport`/`Party`/boot
  dégradent vers le comportement brique 2 (un serveur) → toute la boucle + la logique d'équipe/UI (rôles,
  popups §6, référent, quitter/rejoindre) sont testables avec les joueurs locaux ; seule l'isolation
  cross-serveur ne l'est pas.
- **Testable hors ligne (CI)** : `PartyRouteCore` (toutes les décisions §6/§9) et `PartyCore` (membership,
  cap, invariants) sont **purs** → specs frktest exhaustives. Le *transport* et le *carnet réel* se valident
  en live ; la *logique* reste prouvée.

---

## 13. Réutilisation & garde-fous

- **Zéro-dup** : le transport a une seule source (`Transport`), la décision une seule (`PartyRouteCore`), le
  membership une seule (`PartyCore`/`Party`). La boucle de match **n'est pas réécrite** (transport-indépendante).
- **`R-GD-19`** autorité serveur : le carnet d'équipe et les téléports sont **serveur** ; le client ne fait
  qu'émettre des requêtes (invite/quitter/rejoindre/choix de popup).
- **Frontière transport** : `PrepFlow`/`MatchReturn` passent par `Transport` (jamais `TeleportService` en
  direct) — la logique de match reste identique en brique 2 (mono-serveur) et 3.

---

## 14. Hors-scope (explicite)

- Persistance score/XP/classements (DataStore) = **phase D**, spec séparée.
- Système d'amis/social au-delà de l'invite native Roblox.
- Anti-triche réseau avancé, région/latence du matchmaking, capacité dynamique des serveurs.
- Rejoindre une **expédition** en cours (par choix : on ne rejoint que la **préparation**).
