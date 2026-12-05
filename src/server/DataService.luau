--!strict
-- Carga, guarda y expone los datos de cada jugador.
-- Si el DataStore no está disponible (p. ej. Studio sin acceso a API), usa memoria.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

export type OwnedCreature = { uid: number, id: string, shiny: boolean, size: string?, mut: string? }
-- La criatura del huevo ya está decidida, pero el cliente no la ve hasta que eclosiona
export type Egg = { uid: number, world: number, readyAt: number, id: string, shiny: boolean, odds: number?, size: string?, mut: string? }

export type Data = {
	coins: number,
	mana: number,
	creatures: { OwnedCreature },
	eggs: { Egg },
	nextUid: number,
	upgrades: { [string]: number },
	discovered: { [string]: boolean },
	totalHatched: number,
	totalConjured: number,
	bestWorld: number,
	stored: number,
}

local DataService = {}

local STORE_NAME = "PortalesData_v2"
local AUTOSAVE = 120

local store: DataStore? = nil
local storeOk = false
local profiles: { [Player]: Data } = {}
local session: { [Player]: { [string]: any } } = {}

local function defaultData(): Data
	return {
		coins = 0,
		mana = 0,
		creatures = {},
		eggs = {},
		nextUid = 1,
		upgrades = { wand = 0, book = 0, incubator = 0, warmth = 0, pedestal = 0 },
		discovered = {},
		totalHatched = 0,
		totalConjured = 0,
		bestWorld = 0,
		stored = 0,
	}
end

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

-- Las mejores criaturas ocupan los pedestales y generan dinero
function DataService.displayed(data: Data): { OwnedCreature }
	local sorted = table.clone(data.creatures)
	table.sort(sorted, function(a, b)
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut)
	end)
	local n = math.min(#sorted, Config.pedestalSlots(data.upgrades.pedestal))
	return table.move(sorted, 1, n, 1, {})
end

function DataService.income(data: Data): number
	local total = 0
	for _, c in DataService.displayed(data) do
		total += Config.creatureIncome(c.id, c.shiny, c.size, c.mut)
	end
	return total
end

function DataService.push(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local eggs = {}
	for _, e in data.eggs do
		-- el tamaño se ve (el huevo crece); la especie y la mutación no
		table.insert(eggs, { uid = e.uid, world = e.world, readyAt = e.readyAt, size = e.size, mut = e.mut })
	end
	Remotes.event("State"):FireClient(player, {
		coins = data.coins,
		mana = data.mana,
		creatures = data.creatures,
		eggs = eggs,
		upgrades = data.upgrades,
		discovered = data.discovered,
		income = DataService.income(data),
		incubators = Config.incubatorSlots(data.upgrades.incubator),
		pedestals = Config.pedestalSlots(data.upgrades.pedestal),
		manaRate = Config.manaRate(data.upgrades.book),
		luck = Config.wandLuck(data.upgrades.wand),
		bestWorld = data.bestWorld,
		totalHatched = data.totalHatched,
		totalConjured = data.totalConjured,
		stored = data.stored,
	})
	player:SetAttribute("Coins", data.coins)
	player:SetAttribute("Mana", data.mana)
end

function DataService.newUid(data: Data): number
	local uid = data.nextUid
	data.nextUid += 1
	return uid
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
