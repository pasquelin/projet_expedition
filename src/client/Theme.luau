--!strict
-- PROJET EXPEDITION — Theme : fabrique de BOUTONS/CADRES à partir du kit UI thématisé
-- ReplicatedStorage.Assets.UI.ItemShopUI (R-RBX-15). On CLONE les composants stylés (bouton d'onglet =
-- UICorner + strokes + texture clous + brillance + SelectedStroke) et on n'adapte que texte/couleur/taille.
-- SOURCE UNIQUE du style des boutons de jeu (⛔ zéro re-style dispersé). Repli code-only si l'asset manque.
-- Require instance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = {}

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
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.TextScaled = true
	b.Font = Enum.Font.GothamBold
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = b
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(20, 20, 26)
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
	local label = btn:FindFirstChild("TextLabel")
	if label and label:IsA("TextLabel") then
		label.Text = text
		label.TextScaled = true
	end
	Theme.setSelected(btn, false)
	return btn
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
