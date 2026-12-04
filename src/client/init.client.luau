--!strict
-- Punto de entrada del cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.State)
local Reveal = require(script.Reveal)
local FlightController = require(script.FlightController)
local UI = require(script.UI)

State.init()
Reveal.init()
FlightController.init()
UI.init()

Remotes.event("Reveal").OnClientEvent:Connect(function(info)
	Reveal.show(info.id, info.shiny, info.source)
	if info.stored == false then
		UI.toast("Inventario lleno: vendida automáticamente", Color3.fromRGB(255, 200, 120))
	end
end)

Remotes.event("Announce").OnClientEvent:Connect(function(info)
	Reveal.announce(info.player, info.id, info.shiny)
end)
