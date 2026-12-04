--!strict
-- Punto de entrada del servidor: crea remotos, mapa y servicios.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.init()

local MapBuilder = require(script.MapBuilder)
local DataService = require(script.DataService)
local FlightService = require(script.FlightService)
local NestService = require(script.NestService)
local RouletteService = require(script.RouletteService)
local SanctuaryService = require(script.SanctuaryService)

local built = MapBuilder.build()

DataService.init()
FlightService.init()
NestService.init()
RouletteService.init()
SanctuaryService.init(built.plots, built.shop)

print("[Cielo] Servidor listo")
