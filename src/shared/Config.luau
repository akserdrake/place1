--!strict
-- Configuración central del juego: rarezas, criaturas, mundos de los portales, maná y mejoras.
-- Todo el balance se ajusta aquí.

local Config = {}

----------------------------------------------------------------------
-- Rarezas
----------------------------------------------------------------------
export type Rarity = {
	name: string,
	order: number,
	color: Color3,
	income: number, -- monedas por segundo en el santuario
}

Config.Rarities = {
	Comun = { name = "Común", order = 1, color = Color3.fromRGB(200, 200, 200), income = 1 },
	Rara = { name = "Rara", order = 2, color = Color3.fromRGB(70, 150, 255), income = 5 },
	Epica = { name = "Épica", order = 3, color = Color3.fromRGB(175, 80, 255), income = 25 },
	Legendaria = { name = "Legendaria", order = 4, color = Color3.fromRGB(255, 190, 40), income = 120 },
	Mitica = { name = "Mítica", order = 5, color = Color3.fromRGB(255, 60, 110), income = 600 },
	Secreta = { name = "Secreta", order = 6, color = Color3.fromRGB(20, 255, 200), income = 3000 },
} :: { [string]: Rarity }

Config.RarityOrder = { "Comun", "Rara", "Epica", "Legendaria", "Mitica", "Secreta" }

-- Variante "Brillante": multiplica los ingresos.
Config.ShinyMultiplier = 3
Config.ShinyBaseChance = 0.02 -- 2 % por captura, multiplicado por la suerte

----------------------------------------------------------------------
-- Criaturas (modelos provisionales; shape: pez | medusa | plana | anguila)
----------------------------------------------------------------------
export type Creature = {
	name: string,
	rarity: string,
	shape: string,
	color: Color3,
	accent: Color3,
	size: number,
}

local function c(name, rarity, shape, color, accent, size): Creature
	return { name = name, rarity = rarity, shape = shape, color = color, accent = accent, size = size }
end
local rgb = Color3.fromRGB

Config.Creatures = {
	-- Mundo 1: Bosque Encantado
	ZorroArcano = c("Zorro Arcano", "Comun", "pez", rgb(150, 110, 255), rgb(95, 243, 255), 2),
	SetaSaltarina = c("Seta Saltarina", "Comun", "medusa", rgb(255, 80, 80), rgb(255, 255, 255), 2),
	BuhoLunar = c("Búho Lunar", "Rara", "medusa", rgb(47, 79, 184), rgb(95, 243, 255), 2.4),
	-- Mundo 2: Cueva de Cristal
	GolemCuarzo = c("Gólem de Cuarzo", "Rara", "medusa", rgb(220, 180, 255), rgb(255, 255, 255), 2.8),
	MurcielagoGema = c("Murciélago Gema", "Rara", "plana", rgb(90, 40, 140), rgb(80, 255, 200), 2.4),
	SerpienteCristal = c("Serpiente de Cristal", "Epica", "anguila", rgb(150, 240, 255), rgb(255, 255, 255), 3),
	-- Mundo 3: Volcán
	SalamandraIgnea = c("Salamandra Ígnea", "Epica", "anguila", rgb(255, 110, 30), rgb(255, 230, 80), 3),
	ToroMagma = c("Toro de Magma", "Epica", "pez", rgb(90, 30, 20), rgb(255, 120, 20), 3.4),
	FenixBrasa = c("Fénix de Brasa", "Legendaria", "pez", rgb(255, 90, 20), rgb(255, 240, 120), 3.6),
	-- Mundo 4: Abismo
	MantaAbisal = c("Manta Abisal", "Legendaria", "plana", rgb(20, 30, 80), rgb(80, 200, 255), 4),
	KrakenSombrio = c("Kraken Sombrío", "Legendaria", "medusa", rgb(60, 20, 90), rgb(200, 80, 255), 4),
	LeviatanNegro = c("Leviatán Negro", "Mitica", "anguila", rgb(15, 15, 30), rgb(255, 60, 110), 5),
	-- Mundo 5: Reino Celestial
	GrifoAstral = c("Grifo Astral", "Legendaria", "pez", rgb(255, 230, 150), rgb(120, 200, 255), 4),
	UnicornioAurora = c("Unicornio Aurora", "Mitica", "pez", rgb(255, 255, 255), rgb(255, 130, 230), 4.4),
	DragonCeleste = c("Dragón Celeste", "Mitica", "anguila", rgb(150, 255, 230), rgb(255, 120, 220), 5),
	-- Mundo 6: Vacío
	QuimeraVacio = c("Quimera del Vacío", "Mitica", "plana", rgb(40, 0, 60), rgb(180, 60, 255), 4.5),
	OjoEterno = c("Ojo Eterno", "Secreta", "medusa", rgb(10, 10, 20), rgb(20, 255, 200), 4.5),
	-- Mundo 7: Origen
	TitanEstelar = c("Titán Estelar", "Secreta", "anguila", rgb(20, 20, 40), rgb(120, 200, 255), 5.5),
	FenixPrimordial = c("Fénix Primordial", "Secreta", "pez", rgb(255, 250, 220), rgb(255, 200, 60), 5),
} :: { [string]: Creature }

----------------------------------------------------------------------
-- Mundos de los portales. Cada tirada empieza en el mundo 1; en cada portal
-- la suerte decide si pasas al siguiente (pass = probabilidad base).
----------------------------------------------------------------------
export type World = {
	name: string,
	color: Color3,
	sky: Color3,
	pass: number,
	spawns: { [string]: number },
}

