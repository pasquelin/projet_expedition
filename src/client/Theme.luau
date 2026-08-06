--!strict
-- PROJET EXPEDITION — Theme : fabrique de BOUTONS/CADRES à partir du kit UI thématisé
-- ReplicatedStorage.Assets.UI.ItemShopUI (R-RBX-15). On CLONE les composants stylés (bouton d'onglet =
-- UICorner + strokes + texture clous + brillance + SelectedStroke) et on n'adapte que texte/couleur/taille.
-- SOURCE UNIQUE du style des boutons de jeu (⛔ zéro re-style dispersé). Repli code-only si l'asset manque.
-- Require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)
local Loc = require(script.Parent.Loc)

local UI = Config.Ui
local c3 = UiTemplate.color3

local Theme = {}

-- Hauteur STANDARD d'un bouton (composant : même taille partout). Les appelants font
-- `UDim2.new(largeur, 0, 0, Theme.BUTTON_HEIGHT)` -> tous les boutons ont la même hauteur.
Theme.BUTTON_HEIGHT = 48

-- ⛔ SOURCE UNIQUE des POLICES du jeu (zéro police dispersée sur les textes affichés). Deux niveaux seulement :
--   • FONT_TITLE (FredokaOne) = police de MARQUE : titres, accroches, gros chiffres (décompte, score, chrono).
--   • FONT_BODY  (GothamBold) = secondaire : libellés, descriptions, lignes de roster.
-- Tout TextLabel/TextButton affiché DOIT utiliser l'une des deux (bannir GothamBlack/GothamMedium/Gotham).
Theme.FONT_TITLE = Enum.Font.FredokaOne
Theme.FONT_BODY = Enum.Font.GothamBold

-- Voile plein écran (fond noir semi-transparent) posé SOUS un dialogue modal. ⛔ SOURCE UNIQUE (zéro dup) :
-- même assombrissement pour toutes les modales (Popup, panneau d'équipe, écran de fin). `Active` absorbe les
-- clics destinés à l'arrière-plan. Retourne le Frame (l'appelant peut le renommer / y parenter le panneau).
function Theme.dimOverlay(parent: Instance): Frame
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.BorderSizePixel = 0
	dim.Active = true
	dim.Parent = parent
	return dim
end

-- Contour noir de lisibilité (esprit du kit) sur un TextLabel/GuiObject. ⛔ SOURCE UNIQUE (zéro dup).
function Theme.outline(node: GuiObject, thickness: number?): UIStroke
	local st = Instance.new("UIStroke")
	st.Color = Color3.new(0, 0, 0)
	st.Thickness = thickness or 2
	st.Parent = node
	return st
end

-- Labels adossés à une CLÉ Loc : re-textés À CHAUD au changement de langue (⛔ fin du re-apply ad hoc par
-- écran). UNE seule connexion Loc.changed pour tout le jeu ; chaque label s'auto-désenregistre à sa destruction.
local localizedLabels: { [TextLabel]: { key: string, args: { [string]: any }? } } = {}
Loc.changed:Connect(function()
	for lbl, spec in localizedLabels do
		lbl.Text = Loc.get(spec.key, spec.args)
	end
end)

