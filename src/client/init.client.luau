--!strict
-- Punto de entrada del cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.State)
local Reveal = require(script.Reveal)
local PortalController = require(script.PortalController)
local World = require(script.World)
local UI = require(script.UI)

State.init()
Reveal.init()
PortalController.init()
World.init()
UI.init()

Remotes.event("Announce").OnClientEvent:Connect(function(info)
	Reveal.announce(info.player, info.id, info.shiny)
end)
