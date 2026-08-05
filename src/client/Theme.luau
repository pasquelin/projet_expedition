--!strict
-- PROJET EXPEDITION — Theme : fabrique de BOUTONS/CADRES à partir du kit UI thématisé
-- ReplicatedStorage.Assets.UI.ItemShopUI (R-RBX-15). On CLONE les composants stylés (bouton d'onglet =
-- UICorner + strokes + texture clous + brillance + SelectedStroke) et on n'adapte que texte/couleur/taille.
-- SOURCE UNIQUE du style des boutons de jeu (⛔ zéro re-style dispersé). Repli code-only si l'asset manque.
-- Require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Declarations.Config)
local UiTemplate = require(script.Parent.UiTemplate)

local UI = Config.Ui
local c3 = UiTemplate.color3

local Theme = {}

-- Hauteur STANDARD d'un bouton (composant : même taille partout). Les appelants font
-- `UDim2.new(largeur, 0, 0, Theme.BUTTON_HEIGHT)` -> tous les boutons ont la même hauteur.
Theme.BUTTON_HEIGHT = 48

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
	b.Font = Enum.Font.GothamBold
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = c3(UI.BAR_BG)
	stroke.Thickness = 2
	stroke.Parent = b
	return b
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
	btn.BackgroundColor3 = accent
	-- ⛔ FIN DES BOUTONS « 2 TONS » : le template porte un UIGradient COLORÉ (racine) et une StudTexture
	-- teintée qui laissaient transparaître la couleur d'origine (orange) sous notre accent. On neutralise le
	-- dégradé racine (valeur seule, garde un léger relief) et on recolore les studs à l'accent -> MONOCHROME.
	for _, child in btn:GetChildren() do
		if child:IsA("UIGradient") then
			child.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(224, 224, 224))
		end
	end
	local stud = btn:FindFirstChild("StudTexture")
	if stud and stud:IsA("ImageLabel") then
		stud.ImageColor3 = accent -- la texture de studs prend la MÊME teinte que le fond
	end
	local label = btn:FindFirstChild("TextLabel")
	if label and label:IsA("TextLabel") then
		label.Text = text
		label.TextScaled = true
	end
	Theme.setSelected(btn, false)
	return btn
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
			title.Position = UDim2.fromScale(0.17, 0.5) -- après la pastille d'icône
			title.Size = UDim2.fromScale(0.66, 0.92) -- remplit la hauteur du header -> gros titre
			title.BackgroundTransparency = 1
			title.Text = titleText
			title.TextColor3 = Color3.new(1, 1, 1)
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.TextYAlignment = Enum.TextYAlignment.Center
			title.TextScaled = true
			title.Font = Enum.Font.FredokaOne
			title.ZIndex = 10
			local titleMax = Instance.new("UITextSizeConstraint")
			titleMax.MaxTextSize = 60
			titleMax.Parent = title
			local st = Instance.new("UIStroke")
			st.Color = Color3.new(0, 0, 0)
			st.Thickness = 3
			st.Parent = title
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
	title.Font = Enum.Font.GothamBold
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
