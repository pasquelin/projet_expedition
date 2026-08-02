--!strict
-- PROJET EXPEDITION — Amorçage client. Active la caméra custom du jeu (toujours active).
-- Les réglages (invert Y, sensibilité…) sont lus en direct par la caméra. Client, std roblox.
local CameraController = require(script.Parent.CameraController)

CameraController.enable()
