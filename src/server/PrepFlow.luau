--!strict
-- PROJET EXPEDITION — PrepFlow : coordinateur du SAS DE PRÉPARATION (spec 2026-08-03-sas-preparation, P-01/
-- P-03). Autorité serveur (R-GD-19). Passer un portail du Hub appelle `enter(player, dest)` : on retient la
-- destination PAR JOUEUR (pending), on téléporte au sas (Workspace.Maps.Preparation, via PortalService), et
-- on lance un compte à rebours PAR JOUEUR. Le joueur part vers sa destination soit à 0, soit en MARCHANT dans
-- le `Portal` de la prép (couture : Portal.Ground, réutilise StepTrigger — même feel que le Hub). Un jeton
-- par joueur invalide tout timer en vol (départ anticipé, ré-entrée). Aucune règle de score/butin/Danger ici
-- (Approche A : la boucle est différée). Forward-compatible groupes (P-02). Require instance.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net)
local PrepConfig = require(ReplicatedStorage.Shared.Declarations.PrepConfig)
local PortalService = require(script.Parent.PortalService)
local StepTrigger = require(script.Parent.StepTrigger)

local PrepFlow = {}

local pending: { [Player]: string } = {} -- destination retenue par joueur (nom de map)
local token: { [Player]: number } = {} -- jeton anti-course du timer par joueur

-- Départ effectif : téléporte vers la destination retenue (si présente) et nettoie. Idempotent.
local function launch(player: Player)
	local dest = pending[player]
	if not dest then
		return
	end
	token[player] = (token[player] or 0) + 1 -- invalide tout timer encore en vol
	pending[player] = nil
	Net.event("PrepCountdown"):FireClient(player, { dest = dest, seconds = 0 }) -- ferme l'affichage
	PortalService.teleport(player, dest)
end

-- Départ DIRECT vers une map fixe depuis le sas (ex. `Hub` = retour) : annule le départ prévu + le chrono.
local function directDepart(player: Player, target: string)
	pending[player] = nil
	token[player] = (token[player] or 0) + 1 -- annule le timer en vol
	Net.event("PrepCountdown"):FireClient(player, { dest = "", seconds = 0 }) -- efface le chrono
	PortalService.teleport(player, target)
end

-- Compte à rebours PAR JOUEUR : diffuse chaque seconde, part à 0 si le jeton est toujours valide.
local function startCountdown(player: Player, dest: string)
	token[player] = (token[player] or 0) + 1
	local myToken = token[player]
	task.spawn(function()
		for remaining = PrepConfig.COUNTDOWN, 1, -1 do
			if token[player] ~= myToken then
				return -- départ anticipé (Portal) ou ré-entrée : ce timer est annulé
			end
			Net.event("PrepCountdown"):FireClient(player, { dest = dest, seconds = remaining })
			task.wait(1)
		end
		if token[player] == myToken then
			launch(player)
		end
	end)
end

-- Un joueur passe un portail du Hub : retient la destination, l'emmène au sas, lance son compte à rebours.
function PrepFlow.enter(player: Player, dest: string)
	pending[player] = dest
	PortalService.teleport(player, PrepConfig.MAP)
	startCountdown(player, dest)
end

-- Étiquette flottante au-dessus d'un portail de la prép (couture VISUELLE appliquée EN CODE, R-RBX-15 : le
-- texte n'est pas figé dans l'asset). Idempotent (posée une seule fois).
local function floatingLabel(parent: Instance, anchor: BasePart, text: string)
	if parent:FindFirstChild("PortalLabel") then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "PortalLabel"
	bb.Adornee = anchor
	bb.Size = UDim2.fromOffset(230, 56)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 11, 0)
	bb.AlwaysOnTop = true
	local l = Instance.new("TextLabel")
	l.Size = UDim2.fromScale(1, 1)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.Font = Enum.Font.GothamBold
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.3
	l.Text = text
	l.Parent = bb
	bb.Parent = parent
end

function PrepFlow.start()
	-- Nettoyage synchrone (ne bloque rien).
	Players.PlayerRemoving:Connect(function(player)
		pending[player] = nil
		token[player] = nil
	end)

	-- Câbler « marcher dans le Portal de la prép = partir » SANS BLOQUER le démarrage : la map Preparation
	-- peut arriver après le boot (ou être absente selon la place jouée). ⚠ BUG CORRIGÉ : un WaitForChild
	-- bloquant ici empêchait HubPortals.setup() (appelé juste après) → aucun portail câblé. On le fait donc
	-- en tâche de fond avec timeout ; le départ par timer fonctionne de toute façon.
	task.spawn(function()
		local maps = Workspace:FindFirstChild("Maps")
		local prep = maps and maps:WaitForChild(PrepConfig.MAP, 20)
		if not prep then
			warn("[PrepFlow] map " .. PrepConfig.MAP .. " absente — départ par timer seul.")
			return
		end
		-- HOMOGÈNE AVEC LE HUB : scan des descendants pour tout Model `Portal` portant l'attribut `Destination`
		-- (nichable dans un parent déco). CHOSEN → sortie dynamique (map choisie, pending) ; autre valeur →
		-- téléport direct (ex. `Hub` = retour). Marcher sur son `Ground` déclenche l'action + étiquette.
		local count = 0
		for _, model in ipairs(prep:GetDescendants()) do
			if not (model:IsA("Model") and model.Name == PrepConfig.PORTAL_NAME) then
				continue
			end
			local dest = model:GetAttribute(PrepConfig.DEST_ATTR)
			local ground = model:FindFirstChild("Ground")
			if
				typeof(dest) ~= "string"
				or dest == ""
				or not (ground and ground:IsA("BasePart"))
			then
				continue
			end
			if dest == PrepConfig.CHOSEN then
				StepTrigger.on(ground, 1, function(player: Player)
					if pending[player] then
						launch(player)
					end
				end)
				floatingLabel(model, ground, PrepConfig.EXIT_LABEL)
			else
				local target = dest
				StepTrigger.on(ground, 1, function(player: Player)
					directDepart(player, target)
				end)
				local label = if target == PrepConfig.HUB
					then PrepConfig.RETURN_LABEL
					else "→ " .. target
				floatingLabel(model, ground, label)
			end
			count += 1
		end
		if count == 0 then
			warn(
				"[PrepFlow] aucun Model 'Portal' avec attribut 'Destination' dans "
					.. PrepConfig.MAP
					.. " — départ par timer seul."
			)
		end
	end)
end

return PrepFlow