-- (Ré)associe un TextLabel à une CLÉ Loc : pose le texte localisé et le maintient à jour. Rappeler avec une
-- AUTRE clé quand le contenu change (ex. rôle d'un joueur). Auto-désenregistrement à la destruction du label.
function Theme.setLabelKey(lbl: TextLabel, key: string, args: { [string]: any }?)
	if localizedLabels[lbl] == nil then
		lbl.Destroying:Connect(function()
			localizedLabels[lbl] = nil
		end)
	end
	localizedLabels[lbl] = { key = key, args = args }
	lbl.Text = Loc.get(key, args)
end

-- CHRONO du jeu : GROS texte, police de marque (FredokaOne) + contour noir, couleur HIGHLIGHT. ⛔ SOURCE UNIQUE
-- (la PRÉPARATION et le HUD in-game utilisent le MÊME composant -> chrono identique PARTOUT). L'appelant ne fait
-- que le placer/dimensionner (Anchor/Position/Size) et poser le texte via `mmss`.
function Theme.chrono(): TextLabel
	local lbl = Theme.label({ font = Theme.FONT_TITLE, color = c3(UI.HIGHLIGHT), maxSize = 120 })
	lbl.Name = "Chrono"
	Theme.outline(lbl, 3)
	return lbl
end

export type LabelOpts = {
	key: string?, -- clé Loc (texte localisé + SUIVI à chaud) ; prioritaire sur `text`
	args: { [string]: any }?, -- valeurs des {param} de la clé
	text: string?, -- texte littéral si pas de clé (les labels dynamiques posent leur texte plus tard)
	font: Enum.Font?, -- défaut FONT_BODY
	color: Color3?, -- défaut la couleur de texte du thème
	scaled: boolean?, -- TextScaled, défaut true
	maxSize: number?, -- ajoute une UITextSizeConstraint si fourni
	wrapped: boolean?, -- TextWrapped
	align: Enum.TextXAlignment?, -- alignement horizontal
}

-- Fabrique un TextLabel avec le BOILERPLATE commun (fond transparent, police de marque, TextScaled, couleur,
-- contrainte de taille) — ⛔ SOURCE UNIQUE du bloc répété dans ~8 écrans. Si `key`, le texte est localisé et
-- re-localisé à chaud. L'appelant ne pose QUE la géométrie (Anchor/Position/Size/Parent) et le décor éventuel.
function Theme.label(opts: LabelOpts): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Font = opts.font or Theme.FONT_BODY
	lbl.TextScaled = opts.scaled ~= false
	lbl.TextColor3 = opts.color or c3(UI.TEXT)
	if opts.wrapped then
		lbl.TextWrapped = true
	end
	if opts.align then
		lbl.TextXAlignment = opts.align
	end
	if opts.maxSize then
		local m = Instance.new("UITextSizeConstraint")
		m.MaxTextSize = opts.maxSize
		m.Parent = lbl
	end
	if opts.key then
		Theme.setLabelKey(lbl, opts.key, opts.args)
	else
		lbl.Text = opts.text or "" -- défaut vide (les labels dynamiques posent leur texte plus tard)
	end
	return lbl
end

local shopRef: Instance? = nil
local function shop(): Instance?
	if shopRef then
		return shopRef
	end
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local ui = assets and assets:FindFirstChild("UI")
	shopRef = ui and ui:FindFirstChild("ItemShopUI")
	return shopRef
end

-- Bouton stylé de base à cloner (l'onglet « Cores » du kit). nil si l'asset n'est pas monté.
local function buttonTemplate(): TextButton?
	local s = shop()
	local tabs = s and s:FindFirstChild("TabButtons")
	local btn = tabs and tabs:FindFirstChild("Cores")
	return if btn and btn:IsA("TextButton") then btn else nil
end

-- Repli : bouton code-only propre si le kit n'est pas là (le jeu reste jouable).
local function fallbackButton(text: string, accent: Color3): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = accent
	b.Text = text
	b.TextColor3 = c3(UI.TEXT)
	b.TextScaled = true
	b.Font = Theme.FONT_BODY
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = c3(UI.BAR_BG)
	stroke.Thickness = 2
	stroke.Parent = b
	return b
end

-- Recolore un clone du template en « brique MONOCHROME » à l'accent : le template porte un UIGradient COLORÉ
-- (racine) + une StudTexture teintée qui laissaient transparaître l'orange d'origine sous notre accent. On
-- neutralise le dégradé (valeur seule -> léger relief) et on teinte les studs. ⛔ SOURCE UNIQUE (button + card).
local function styleBrick(node: GuiObject, accent: Color3)
	node.BackgroundColor3 = accent
	for _, child in node:GetChildren() do
		if child:IsA("UIGradient") then
			child.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(224, 224, 224))
		end
	end
	local stud = node:FindFirstChild("StudTexture")
	if stud and stud:IsA("ImageLabel") then
		stud.ImageColor3 = accent -- la texture de studs prend la MÊME teinte que le fond
	end
end

-- Crée un BOUTON thématisé (cloné du kit) : texte + couleur d'accent. `label` interne réutilisé pour le texte.
function Theme.button(text: string, accent: Color3): TextButton
	local template = buttonTemplate()
	if not template then
		return fallbackButton(text, accent)
	end
	local btn = template:Clone() :: TextButton
	btn.Name = "ThemedButton"
	btn.LayoutOrder = 0
	btn.AnchorPoint = Vector2.new(0.5, 0.5)
	styleBrick(btn, accent)
	local label = btn:FindFirstChild("TextLabel")
	if label and label:IsA("TextLabel") then
		label.Text = text
		label.TextScaled = true
	end
	Theme.setSelected(btn, false)
	return btn
end

-- Crée une CARTE thématisée : MÊME brique du kit que les boutons (fond accent, studs, strokes) mais PASSIVE
-- (non cliquable). ⛔ Remplace les Frame noirs bricolés (lignes de roster…). Le TextLabel interne est masqué :
-- l'appelant y ajoute son contenu (nom, lieu, bouton). Repli code-only propre si le kit manque.
function Theme.card(accent: Color3): GuiObject
	local template = buttonTemplate()
	if not template then
		local f = Instance.new("Frame")
		f.BackgroundColor3 = accent
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = f
		return f
	end
	local card = template:Clone() :: TextButton
	card.Name = "ThemedCard"
	card.LayoutOrder = 0
	card.AutoButtonColor = false
	card.Active = false -- passive : n'absorbe pas les clics destinés aux boutons enfants (Exclure…)
	card.Selectable = false
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	styleBrick(card, accent)
	Theme.setSelected(card, false)
	local label = card:FindFirstChild("TextLabel")
	if label and label:IsA("TextLabel") then
		label.Visible = false -- le contenu est posé par l'appelant
	end
	return card
end

-- Panneau à cloner (le cadre `ItemShop` du kit : coins, strokes, stud texture, Header titre + Close).
-- ⚠️ Rojo nomme l'instance montée d'après le FICHIER (`ItemShopUI`), donc `shop()` EST DÉJÀ le cadre
-- `ItemShop` — il n'a pas d'enfant `ItemShop`. On le renvoie donc tel quel (sinon `nil` -> repli noir).
-- Repli défensif : un éventuel enfant `ItemShop` (montage différent), au cas où.
local function panelTemplate(): Frame?
	local s = shop()
	if s and s:IsA("Frame") then
		return s
	end
	local f = s and s:FindFirstChild("ItemShop")
	return if f and f:IsA("Frame") then f else nil
end

-- Crée un DIALOGUE modal thématisé (cloné du kit) : titre dans le Header + bouton Close (X) câblable ; le
-- contenu boutique (TabButtons + items) est retiré et on renvoie une ZONE `body` (le CanvasGroup `Items`
-- vidé) où poser message + boutons (Theme.button). SOURCE UNIQUE du style des popups. Repli code-only si le
-- kit manque. Renvoie { panel, body, close } (close = nil en repli).
function Theme.dialog(titleText: string): { panel: GuiObject, body: GuiObject, close: TextButton? }
	local template = panelTemplate()
	if template then
		local panel = template:Clone() :: Frame
		panel.Name = "Dialog"
		-- ⛔ Le cadre du kit porte une UIAspectRatioConstraint (~1:1) qui le force CARRÉ -> panneaux vides et
		-- responsive affreux. On la SUPPRIME (⚠️ une UIAspectRatioConstraint n'a PAS de propriété `Enabled` —
		-- on la détruit sur le clone) : la taille est alors pilotée par l'appelant (contenu, pas carré).
		local ratio = panel:FindFirstChildOfClass("UIAspectRatioConstraint")
		if ratio then
			ratio:Destroy()
		end
		-- TITRE (cf. header du pack : GROS, gras rond, contour noir, aligné à GAUCHE). Le libellé du kit rend
		-- trop petit (cadre étroit) et sur une pastille sombre -> on le MASQUE et on pose NOTRE titre sur le
		-- Header (FredokaOne, contour noir épais, fond transparent). Nommé « ShopLabel » -> les appelants le
		-- retrouvent tel quel pour changer le texte.
		local kitLabel = panel:FindFirstChild("ShopLabel", true)
		local header = if kitLabel then kitLabel.Parent else nil
		if kitLabel and header then
			kitLabel.Name = "ShopLabelKit"
			(kitLabel :: TextLabel).Visible = false
			local title = Instance.new("TextLabel")
			title.Name = "ShopLabel"
			title.AnchorPoint = Vector2.new(0, 0.5)
			title.Position = UDim2.fromScale(0.17, 0.5) -- après la pastille d'icône, centré vertical
			-- ⛔ HAUTEUR FIXE en pixels (pas en % du panneau) : sinon un panneau haut (roster) donne un GROS
			-- titre et un panneau bas (invite) un PETIT. En offset fixe -> MÊME taille de titre dans TOUS les
			-- dialogues. Largeur bornée (0.58) pour laisser de l'air avant le X.
			title.Size = UDim2.new(0.58, 0, 0, 36)
			title.BackgroundTransparency = 1
			title.Text = titleText
			title.TextColor3 = Color3.new(1, 1, 1)
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextYAlignment = Enum.TextYAlignment.Center
			title.TextScaled = true
			title.Font = Theme.FONT_TITLE
			title.ZIndex = 10
			local titleMax = Instance.new("UITextSizeConstraint")
			titleMax.MaxTextSize = 60
			titleMax.Parent = title
			Theme.outline(title, 3)
			title.Parent = header
		end
		-- Masque le contenu boutique (TabButtons + items) ; on garde le Header (titre + Close).
		for _, name in { "TabButtons", "Items" } do
			local c = panel:FindFirstChild(name)
			if c and c:IsA("GuiObject") then
				c.Visible = false
			end
		end
		-- Zone de contenu fraîche, sous le Header (le Header occupe ~13 % du haut).
		local body = Instance.new("Frame")
		body.Name = "DialogBody"
		body.BackgroundTransparency = 1
		body.AnchorPoint = Vector2.new(0.5, 1)
		body.Position = UDim2.fromScale(0.5, 0.95)
		body.Size = UDim2.fromScale(0.88, 0.74)
		body.ZIndex = 5
		body.Parent = panel
		local close = panel:FindFirstChild("Close", true)
		if close and close:IsA("TextButton") then
			-- Responsive : le X du kit est à X=0.93 (ancre centre) ; sans le ratio carré du panneau il frôle /
			-- déborde le bord droit. On le rentre un peu (source unique -> tous les dialogues corrigés).
			close.Position = UDim2.fromScale(0.9, 0.5)
		end
		return {
			panel = panel,
			body = body,
			close = if close and close:IsA("TextButton") then close else nil,
		}
	end
	-- Repli code-only (kit absent) : panneau sombre + titre.
	local panel = Instance.new("Frame")
	panel.Name = "Dialog"
	panel.BackgroundColor3 = c3(UI.PANEL_BG)
	panel.Size = UDim2.fromScale(0.4, 0.28)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	local title = Instance.new("TextLabel")
	title.Name = "ShopLabel"
	title.AnchorPoint = Vector2.new(0.5, 0)
	title.Position = UDim2.fromScale(0.5, 0.04)
	title.Size = UDim2.fromScale(0.9, 0.2)
	title.BackgroundTransparency = 1
	title.TextColor3 = c3(UI.TEXT)
	title.TextScaled = true
	title.Font = Theme.FONT_TITLE
	title.Text = titleText
	title.Parent = panel
	local body = Instance.new("Frame")
	body.Name = "Items"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 0.97)
	body.Size = UDim2.fromScale(0.92, 0.68)
	body.BackgroundTransparency = 1
	body.Parent = panel
	return { panel = panel, body = body, close = nil }
end

-- Affiche/masque le liseré de sélection (SelectedStroke vert du kit) sur un bouton thématisé.
function Theme.setSelected(btn: Instance, selected: boolean)
	local sel = btn:FindFirstChild("SelectedStroke")
	if sel and sel:IsA("UIStroke") then
		sel.Enabled = selected
	end
end

-- Texte affiché d'un bouton thématisé (le TextLabel interne, sinon le bouton lui-même).
function Theme.setText(btn: Instance, text: string)
	local label = btn:FindFirstChild("TextLabel")
	if label and label:IsA("TextLabel") then
		label.Text = text
	elseif btn:IsA("TextButton") then
		btn.Text = text
	end
end

return Theme
