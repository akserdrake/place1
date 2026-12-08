--!strict
-- Configuración central: rarezas, criaturas, mundos, maná (fuerza), huevos y tienda.
-- Todo el balance se ajusta aquí.

local Config = {}
local rgb = Color3.fromRGB

-- Velocidad al andar (la de Roblox es 16; el mapa es grande)
Config.WalkSpeed = 26

-- Plano del mapa (servidor y cliente leen de aquí). El suelo está a y = groundY.
-- Zona de recintos: pasillo central (eje Z) con 3 recintos a cada lado. Al norte (-Z) está la
-- línea de lanzamiento y, detrás, el pasadizo mágico que acaba en el portal.
Config.Layout = {
	groundY = 1,
	avenueW = 76,
	plotW = 66, -- ancho del recinto (a lo largo del pasillo)
	plotD = 76, -- fondo del recinto
	plotZ = { -86, 0, 86 },
	wallX = 122,
	southZ = 134,
	castZ = -168, -- línea de lanzamiento
	castHalfW = 24,
	castDepth = 28, -- se puede conjurar desde la línea hasta esta distancia detrás
	passHalfW = 24,
	passEndZ = -312,
	portal = Vector3.new(0, 21, -296),
	portalRadius = 17,
	stalls = {
		Sell = { Vector3.new(-58, 1, -146) },
		Wand = { Vector3.new(58, 1, -146) },
	},
	wheel = Vector3.new(-96, 1, -146),
}

-- ¿Está en la zona de lanzar (detrás de la línea)?
function Config.inCastZone(pos: Vector3): boolean
	local L = Config.Layout
	return math.abs(pos.X) <= L.castHalfW and pos.Z >= L.castZ - 3 and pos.Z <= L.castZ + L.castDepth
end

-- Iconos de la GUI (del FOLK Icon Pack, subidos a la cuenta del juego)
Config.Icons = {
	shop = "rbxassetid://138562971102854",
	paw = "rbxassetid://98174418366522",
	book = "rbxassetid://108110854716602",
	egg = "rbxassetid://120459523852708",
	egg2 = "rbxassetid://136512446093365",
	mana = "rbxassetid://85545309638752",
	cash = "rbxassetid://126645822835462",
	sell = "rbxassetid://139504116685115",
	upgrade = "rbxassetid://98441122015849",
	fire = "rbxassetid://104217135842943",
	leaf = "rbxassetid://91827456836968",
	close = "rbxassetid://90443501455599",
	luck2 = "rbxassetid://118620769813176",
	piggy = "rbxassetid://96585823327594",
	potion = "rbxassetid://128557936202420",
	gift = "rbxassetid://106998270298111",
	portal = "rbxassetid://134453785855949",
	robux = "rbxassetid://80348396109937",
	trophy = "rbxassetid://85000242911549",
	lock = "rbxassetid://111344317318647",
	backpack = "rbxassetid://133103590404881",
	wheel = "rbxassetid://98972106061068",
}

----------------------------------------------------------------------
-- Rarezas
----------------------------------------------------------------------
export type Rarity = { name: string, order: number, color: Color3, income: number }

Config.Rarities = {
	Comun = { name = "Común", order = 1, color = rgb(180, 190, 200), income = 1 },
	Rara = { name = "Rara", order = 2, color = rgb(10, 108, 255), income = 3 },
	Epica = { name = "Épica", order = 3, color = rgb(204, 0, 255), income = 15 },
	Legendaria = { name = "Legendaria", order = 4, color = rgb(255, 196, 0), income = 120 },
	Mitica = { name = "Mítica", order = 5, color = rgb(255, 10, 60), income = 1500 },
	Secreta = { name = "Secreta", order = 6, color = rgb(0, 240, 255), income = 20000 },
} :: { [string]: Rarity }

Config.RarityOrder = { "Comun", "Rara", "Epica", "Legendaria", "Mitica", "Secreta" }

Config.ShinyMultiplier = 3
Config.ShinyBaseChance = 0.02

----------------------------------------------------------------------
-- Variantes: cada criatura sale con un TAMAÑO y una MUTACIÓN aparte de su especie.
-- Con mucha suerte, un bicho de un mundo de atrás puede valer más que uno raro.
----------------------------------------------------------------------
export type Variant = { key: string, name: string, mult: number, chance: number, scale: number?, color: Color3? }

Config.Sizes = {
	{ key = "Normal", name = "", mult = 1, chance = 1, scale = 1 },
	{ key = "Grande", name = "GRANDE", mult = 2, chance = 1 / 8, scale = 1.45 },
	{ key = "Gigante", name = "GIGANTE", mult = 6, chance = 1 / 60, scale = 2 },
	{ key = "Colosal", name = "COLOSAL", mult = 25, chance = 1 / 700, scale = 2.8 },
} :: { Variant }

