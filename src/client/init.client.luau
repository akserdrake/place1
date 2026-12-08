--!strict
-- Punto de entrada del cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.State)
local Sounds = require(script.Sounds)
local Reveal = require(script.Reveal)
local Hatch = require(script.Hatch)
local PortalController = require(script.PortalController)
local World = require(script.World)
local CastAnim = require(script.CastAnim)
local UI = require(script.UI)

-- la cámara no se aleja tanto como para salirse del recinto de juego
game:GetService("Players").LocalPlayer.CameraMaxZoomDistance = 70

State.init()
Sounds.init()
Reveal.init()
Hatch.init()
PortalController.init()
World.init()
CastAnim.init()
UI.init()

Remotes.event("Announce").OnClientEvent:Connect(function(info)
	Reveal.announce(info.player, info.id, info.shiny, Config.variantTag(info.size, info.mut, false, info.ench))
end)
