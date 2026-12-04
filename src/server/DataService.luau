--!strict
-- Carga, guarda y expone los datos de cada jugador.
-- Si el DataStore no está disponible (p. ej. Studio sin acceso a API), usa memoria.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type OwnedCreature = { uid: number, id: string, shiny: boolean }

export type Data = {
	coins: number,
	creatures: { OwnedCreature },
	nextUid: number,
	upgrades: { [string]: number },
	nest: { a: number?, b: number?, readyAt: number? },
	rouletteCharge: number,
	spins: number,
	discovered: { [string]: boolean },
	totalCaught: number,
	energy: number,
	energyCharge: number,
	bestHeight: number,
}

local DataService = {}

local STORE_NAME = "CieloData_v1"
local AUTOSAVE = 120

local store: DataStore? = nil
local storeOk = false
local profiles: { [Player]: Data } = {}
-- Estado de sesión que no se guarda (racha, inmersión, etc.)
local session: { [Player]: { [string]: any } } = {}

local function defaultData(): Data
	return {
		coins = 0,
		creatures = {},
		nextUid = 1,
		upgrades = { cannon = 0, generator = 0, sanctuary = 0, nest = 0 },
		nest = {},
		rouletteCharge = 0,
		spins = 1, -- primera tirada gratis
		discovered = {},
		totalCaught = 0,
		energy = 1, -- un lanzamiento potenciado de regalo
		energyCharge = 0,
		bestHeight = 0,
	}
end

-- Rellena campos que falten en datos antiguos
local function reconcile(data: any): Data
	local template = defaultData()
	for k, v in template :: any do
		if data[k] == nil then
			data[k] = v
		end
	end
	for k, v in template.upgrades do
		if data.upgrades[k] == nil then
			data.upgrades[k] = v
		end
	end
	return data
end

local function key(player: Player): string
	return "u_" .. player.UserId
end

local function load(player: Player): Data
	if storeOk and store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key(player))
		end)
		if ok then
			return reconcile(result or defaultData())
		end
		warn("[DataService] No se pudo cargar a", player.Name, result)
	end
	return defaultData()
end

local function save(player: Player)
	local data = profiles[player]
	if not data or not storeOk or not store then
		return
	end
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(key(player), data)
	end)
	if not ok then
		warn("[DataService] No se pudo guardar a", player.Name, err)
	end
end

function DataService.get(player: Player): Data?
	return profiles[player]
end

function DataService.session(player: Player): { [string]: any }
	local s = session[player]
	if not s then
		s = {}
		session[player] = s
	end
	return s
end

-- Ingresos por segundo (los N mejores ocupan el santuario), sin multiplicador
function DataService.baseIncome(data: Data): number
	local incomes = {}
	for _, c in data.creatures do
		table.insert(incomes, Config.creatureIncome(c.id, c.shiny))
	end
	table.sort(incomes, function(a, b)
		return a > b
	end)
	local slots = Config.Sanctuary.baseSlots + data.upgrades.sanctuary * Config.Sanctuary.perLevel
	local total = 0
	for i = 1, math.min(slots, #incomes) do
		total += incomes[i]
	end
	return total
end

function DataService.multiplier(player: Player): number
	local s = DataService.session(player)
	return Config.streakMultiplier(s.streak or 0)
end

-- Envía el snapshot al cliente
function DataService.push(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local s = DataService.session(player)
	Remotes.event("State"):FireClient(player, {
		coins = data.coins,
		creatures = data.creatures,
		upgrades = data.upgrades,
		nest = data.nest,
		rouletteCharge = data.rouletteCharge,
		spins = data.spins,
		discovered = data.discovered,
		income = DataService.baseIncome(data) * DataService.multiplier(player),
		slots = Config.Sanctuary.baseSlots + data.upgrades.sanctuary * Config.Sanctuary.perLevel,
		streak = s.streak or 0,
		streakExpires = s.streakExpires,
		energy = data.energy,
		energyMax = Config.energyMax(data.upgrades.generator),
		bestHeight = data.bestHeight,
		serverTime = workspace:GetServerTimeNow(),
	})
end

-- Añade una criatura; devuelve la entrada creada (o nil si inventario lleno)
function DataService.addCreature(player: Player, id: string, shiny: boolean): OwnedCreature?
	local data = profiles[player]
	if not data then
		return nil
	end
	if #data.creatures >= Config.Sanctuary.maxInventory then
		-- Inventario lleno: se vende automáticamente
		data.coins += Config.creatureIncome(id, shiny) * Config.SellSeconds
		return nil
	end
	local entry = { uid = data.nextUid, id = id, shiny = shiny }
	data.nextUid += 1
	table.insert(data.creatures, entry)
	data.discovered[id] = true
	data.totalCaught += 1
	return entry
end

function DataService.findCreature(data: Data, uid: number): (OwnedCreature?, number?)
	for i, c in data.creatures do
		if c.uid == uid then
			return c, i
		end
	end
	return nil, nil
end

function DataService.init()
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
		-- Prueba de acceso (falla en Studio sin "Enable Studio Access to API Services")
		local probeOk, probeErr = pcall(function()
			return (store :: DataStore):GetAsync("__probe")
		end)
		storeOk = probeOk
		if not probeOk then
			warn("[DataService] DataStore no disponible, se usan datos en memoria:", probeErr)
		end
	else
		warn("[DataService] DataStore no disponible:", result)
	end

	local function onJoin(player: Player)
		profiles[player] = load(player)
		DataService.push(player)
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in Players:GetPlayers() do
		task.spawn(onJoin, p)
	end

	Players.PlayerRemoving:Connect(function(player)
		save(player)
		profiles[player] = nil
		session[player] = nil
	end)

	game:BindToClose(function()
		for _, p in Players:GetPlayers() do
			save(p)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for _, p in Players:GetPlayers() do
				task.spawn(save, p)
			end
		end
	end)
end

return DataService