Config.Mutations = {
	{ key = "Normal", name = "", mult = 1, chance = 1 },
	{ key = "Oro", name = "ORO", mult = 3, chance = 1 / 25, color = rgb(255, 196, 30) },
	{ key = "Esmeralda", name = "ESMERALDA", mult = 8, chance = 1 / 180, color = rgb(30, 220, 110) },
	{ key = "Diamante", name = "DIAMANTE", mult = 30, chance = 1 / 2000, color = rgb(140, 235, 255) },
	{ key = "Arcoiris", name = "ARCOÍRIS", mult = 120, chance = 1 / 25000, color = rgb(255, 80, 220) },
} :: { Variant }

local function findVariant(list: { Variant }, key: string?): Variant
	for _, v in list do
		if v.key == key then
			return v
		end
	end
	return list[1]
end

-- ENCANTAMIENTOS: se sortean al ABRIR el huevo. La misma criatura puede salir encantada y
-- multiplicar su dinero (x2, x3, x4, x7, x10, x25, x50).
Config.Enchants = {
	{ key = "Normal", name = "", mult = 1, chance = 1 },
	{ key = "E2", name = "ENCANTADO x2", mult = 2, chance = 1 / 5, color = rgb(170, 200, 255) },
	{ key = "E3", name = "ENCANTADO x3", mult = 3, chance = 1 / 15, color = rgb(120, 170, 255) },
	{ key = "E4", name = "ENCANTADO x4", mult = 4, chance = 1 / 45, color = rgb(150, 110, 255) },
	{ key = "E7", name = "ENCANTADO x7", mult = 7, chance = 1 / 200, color = rgb(200, 80, 255) },
	{ key = "E10", name = "ENCANTADO x10", mult = 10, chance = 1 / 900, color = rgb(255, 80, 200) },
	{ key = "E25", name = "ENCANTADO x25", mult = 25, chance = 1 / 7000, color = rgb(255, 170, 40) },
	{ key = "E50", name = "ENCANTADO x50", mult = 50, chance = 1 / 40000, color = rgb(255, 240, 120) },
} :: { Variant }

function Config.enchant(key: string?): Variant
	return findVariant(Config.Enchants, key)
end

-- Multiplicador total de una criatura (tamaño x mutación x encantamiento x brillante)
function Config.totalMult(size: string?, mut: string?, ench: string?, shiny: boolean?): number
	local m = Config.size(size).mult * Config.mutation(mut).mult * Config.enchant(ench).mult
	return if shiny then m * Config.ShinyMultiplier else m
end

function Config.size(key: string?): Variant
	return findVariant(Config.Sizes, key)
end

function Config.mutation(key: string?): Variant
	return findVariant(Config.Mutations, key)
end

----------------------------------------------------------------------
-- Criaturas (modelos voxel en ReplicatedStorage.Shared.Models)
----------------------------------------------------------------------
export type Creature = { name: string, rarity: string, model: string, scale: number }

local function c(name: string, rarity: string, model: string, scale: number): Creature
	return { name = name, rarity = rarity, model = model, scale = scale }
end

Config.Creatures = {
	ZorroArcano = c("Zorro Arcano", "Comun", "ZorroArcano", 1),
	ConejoMusgo = c("Conejo de Musgo", "Comun", "ConejoMusgo", 1),
	BuhoLunar = c("Búho Lunar", "Rara", "BuhoLunar", 1.1),
	AjoloteCristal = c("Ajolote de Cristal", "Rara", "AjoloteCristal", 1.1),
	PinguinoGema = c("Pingüino Gema", "Epica", "PinguinoGema", 1.2),
	PandaBrasa = c("Panda de Brasa", "Epica", "PandaBrasa", 1.25),
	PatoIgneo = c("Pato Ígneo", "Legendaria", "PatoIgneo", 1.35),
	AjoloteAbisal = c("Ajolote Abisal", "Legendaria", "AjoloteAbisal", 1.4),
	BuhoSombrio = c("Búho Sombrío", "Mitica", "BuhoSombrio", 1.5),
	ZorroAstral = c("Zorro Astral", "Legendaria", "ZorroAstral", 1.5),
	ConejoAurora = c("Conejo Aurora", "Mitica", "ConejoAurora", 1.6),
	PandaVacio = c("Panda del Vacío", "Mitica", "PandaVacio", 1.7),
	PinguinoEterno = c("Pingüino Eterno", "Secreta", "PinguinoEterno", 1.9),
	PatoPrimordial = c("Pato Primordial", "Secreta", "PatoPrimordial", 2),
} :: { [string]: Creature }

