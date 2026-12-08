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
local WheelService = require(script.WheelService)

local built = MapBuilder.build()

DataService.init()
PortalService.init()
LibraryService.init()
SanctuaryService.init(built.plots)
PortalService.setEggCallback(SanctuaryService.refreshEggs)
WheelService.init()

print("[Portales] Servidor listo")

-- Solo en Studio: atajos para pruebas (maná, criaturas, huevo listo)
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction")
	bf.Name = "Dev"
	bf.OnInvoke = function(player: Player, kind: string, a: any, b: any, c: any, d: any)
		local data = DataService.get(player)
		if not data then
			return false
		end
		if kind == "mana" then
			data.mana = a
		elseif kind == "creature" then
			table.insert(data.creatures, { uid = DataService.newUid(data), id = a, shiny = b == true, size = c, mut = d, placed = true })
			data.discovered[a] = true
		elseif kind == "egg" then
			table.insert(data.eggs, { uid = DataService.newUid(data), world = a, readyAt = os.time(), id = b, shiny = false, odds = 1 / 300, size = c, mut = d, placed = true })
		elseif kind == "bagegg" then
			table.insert(data.eggs, { uid = DataService.newUid(data), world = a, id = b, shiny = false, odds = 1 / 50, size = c, mut = d, placed = false })
		elseif kind == "bagcreature" then
			table.insert(data.creatures, { uid = DataService.newUid(data), id = a, shiny = b == true, size = c, mut = d, placed = false })
		elseif kind == "stored" then
			data.stored = a
		elseif kind == "spins" then
			data.spins = a
		end
		DataService.push(player)
		SanctuaryService.refreshDisplay(player)
		SanctuaryService.refreshEggs(player)
		return true
	end
	bf.Parent = game:GetService("ServerStorage")
end
