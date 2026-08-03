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
		local portal = prep and prep:FindFirstChild("Portal")
		local ground = portal and portal:FindFirstChild("Ground")
		if ground and ground:IsA("BasePart") then
			StepTrigger.on(ground, 1, function(player: Player)
				if pending[player] then
					launch(player)
				end
			end)
		else
			warn(
				"[PrepFlow] 'Portal/Ground' introuvable dans "
					.. PrepConfig.MAP
					.. " — départ par timer seul."
			)
		end
	end)
end

return PrepFlow
