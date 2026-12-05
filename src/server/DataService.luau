--!strict
-- Carga, guarda y expone los datos de cada jugador.
-- Si el DataStore no está disponible (p. ej. Studio sin acceso a API), usa memoria.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

-- placed = está suelta en el prado (gana dinero); si no, está en la bolsa
export type OwnedCreature = { uid: number, id: string, shiny: boolean, size: string?, mut: string?, placed: boolean? }
-- La criatura del huevo ya está decidida, pero el cliente no la ve hasta que eclosiona.
-- El huevo está en la BOLSA hasta que lo colocas en un nido: ahí empieza la cuenta atrás (readyAt).
export type Egg = { uid: number, world: number, readyAt: number?, id: string, shiny: boolean, odds: number?, size: string?, mut: string?, placed: boolean? }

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
	claimed: { [string]: boolean }, -- mundos completados (recompensa cobrada)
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
		claimed = {},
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
	-- migraciones: el dinero acumulado en la plataforma pasa al bolsillo
	if (data.stored or 0) > 0 then
		data.coins += math.floor(data.stored)
		data.stored = 0
	end
	-- huevos con cuenta atrás ya estaban en un nido
	for _, e in data.eggs do
		if e.placed == nil then
			e.placed = e.readyAt ~= nil
		end
	end
	-- si ninguna criatura estaba colocada, se colocan las mejores (como antes)
	local anyPlaced = false
	for _, c in data.creatures do
		if c.placed then
			anyPlaced = true
		end
	end
	if not anyPlaced and #data.creatures > 0 then
		local sorted = table.clone(data.creatures)
		table.sort(sorted, function(a, b)
			return Config.creatureIncome(a.id, a.shiny, a.size, a.mut) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut)
		end)
		for i = 1, math.min(#sorted, Config.pedestalSlots(data.upgrades.pedestal)) do
			sorted[i].placed = true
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
	return reconcile(defaultData())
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

-- Las criaturas COLOCADAS en el prado (hasta el máximo de sitios) generan dinero
function DataService.displayed(data: Data): { OwnedCreature }
	local list = {}
	for _, c in data.creatures do
		if c.placed then
			table.insert(list, c)
		end
	end
	table.sort(list, function(a, b)
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut)
	end)
	local n = math.min(#list, Config.pedestalSlots(data.upgrades.pedestal))
	return table.move(list, 1, n, 1, {})
end

-- Bonus permanente por mundos completados (todas sus criaturas descubiertas)
function DataService.worldBonus(data: Data): number
	local n = 0
	for _ in data.claimed do
		n += 1
	end
	return 1 + n * Config.WorldReward.incomeBonus
end

function DataService.income(data: Data): number
	local total = 0
	for _, c in DataService.displayed(data) do
		total += Config.creatureIncome(c.id, c.shiny, c.size, c.mut)
	end
	return total * DataService.worldBonus(data)
end

function DataService.placedEggs(data: Data): number
	local n = 0
	for _, e in data.eggs do
		if e.placed then
			n += 1
		end
	end
	return n
end

function DataService.push(player: Player)
	local data = profiles[player]
	if not data then
		return
	end
	local eggs = {}
	for _, e in data.eggs do
		-- el tamaño se ve (el huevo crece); la especie y la mutación no
		table.insert(eggs, { uid = e.uid, world = e.world, readyAt = e.readyAt, size = e.size, mut = e.mut, placed = e.placed })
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
		claimed = data.claimed,
		worldBonus = DataService.worldBonus(data),
		bagEggs = Config.EggBag,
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