----------------------------------------------------------------------
-- Mundos. Cada conjuro empieza en el mundo 1; en cada portal tu MANÁ
-- (fuerza) y tu suerte deciden si pasas al siguiente.
-- need = maná con el que ese portal se abre con su probabilidad base.
----------------------------------------------------------------------
export type World = {
	name: string, color: Color3, sky: Color3, pass: number, need: number,
	hatch: number, egg: { Color3 }, spawns: { [string]: number },
}

Config.Worlds = {
	{ name = "Bosque Encantado", color = rgb(90, 220, 110), sky = rgb(30, 70, 45), pass = 1, need = 0, hatch = 45,
		egg = { rgb(140, 240, 120), rgb(255, 255, 255) }, spawns = { ZorroArcano = 55, ConejoMusgo = 40, BuhoLunar = 5 } },
	{ name = "Cueva de Cristal", color = rgb(110, 200, 255), sky = rgb(30, 40, 90), pass = 0.45, need = 2000, hatch = 120,
		egg = { rgb(110, 220, 255), rgb(180, 100, 255) }, spawns = { AjoloteCristal = 60, BuhoLunar = 30, PinguinoGema = 10 } },
	{ name = "Volcán", color = rgb(255, 100, 30), sky = rgb(70, 20, 10), pass = 0.35, need = 18000, hatch = 300,
		egg = { rgb(255, 90, 30), rgb(255, 220, 60) }, spawns = { PandaBrasa = 55, PinguinoGema = 35, PatoIgneo = 10 } },
	{ name = "Abismo", color = rgb(40, 90, 230), sky = rgb(5, 10, 30), pass = 0.27, need = 150000, hatch = 600,
		egg = { rgb(30, 50, 150), rgb(0, 255, 210) }, spawns = { AjoloteAbisal = 55, PatoIgneo = 38, BuhoSombrio = 7 } },
	{ name = "Reino Celestial", color = rgb(255, 225, 120), sky = rgb(120, 160, 230), pass = 0.21, need = 1200000, hatch = 1200,
		egg = { rgb(255, 230, 120), rgb(255, 255, 255) }, spawns = { ZorroAstral = 60, ConejoAurora = 32, BuhoSombrio = 8 } },
	{ name = "Vacío", color = rgb(180, 60, 255), sky = rgb(8, 0, 15), pass = 0.16, need = 10000000, hatch = 2400,
		egg = { rgb(40, 20, 60), rgb(200, 80, 255) }, spawns = { PandaVacio = 80, PinguinoEterno = 20 } },
	{ name = "Origen", color = rgb(255, 255, 255), sky = rgb(255, 240, 200), pass = 0.12, need = 80000000, hatch = 4800,
		egg = { rgb(255, 255, 255), rgb(255, 60, 220) }, spawns = { PinguinoEterno = 50, PatoPrimordial = 50 } },
} :: { World }

Config.MaxPass = 0.85

----------------------------------------------------------------------
-- Maná = fuerza. Se gana leyendo el Grimorio (también AFK) y canalizando (activo).
----------------------------------------------------------------------
Config.Book = {
	range = 14, -- distancia máxima al atril para seguir leyendo
	perSecond = 1, -- maná por segundo leyendo (nivel 0)
	perLevel = 0.5, -- +50 % por nivel de lectura
	-- De vez en cuando sale una burbuja: x2 casi siempre, x3 rara. Al reventarla el maná va
	-- multiplicado unos segundos (no se acumulan).
	bubbleEvery = { 9, 16 }, -- segundos entre burbujas
	bubbleLife = 5, -- segundos que dura la burbuja si no la tocas
	bubbles = { { mult = 2, weight = 86 }, { mult = 3, weight = 14 } },
	boostSeconds = 5, -- lo que dura el multiplicador
}

Config.ConjureCooldown = 1.5

-- Bolsa de huevos (conjurados sin colocar todavía)
Config.EggBag = 24

-- Medidor de fuerza al conjurar: una barra sube y baja; si paras justo arriba, la tirada es más fuerte
Config.PowerMeter = {
	period = 0.9, -- segundos de una subida + bajada
	perfect = 0.94, -- a partir de aquí cuenta como "¡PERFECTO!"
	maxLuck = 1.6, -- suerte extra en lo más alto (x1.6)
}

