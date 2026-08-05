# Reprise — Brique 3 : corrections UI (utiliser LE KIT ACHETÉ)

> **Handoff pour nouvelle session.** La brique 3 (équipes + isolation) est **construite et CI verte**, mais
> l'UI a des défauts. Cette session-ci = **corriger l'UI en utilisant EXCLUSIVEMENT le kit acheté**.

## ⛔ RÈGLE ABSOLUE (le propriétaire y tient, cf. `CLAUDE.md` § garde-fous)
**INTERDICTION de GUI custom.** Toute UI (popups, panneaux, boutons, dialogues, roster…) DOIT venir du
**kit acheté** `ReplicatedStorage.Assets.UI.ItemShopUI` via `Theme` (`Theme.button`, `Theme.dialog`) et
`UiTemplate`. **Respecter le DESIGN du kit** (couleurs, stud texture, strokes, coins). Repli code-only
autorisé UNIQUEMENT dans `Theme`/`UiTemplate`. Manette : **Triangle = valider (`Keys.INTERACT`)**, **Rond =
sortir (`Keys.BACK`)** — via `Keys` (⛔ zéro `KeyCode` en dur).

## Workflow (inchangé)
`./tools/dev` (watch + rojo serve) → Studio plugin Rojo **Connect** → Play. Après AJOUT de fichier :
**Disconnect/Connect**. Porte de qualité : `lune run tools/ci` (arrêter `./tools/dev` avant — `tools/build`
efface `.build/processed`). `stylua src/ tests/ tools/` avant. Un commit par correction.

## État (fait, brique 3)
- Cœurs purs testés : `PartyRouteCore`, `PartyCore` (62 tests verts). Serveur : `Env` (switch LIVE/LOCAL via
  `Config.Party.liveIsolation`, **OFF par défaut**), `Transport` (téléports), `Party` (carnet LOCAL mémoire /
  LIVE MemoryStore), `HubGateway` (décision portail + invite/rejoindre/quitter/popups + patch invite-prépa).
  Client : `PartyClient` (logique invite UNIQUE), `PartyHud` (roster + modales), `Keys` (touches).
- **Marche en LOCAL** : invitation « en serveur » (l'invite propose l'équipe aux autres joueurs du serveur,
  pastille/dialogue « X t'invite → Rejoindre/Ignorer »), popups de portail, référent.
- **Non testable en Studio** : isolation réelle (serveurs réservés) → jeu publié seulement.
- Kit `ItemShopUI` converti en `.rbxmx` (lisible). `Theme.dialog` + `Theme.button` existent.

## ⛔ CORRECTIONS À FAIRE (ordonnées)

**1. La popup n'utilise PAS le kit (panneau noir) — BUG `Theme.dialog`.**
Cause : `Theme.shop()` (= `Assets.UI.ItemShopUI`) **EST déjà** le cadre `ItemShop` (Rojo nomme l'instance
d'après le fichier). Donc `panelTemplate()` qui fait `shop():FindFirstChild("ItemShop")` renvoie `nil` →
repli code-only noir. **Fix** : `panelTemplate()` doit renvoyer **`shop()` lui-même** (s'il est un `Frame`),
pas un enfant. Après ça, le dialogue clone le vrai panneau du kit. (`src/client/Theme.luau`.)

**2. DEUX boutons « + Invite ».** En prépa on voit l'invite en bas-centre (`PrepHud`) ET en haut-droite
(`PartyHud`). **Fix** : **supprimer la ligne du bas de `PrepHud`** (Invite + Change role) et **tout
consolider en haut-droite** dans `PartyHud`, empilé : **+ Invite** puis **↻ Change role** (déplacé ici),
puis roster, Quitter, Rejoindre. « Change role » doit donc être piloté depuis `PartyHud` (ou un module
partagé) — le choix de rôle reste géré par `PrepHud`/serveur, seul le BOUTON déménage. Tout au kit.

**3. « Équipe : 1/4 » alors qu'on est SEUL.** Une party de 1 (créée juste pour inviter) s'affiche comme une
équipe. **Fix** : considérer qu'on est « en équipe » **seulement à partir de 2 membres**. Gate le roster +
Quitter + Rejoindre sur `memberCount >= 2` (pas `>= 1`). Une party de 1 = **solo** visuellement.

**4. L'invité accepte PENDANT l'expédition de l'inviteur.** Cas : j'invite, l'autre est AFK, le chrono finit,
j'entre en expédition ; l'autre accepte après. **Fix** : `ReqAcceptInvite` → `Party.join` l'ajoute à
l'équipe, MAIS si la partie en cours de l'équipe est en **EXPEDITION**, ne PAS l'envoyer dans le match en
cours : il **attend au Hub**, dans l'équipe, et rejoint via « Rejoindre mon équipe » quand l'équipe revient
(la règle « on ne rejoint que pendant la préparation » existe déjà côté `onRejoin`/`PartyRouteCore`). Vérifier
aussi le cas LIVE (arrivée par LaunchData pendant que l'équipe est en match).

**5. Tout le team-UI au design du kit.** Roster, boutons, dialogues : cohérents avec `ItemShopUI` (via
`Theme`). Aucun Frame noir bricolé.

## Aussi en attente (hors UI)
- **Boussole — camp manquant** : traces temporaires `[Camp]` en place (serveur `MatchSession.arm`, client
  `Compass`). Le proprio doit lancer une expédition solo et coller les lignes `[Camp]` de l'Output pour
  localiser (campCFrame nil ? remote non reçu ? rendu ?). Puis retirer les traces.
- **Gate participation** : boussole + HUD gatés sur l'attribut serveur `InExpedition` (fait) — à revalider.

## Fichiers clés
- Client UI : `src/client/{PartyHud,PrepHud,PartyClient,Theme,Keys,UiTemplate}.luau`, `Gameplay.client.luau`.
- Serveur : `src/server/{HubGateway,Party,Transport,Env}.luau`, `Main.server.luau`.
- Design brique 3 : `docs/specs/2026-08-05-brique3-equipes-isolation-design.md` (+ `-plan.md`).
- Kit : `assets/ui/ItemShopUI.rbxmx` (panneau `ItemShop` : Header[ShopLabel, Close], TabButtons, Items).