Config.Worlds = {
	{ name = "Bosque Encantado", color = rgb(90, 200, 110), sky = rgb(30, 70, 45), pass = 1,
		spawns = { ZorroArcano = 60, SetaSaltarina = 35, BuhoLunar = 5 } },
	{ name = "Cueva de Cristal", color = rgb(170, 140, 255), sky = rgb(40, 30, 80), pass = 0.45,
		spawns = { GolemCuarzo = 55, MurcielagoGema = 35, SerpienteCristal = 10 } },
	{ name = "Volcán", color = rgb(255, 100, 30), sky = rgb(70, 20, 10), pass = 0.35,
		spawns = { SalamandraIgnea = 55, ToroMagma = 35, FenixBrasa = 10 } },
	{ name = "Abismo", color = rgb(40, 90, 200), sky = rgb(5, 10, 30), pass = 0.3,
		spawns = { MantaAbisal = 55, KrakenSombrio = 40, LeviatanNegro = 5 } },
	{ name = "Reino Celestial", color = rgb(255, 225, 120), sky = rgb(120, 160, 230), pass = 0.22,
		spawns = { GrifoAstral = 55, UnicornioAurora = 37, DragonCeleste = 8 } },
	{ name = "Vacío", color = rgb(180, 60, 255), sky = rgb(8, 0, 15), pass = 0.15,
		spawns = { QuimeraVacio = 80, OjoEterno = 20 } },
	{ name = "Origen", color = rgb(255, 255, 255), sky = rgb(255, 240, 200), pass = 0.08,
		spawns = { TitanEstelar = 55, FenixPrimordial = 45 } },
} :: { World }

Config.MaxPass = 0.9 -- ningún portal se pasa seguro

----------------------------------------------------------------------
-- Maná: cada tirada cuesta 1. Se carga solo (también AFK).
----------------------------------------------------------------------
Config.Mana = {
	start = 10,
	chargeTime = 8, -- segundos por punto
	timePerLevel = 0.6,
	minChargeTime = 2.5,
	baseMax = 20,
	maxPerLevel = 10,
}

----------------------------------------------------------------------
-- Racha: tirar seguido sube la suerte (premia jugar activo)
----------------------------------------------------------------------
Config.Streak = {
	multipliers = { 1, 1.25, 1.5, 2, 3 }, -- índice = nivel + 1
	rollsPerLevel = 5, -- tiradas seguidas para subir un nivel
	timeout = 20, -- segundos sin tirar antes de perderla
}

----------------------------------------------------------------------
-- Ruleta
----------------------------------------------------------------------
Config.Roulette = {
	chargeTime = 15 * 60,
	activeMultiplier = 2,
	maxSpins = 3,
	segments = {
		{ label = "Común", kind = "rarity", value = "Comun", weight = 30 },
		{ label = "500 💰", kind = "coins", value = 500, weight = 20 },
		{ label = "Rara", kind = "rarity", value = "Rara", weight = 22 },
		{ label = "MÍTICA", kind = "rarity", value = "Mitica", weight = 0.8 },
		{ label = "Común", kind = "rarity", value = "Comun", weight = 15 },
		{ label = "Épica", kind = "rarity", value = "Epica", weight = 9 },
		{ label = "5.000 💰", kind = "coins", value = 5000, weight = 4 },
		{ label = "Legendaria", kind = "rarity", value = "Legendaria", weight = 2.2 },
	},
}

----------------------------------------------------------------------
-- Tienda de mejoras
----------------------------------------------------------------------
export type Upgrade = {
	name: string,
	description: string,
	maxLevel: number,
	baseCost: number,
	growth: number,
}

Config.Upgrades = {
	wand = { name = "Varita", description = "+20 % de suerte en los portales", maxLevel = 20, baseCost = 100, growth = 1.75 },
	mana = { name = "Pozo de maná", description = "Más maná y se carga más rápido", maxLevel = 10, baseCost = 250, growth = 2.0 },
	sanctuary = { name = "Torre", description = "+2 pedestales que generan dinero", maxLevel = 10, baseCost = 300, growth = 2.0 },
} :: { [string]: Upgrade }

Config.UpgradeOrder = { "wand", "mana", "sanctuary" }

Config.Sanctuary = {
	baseSlots = 3,
	perLevel = 2,
	maxInventory = 150,
}

Config.SellSeconds = 30

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
function Config.upgradeCost(key: string, level: number): number
	local u = Config.Upgrades[key]
	return math.floor(u.baseCost * u.growth ^ level)
end

function Config.creatureIncome(id: string, shiny: boolean?): number
	local c = Config.Creatures[id]
	local base = Config.Rarities[c.rarity].income
	return if shiny then base * Config.ShinyMultiplier else base
end

function Config.streakMultiplier(level: number): number
	local m = Config.Streak.multipliers
	return m[math.clamp(level + 1, 1, #m)]
end

function Config.wandLuck(level: number): number
	return 1 + level * 0.2
end

function Config.manaMax(level: number): number
	return Config.Mana.baseMax + level * Config.Mana.maxPerLevel
end

function Config.manaChargeTime(level: number): number
	return math.max(Config.Mana.minChargeTime, Config.Mana.chargeTime - level * Config.Mana.timePerLevel)
end

-- Probabilidad de pasar el portal hacia el mundo i con una suerte dada
function Config.passChance(i: number, luck: number): number
	return math.min(Config.MaxPass, Config.Worlds[i].pass * luck)
end

function Config.worldOf(id: string): number
	for i, w in Config.Worlds do
		if w.spawns[id] then
			return i
		end
	end
	return 1
end

function Config.formatNumber(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", ""))
end

return Config
