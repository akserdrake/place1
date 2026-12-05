--!strict
-- Punto de entrada del servidor: crea remotos, mapa y servicios.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
Remotes.init()

local MapBuilder = require(script.MapBuilder)
local DataService = require(script.DataService)
local PortalService = require(script.PortalService)
local LibraryService = require(script.LibraryService)
local SanctuaryService = require(script.SanctuaryService)

local built = MapBuilder.build()

DataService.init()
PortalService.init()
LibraryService.init()
SanctuaryService.init(built.plots)
PortalService.setEggCallback(SanctuaryService.refreshEggs)

print("[Portales] Servidor listo")

-- Solo en Studio: atajo para pruebas (dar maná a un jugador)
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction")
	bf.Name = "DevSetMana"
	bf.OnInvoke = function(player: Player, mana: number)
		local data = DataService.get(player)
		if data then
			data.mana = mana
			DataService.push(player)
			return true
		end
		return false
	end
	bf.Parent = game:GetService("ServerStorage")
end
