--!strict
-- Punto de entrada del servidor: crea remotos, mapa y servicios.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.init()

local MapBuilder = require(script.MapBuilder)
local DataService = require(script.DataService)
local PortalService = require(script.PortalService)
local RouletteService = require(script.RouletteService)
local SanctuaryService = require(script.SanctuaryService)

local built = MapBuilder.build()

DataService.init()
PortalService.init()
RouletteService.init()
SanctuaryService.init(built.plots)

print("[Portales] Servidor listo")
