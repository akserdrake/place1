--!strict
-- Nombres de los remotos. El servidor los crea al arrancar; el cliente los espera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local EVENTS = {
	"Capture", -- C->S: id de criatura del abismo
	"State", -- S->C: datos del jugador (snapshot)
	"Reveal", -- S->C: revelar una criatura conseguida
	"Announce", -- S->Todos: anuncio de mítica/secreta
	"FlightEnded", -- S->C: fin del vuelo (resumen)
	"Ring", -- C->S: atravesó un anillo
	"EndFlight", -- C->S: el cliente terminó el vuelo (cayendo sin rebotes)
	"OpenShop", -- S->C: abrir la tienda (ProximityPrompt)
}

local FUNCTIONS = {
	"Launch", -- lanzarse desde el cañón
	"Spin", -- tirar la ruleta
	"NestStart", -- poner dos criaturas a criar
	"NestHatch", -- abrir el huevo
	"Sell", -- vender una criatura
	"Buy", -- comprar mejora
}

local folder: Folder

function Remotes.init()
	assert(RunService:IsServer(), "Remotes.init solo en servidor")
	local f = Instance.new("Folder")
	f.Name = "Remotes"
	for _, name in EVENTS do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = f
	end
	for _, name in FUNCTIONS do
		local r = Instance.new("RemoteFunction")
		r.Name = name
		r.Parent = f
	end
	f.Parent = ReplicatedStorage
	folder = f
end

local function getFolder(): Folder
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	end
	return folder
end

function Remotes.event(name: string): RemoteEvent
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Remotes.func(name: string): RemoteFunction
	return getFolder():WaitForChild(name) :: RemoteFunction
end

return Remotes