-- Recompensa por completar un mundo (descubrir todas sus criaturas)
Config.WorldReward = {
	incomeBonus = 0.15, -- +15 % de dinero para siempre por cada mundo completado
	coins = { 500, 4000, 40000, 400000, 4000000, 40000000, 400000000 },
}

----------------------------------------------------------------------
-- Incubadoras
----------------------------------------------------------------------
Config.Incubators = { base = 2, max = 8 } -- huevos colocados a la vez en tu recinto

----------------------------------------------------------------------
-- Tienda
----------------------------------------------------------------------
export type Upgrade = { name: string, description: string, icon: string, maxLevel: number, baseCost: number, growth: number }

Config.Upgrades = {
	book = { name = "Lectura", description = "+50 % de maná al leer", icon = "book", maxLevel = 25, baseCost = 12000, growth = 2.4 },
	incubator = { name = "Huevos", description = "+1 huevo a la vez en tu recinto", icon = "egg", maxLevel = 6, baseCost = 40000, growth = 6 },
	warmth = { name = "Calor", description = "Los huevos eclosionan un 10 % antes", icon = "fire", maxLevel = 8, baseCost = 60000, growth = 4.5 },
	pedestal = { name = "Prado", description = "+2 criaturas sueltas que dan dinero", icon = "leaf", maxLevel = 5, baseCost = 90000, growth = 6 },
} :: { [string]: Upgrade }

Config.UpgradeOrder = { "book", "incubator", "warmth", "pedestal" }

-- Varitas: catálogo de la tienda de varitas (cada una más cara y con más suerte)
export type Wand = { name: string, luck: number, price: number, color: Color3 }
Config.Wands = {
	{ name = "Varita de Roble", luck = 1, price = 0, color = rgb(150, 100, 60) },
	{ name = "Rama Encantada", luck = 1.25, price = 90000, color = rgb(110, 200, 90) },
	{ name = "Varita de Cristal", luck = 1.6, price = 2000000, color = rgb(120, 210, 255) },
	{ name = "Varita de Brasa", luck = 2.1, price = 40000000, color = rgb(255, 110, 40) },
	{ name = "Varita Abisal", luck = 2.8, price = 800000000, color = rgb(40, 110, 230) },
	{ name = "Varita Celestial", luck = 3.8, price = 16000000000, color = rgb(255, 225, 120) },
	{ name = "Varita del Vacío", luck = 5.2, price = 300000000000, color = rgb(180, 60, 255) },
	{ name = "Varita del Origen", luck = 7.5, price = 6000000000000, color = rgb(255, 120, 230) },
} :: { Wand }

-- RULETA: al conjurar, además del huevo, hay una probabilidad MUY baja de ganar una tirada.
-- No depende de la suerte (ni de la comprada) ni del maná. Lo que sí depende del maná es lo
-- que dan los premios (Config.wheelTier).
export type Prize = { key: string, name: string, weight: number }
Config.Wheel = {
	chancePerConjure = 1 / 150,
	image = "rbxassetid://82161366656253",
	pointer = "rbxassetid://96928329006723",
	-- en el orden en que están dibujados, en sentido horario desde arriba
	prizes = {
		{ key = "jackpot", name = "Jackpot", weight = 2 },
		{ key = "coins", name = "Monedas", weight = 25 },
		{ key = "luck", name = "Suerte x2", weight = 12 },
		{ key = "treasure", name = "Tesoro", weight = 8 },
		{ key = "potion", name = "Poción", weight = 20 },
		{ key = "piggy", name = "Hucha", weight = 18 },
		{ key = "pet", name = "Mascota", weight = 12 },
		{ key = "egg", name = "Huevo", weight = 3 },
	} :: { Prize },
	coinBase = { 400, 4000, 40000, 400000, 4000000, 40000000, 400000000 },
	coinMult = { coins = 1, piggy = 3, treasure = 8, jackpot = 40 },
	luckSeconds = 600,
	-- tiradas de pago (hay que crear los productos en Roblox)
	buy = { { spins = 5, robux = 99, productId = 0 }, { spins = 10, robux = 179, productId = 0 } },
}

-- Nivel de premios según el maná: el mundo más lejano para el que ya tienes fuerza
function Config.wheelTier(mana: number): number
	local t = 1
	for i, w in Config.Worlds do
		if mana >= w.need then
			t = i
		end
	end
	return t
end

