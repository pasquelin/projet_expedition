--!strict
-- PROJET EXPEDITION — CarryService : la MÉCANIQUE SIGNATURE (T-10, R-GD-73, §57). Autorité serveur.
-- Statue HEAVY : n'entre JAMAIS dans le sac (R-GD-14), occupe les DEUX MAINS, weld sur le porteur,
-- LÂCHABLE à tout moment (R-GD-14), escalade/saut interdits en portage (R-GD-13, via MovementAuthority).
-- Un seul porteur = lent (R-GD-15) ; PORTAGE À DEUX = aura de proximité : un coéquipier à portée
-- (assistRadius) lève l'effet du poids sur la vitesse (CarryAssisted lu par MovementAuthority). Bonus,
-- jamais un verrou ; aucun contenu inaccessible en solo. Réutilisé pour le portage d'un allié DOWNED
-- (§4.3, S2-04) une fois PlayerStateService en place. Runtime : require par instance.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local MovementAuthority = require(script.Parent.MovementAuthority)
local CarryConfig = require(ReplicatedStorage.Shared.Declarations.CarryConfig)
local Attr = require(ReplicatedStorage.Shared.Declarations.CharacterAttributes)
local CarryKind = require(ReplicatedStorage.Shared.Declarations.CarryKind)

local CarryService = {}

type Carry = { part: BasePart, weld: WeldConstraint }

-- Un joueur ne porte qu'UNE chose (deux mains) ; une part n'est portée que par un joueur.
local carriesByPlayer: { [Player]: Carry } = {}
local carrierByPart: { [BasePart]: Player } = {}

-- Offset de prise : HEAVY tenu selon la config (devant/haut) ; objet léger tenu devant, calé sur sa
-- taille. Les deux offsets vivent en données (CarryConfig), aucun magic number runtime.
local function gripCFrame(part: BasePart, heavy: boolean): CFrame
	if heavy then
		local o = CarryConfig.gripOffset
		return CFrame.new(o.x, o.y, o.z)
	end
	local l = CarryConfig.lightGripOffset
	return CFrame.new(0, l.y, -(part.Size.Z / 2 + l.margin))
end

-- Pendant le portage, on MASQUE le prompt collé à la statue (illisible en main) ; le lâcher se fait au
-- clavier/manette (G / bouton), affiché dans le CarryHud. Rétabli le prompt au lâcher.
local function setCarryPromptEnabled(part: BasePart, promptEnabled: boolean)
	local prompt = part:FindFirstChild("CarryPrompt")
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = promptEnabled
	end
end

-- Réinitialise le contrat d'attributs de portage et rend le mouvement au défaut (writer unique).
local function clearCarryAttributes(char: Instance?)
	if not char then
		return
	end
	char:SetAttribute(Attr.CarryKind, nil)
	char:SetAttribute(Attr.CarryAssisted, nil)
	char:SetAttribute(Attr.CarryWeight, 0)
	MovementAuthority.apply(char)
end

-- Source unique du payload "Carry" diffusé au client (le client ne fait pas autorité).
local function fireCarry(player: Player, carrying: boolean, kind: string?, twoHanded: boolean)
	Net.event("Carry")
		:FireClient(player, { carrying = carrying, kind = kind, twoHanded = twoHanded })
end

-- Fin de portage partagée par drop et consume : détruit le weld, rend les mains, rétablit le prompt.
-- reanchor=true (drop) : repose l'objet ancré là où il est (R-RBX-09). reanchor=false (consume) :
-- laisse l'objet au caller, qui le sécurise/détruit. Retourne la part, ou nil si rien n'était porté.
local function release(player: Player, reanchor: boolean): BasePart?
	local carry = carriesByPlayer[player]
	if not carry then
		return nil
	end
	carriesByPlayer[player] = nil
	carrierByPart[carry.part] = nil
	if carry.weld.Parent then
		carry.weld:Destroy()
	end
	local part = carry.part
	if reanchor and part.Parent then
		part.Massless = false
		part.CanCollide = true
		part.Anchored = true
	end
	setCarryPromptEnabled(part, true) -- le prompt « Porter » réapparaît
	clearCarryAttributes(player.Character)
	fireCarry(player, false, nil, false)
	return part
end

-- Lâcher : repose l'objet ancré là où il est (R-RBX-09), rend les mains.
function CarryService.drop(player: Player)
	release(player, true)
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
	if char:GetAttribute(Attr.Downed) == true then
		return -- BLESSÉ : ne porte pas (§4.4)
	end
	if char:GetAttribute(Attr.CanCarry) == false then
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
	char:SetAttribute(Attr.CarryKind, if heavy then CarryKind.HEAVY else CarryKind.LIGHT)
	char:SetAttribute(Attr.CarryWeight, (part:GetAttribute("LootWeight") :: number?) or 0)
	MovementAuthority.apply(char)
	setCarryPromptEnabled(part, false) -- prompt masqué en portage ; lâcher au clavier (G / manette)
	fireCarry(player, true, char:GetAttribute(Attr.CarryKind) :: string?, heavy)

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
	return release(player, false)
end

function CarryService.isCarrying(player: Player): boolean
	return carriesByPlayer[player] ~= nil
end

-- Un AUTRE joueur (personnage présent) est-il dans le rayon d'assistance du porteur ? (R-GD-15)
local function hasNearbyHelper(player: Player, hrp: BasePart): boolean
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local ochar = other.Character
			local ohrp = ochar and ochar:FindFirstChild("HumanoidRootPart") :: BasePart?
			if ohrp and (ohrp.Position - hrp.Position).Magnitude <= CarryConfig.assistRadius then
				return true
			end
		end
	end
	return false
end

-- Aura de portage à deux : lève le malus de poids d'un porteur HEAVY dès qu'un coéquipier est à portée.
-- Écrit CarryAssisted au BASCULEMENT seulement (pas d'écriture d'attribut par frame).
local function updateAssist()
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if not carriesByPlayer[player] or not char then
			continue
		end
		if char:GetAttribute(Attr.CarryKind) ~= CarryKind.HEAVY then
			continue
		end
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			continue
		end
		local assisted = hasNearbyHelper(player, hrp)
		if (char:GetAttribute(Attr.CarryAssisted) == true) ~= assisted then
			char:SetAttribute(Attr.CarryAssisted, assisted)
			MovementAuthority.apply(char)
		end
	end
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
		-- (porté par un autre : l'aide au portage passe par l'aura de proximité, pas par le prompt.)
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

	-- Aura de portage à deux (R-GD-15), throttlée (~5 Hz : la proximité n'a pas besoin de 60 Hz).
	local sinceAssist = 0
	RunService.Heartbeat:Connect(function(dt: number)
		sinceAssist += dt
		if sinceAssist >= CarryConfig.assistTickSeconds then
			sinceAssist = 0
			updateAssist()
		end
	end)
end

return CarryService
