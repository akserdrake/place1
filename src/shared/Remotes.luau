--!strict
-- Nombres de los remotos. El servidor los crea al arrancar; el cliente los espera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local EVENTS = {
	"State", -- S->C: datos del jugador (snapshot)
	"Announce", -- S->Todos: anuncio de mítica/secreta
	"Bubble", -- S->C: aparece una burbuja de multiplicador mientras lees
	"Reward", -- S->C: mundo completado (recompensa)
}

local FUNCTIONS = {
	"Conjure", -- tirada: viaje por los portales, da un huevo
	"Read", -- empezar/dejar de leer el Grimorio
	"Hatch", -- abrir un huevo listo
	"Sell", -- vender una criatura
	"Buy", -- comprar mejora
	"Pop", -- tocar una burbuja de multiplicador
	"Place", -- colocar un huevo (en un nido) o una criatura (en el prado) desde la bolsa
	"Unplace", -- guardar una criatura en la bolsa
	"EquipBest", -- colocar las mejores criaturas
	"Charge", -- empezar el medidor de fuerza antes de conjurar
	"Wand", -- comprar / equipar una varita del catálogo
	"Spin", -- girar la ruleta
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
