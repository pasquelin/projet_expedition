--!strict
-- PROJET EXPEDITION — Préférences client (session). Persistance DataStore : couche ultérieure.
-- L'axe inversé (invertY) est un besoin d'accessibilité (demande propriétaire). Client, std roblox.
local Settings = {}

type Listener = (name: string) -> ()

local state: { [string]: any } = {
	invertY = false, -- accessibilité : inverse l'axe vertical de la caméra
	sensitivity = 0.4, -- sensibilité souris de la caméra custom
}
local listeners: { Listener } = {}

function Settings.get(name: string): any
	return state[name]
end

function Settings.set(name: string, value: any)
	state[name] = value
	for _, cb in listeners do
		cb(name)
	end
end

function Settings.onChanged(cb: Listener)
	table.insert(listeners, cb)
end

return Settings
