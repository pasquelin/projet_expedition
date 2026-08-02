--!strict
-- PROJET EXPEDITION — CarryService : la MÉCANIQUE SIGNATURE (T-10, R-GD-73, §57). Autorité serveur.
-- Statue HEAVY : n'entre JAMAIS dans le sac (R-GD-14), occupe les DEUX MAINS, weld sur le porteur,
-- LÂCHABLE à tout moment (R-GD-14), escalade/saut interdits en portage (R-GD-13, via MovementAuthority).
-- Un seul porteur = lent, jamais un verrou (R-GD-15 ; le duo lèvera le malus — refinement à venir).
-- Aucun contenu inaccessible en solo. Réutilisé pour le portage d'un allié DOWNED (§4.3, S2-04) une
-- fois PlayerStateService en place. Runtime : require par instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MovementAuthority = require(script.Parent.MovementAuthority)
local CarryConfigP0 = require(ReplicatedStorage.Shared.Declarations.CarryConfigP0)

local CarryService = {}

type Carry = { part: BasePart, weld: WeldConstraint }

-- Un joueur ne porte qu'UNE chose (deux mains) ; une part n'est portée que par un joueur.
local carriesByPlayer: { [Player]: Carry } = {}
local carrierByPart: { [BasePart]: Player } = {}

-- Offset de prise : HEAVY tenu selon la config (devant/haut) ; objet léger tenu devant, calé sur sa taille.
local function gripCFrame(part: BasePart, heavy: boolean): CFrame
	if heavy then
		local o = CarryConfigP0.gripOffset
		return CFrame.new(o.x, o.y, o.z)
	end
	return CFrame.new(0, 0.2, -(part.Size.Z / 2 + 1.5))
end

-- Pendant le portage, on MASQUE le prompt collé à la statue (illisible en main) ; le lâcher se fait au
-- clavier/manette (G / bouton), affiché dans le CarryHud. Rétabli le prompt au lâcher.
local function setCarryPromptEnabled(part: BasePart, promptEnabled: boolean)
	local prompt = part:FindFirstChild("CarryPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = promptEnabled
	end
end

-- Lâcher : détruit le weld, repose la statue ancrée là où elle est (R-RBX-09), rend les mains.
function CarryService.drop(player: Player)
	local carry = carriesByPlayer[player]
	if not carry then
		return
	end
	carriesByPlayer[player] = nil
	carrierByPart[carry.part] = nil

	if carry.weld.Parent then
		carry.weld:Destroy()
	end
	local part = carry.part
	if part.Parent then
		part.Massless = false
		part.CanCollide = true
		part.Anchored = true
		setCarryPromptEnabled(part, true) -- le prompt « Porter » réapparaît
	end

	local char = player.Character
	if char then
		char:SetAttribute("CarryKind", nil)
		char:SetAttribute("CarryAssisted", nil)
		char:SetAttribute("CarryWeight", 0)
		MovementAuthority.apply(char)
	end
	Net.event("Carry"):FireClient(player, { carrying = false, kind = nil, twoHanded = false })
end

-- Hook : appelé quand un joueur prend un objet de classe RELIC (DangerDirector arme l'impulsion, R-GD-22).
local relicListeners: { (player: Player) -> () } = {}
function CarryService.onRelicGrabbed(fn: (player: Player) -> ())
	table.insert(relicListeners, fn)
end

-- Prise UNIVERSELLE (R-GD-82) : tout objet se porte en main (un à la fois). HEAVY = 2 mains + malus ;
-- léger = 1 main. Interdit si épuisé (Endurance 0, attribut CanCarry posé par StatsService).
local function grab(player: Player, part: BasePart)
	if carriesByPlayer[player] or carrierByPart[part] then
		return -- mains déjà prises, ou objet déjà porté
	end
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not hrp then
		return
	end
	if char:GetAttribute("CanCarry") == false then
		Net.event("Notice"):FireClient(player, { text = "Trop épuisé pour porter." })
		return
	end

	local class = part:GetAttribute("LootClass") :: string?
	local heavy = class == "HEAVY"

	part.Anchored = false
	part.CanCollide = false
	part.Massless = true -- ne perturbe pas la physique du porteur
	part.CFrame = hrp.CFrame * gripCFrame(part, heavy)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hrp
	weld.Part1 = part
	weld.Parent = part

	carriesByPlayer[player] = { part = part, weld = weld }
	carrierByPart[part] = player
	char:SetAttribute("CarryKind", if heavy then "HEAVY" else "LIGHT")
	char:SetAttribute("CarryWeight", (part:GetAttribute("LootWeight") :: number?) or 0)
	MovementAuthority.apply(char)
	setCarryPromptEnabled(part, false) -- prompt masqué en portage ; lâcher au clavier (G / manette)
	Net.event("Carry"):FireClient(
		player,
		{ carrying = true, kind = char:GetAttribute("CarryKind"), twoHanded = heavy }
	)

	if class == "RELIC" then
		for _, fn in ipairs(relicListeners) do
			fn(player)
		end
	end
end

-- L'objet HEAVY courant porté par ce joueur (pour DepositService/ExtractionService/puits). nil sinon.
function CarryService.getCarriedPart(player: Player): BasePart?
	local carry = carriesByPlayer[player]
	return if carry then carry.part else nil
end

-- Consomme le portage (dépôt/versement) : fin de portage SANS réancrer, rend la part au caller (qui la
-- sécurise/détruit). Rend les mains. Retourne nil si le joueur ne porte rien.
function CarryService.consume(player: Player): BasePart?
	local carry = carriesByPlayer[player]
	if not carry then
		return nil
	end
	carriesByPlayer[player] = nil
	carrierByPart[carry.part] = nil
	if carry.weld.Parent then
		carry.weld:Destroy()
	end
	setCarryPromptEnabled(carry.part, true)
	local char = player.Character
	if char then
		char:SetAttribute("CarryKind", nil)
		char:SetAttribute("CarryAssisted", nil)
		char:SetAttribute("CarryWeight", 0)
		MovementAuthority.apply(char)
	end
	Net.event("Carry"):FireClient(player, { carrying = false, kind = nil, twoHanded = false })
	return carry.part
end

function CarryService.isCarrying(player: Player): boolean
	return carriesByPlayer[player] ~= nil
end

function CarryService.start()
	-- Prise via le prompt (le prompt est masqué pendant le portage : donc ici, uniquement des prises).
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
		if prompt.Name ~= "CarryPrompt" then
			return
		end
		local part = prompt.Parent
		if not part or not part:IsA("BasePart") then
			return
		end
		if carrierByPart[part] == nil then
			grab(player, part)
		end
		-- (porté par un autre : le duo d'assistance viendra ; jamais un verrou, R-GD-15)
	end)

	-- Lâcher au clavier/manette (client -> ReqCarryDrop). Lisible et fonctionnel (fini le prompt en main).
	Net.event("ReqCarryDrop").OnServerEvent:Connect(function(player: Player)
		CarryService.drop(player)
	end)

	-- Sécurités : mort / départ / respawn -> la statue tombe (ne disparaît jamais avec le joueur).
	local function bindCharacter(player: Player, char: Model)
		local humanoid = char:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			CarryService.drop(player)
		end)
	end
	local function bindPlayer(player: Player)
		if player.Character then
			bindCharacter(player, player.Character)
		end
		player.CharacterAdded:Connect(function(char)
			CarryService.drop(player) -- respawn : lâche l'ancien portage
			bindCharacter(player, char)
		end)
	end
	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(CarryService.drop)
end

return CarryService