-- Qué da exactamente un premio con ese maná (texto para enseñar)
function Config.prizeText(key: string, mana: number): string
	local t = Config.wheelTier(mana)
	local mult = (Config.Wheel.coinMult :: any)[key]
	if mult then
		return "$" .. Config.formatNumber(Config.Wheel.coinBase[t] * mult)
	elseif key == "luck" then
		return "10 minutos"
	elseif key == "potion" then
		return "+" .. Config.formatNumber(Config.potionMana(mana)) .. " maná"
	elseif key == "pet" then
		return Config.Worlds[t].name
	end
	return Config.Worlds[math.min(#Config.Worlds, t + 1)].name
end

function Config.potionMana(mana: number): number
	local t = Config.wheelTier(mana)
	return math.floor(Config.Worlds[math.min(#Config.Worlds, t + 1)].need * 0.15)
end

-- Tienda de Robux (los IDs de producto hay que crearlos en Roblox y ponerlos aquí)
Config.RobuxShop = {
	{ name = "Dinero x2", description = "Doble de dinero para siempre", icon = "piggy", robux = 299, productId = 0, gamepass = true },
	{ name = "Suerte x2", description = "Doble de suerte en los portales", icon = "luck2", robux = 399, productId = 0, gamepass = true },
	{ name = "+2 huevos", description = "Dos huevos más a la vez", icon = "egg2", robux = 199, productId = 0, gamepass = true },
	{ name = "Maná x2", description = "Doble de maná al leer", icon = "potion", robux = 249, productId = 0, gamepass = true },
	{ name = "Pack de maná", description = "+10.000 de maná al momento", icon = "gift", robux = 49, productId = 0, gamepass = false },
}

-- Música (APM "Fun and Games"; versiones disponibles por si quieres cambiarla):
-- 1842942387 Underscore · 1841234502 original · 9045965605 · 1842909673 Sleigh Bells
Config.MusicId = 1842942387

Config.Pedestals = { base = 4, perLevel = 2 }
Config.MaxInventory = 200
Config.SellSeconds = 400 -- vender = 400 segundos de lo que genera

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
function Config.upgradeCost(key: string, level: number): number
	local u = Config.Upgrades[key]
	return math.floor(u.baseCost * u.growth ^ level)
end

function Config.creatureIncome(id: string, shiny: boolean?, size: string?, mut: string?, ench: string?): number
	local base = Config.Rarities[Config.Creatures[id].rarity].income
	return base * Config.totalMult(size, mut, ench, shiny)
end

-- Etiqueta corta de las variantes: "GIGANTE · ORO"
function Config.variantTag(size: string?, mut: string?, shiny: boolean?, ench: string?): string
	local parts = {}
	local en = Config.enchant(ench)
	if en.name ~= "" then
		table.insert(parts, "x" .. en.mult)
	end
	local sz, mu = Config.size(size), Config.mutation(mut)
	if sz.name ~= "" then
		table.insert(parts, sz.name)
	end
	if mu.name ~= "" then
		table.insert(parts, mu.name)
	end
	if shiny then
		table.insert(parts, "BRILLANTE")
	end
	return table.concat(parts, " · ")
end

function Config.wandLuck(index: number?): number
	local w = Config.Wands[index or 1] or Config.Wands[1]
	return w.luck
end

function Config.manaRate(bookLevel: number): number
	return Config.Book.perSecond * (1 + bookLevel * Config.Book.perLevel)
end

function Config.incubatorSlots(level: number): number
	return math.min(Config.Incubators.max, Config.Incubators.base + level)
end

function Config.pedestalSlots(level: number): number
	return Config.Pedestals.base + level * Config.Pedestals.perLevel
end

function Config.hatchTime(world: number, warmth: number): number
	return Config.Worlds[world].hatch * (0.9 ^ warmth)
end

-- Fuerza del maná frente a lo que pide un portal: 0 sin maná, 1 justo, hasta 2.5 si te sobra mucho
function Config.power(mana: number, need: number): number
	if need <= 0 then
		return 1
	end
	return math.clamp((mana / need) ^ 0.5, 0, 2)
end

-- Probabilidad de pasar el portal hacia el mundo i
function Config.passChance(i: number, mana: number, luck: number): number
	local w = Config.Worlds[i]
	return math.min(Config.MaxPass, w.pass * luck * Config.power(mana, w.need))
end

function Config.formatNumber(n: number): string
	n = math.floor(n)
	if n >= 1e15 then
		return string.format("%.1fQa", n / 1e15)
	elseif n >= 1e12 then
		return string.format("%.1fT", n / 1e12)
	elseif n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", ""))
end

function Config.formatTime(s: number): string
	s = math.max(0, math.ceil(s))
	if s >= 3600 then
		return string.format("%dh %02dm", s // 3600, (s % 3600) // 60)
	elseif s >= 60 then
		return string.format("%dm %02ds", s // 60, s % 60)
	end
	return s .. "s"
end

return Config
