--!strict
-- Configuración central del juego: rarezas, criaturas, zonas, recetas y mejoras.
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
-- Criaturas
-- shape: pez | medusa | plana | anguila  (ver CreatureModel)
----------------------------------------------------------------------
export type Creature = {
	name: string,
	rarity: string,
	shape: string,
	color: Color3,
	accent: Color3,
	size: number,
	secret: boolean?,
}

Config.Creatures = {
	-- Zona 1
	Burbujin = { name = "Burbujín", rarity = "Comun", shape = "pez", color = Color3.fromRGB(120, 200, 255), accent = Color3.fromRGB(255, 255, 255), size = 2 },
	Medusin = { name = "Medusín", rarity = "Comun", shape = "medusa", color = Color3.fromRGB(255, 160, 220), accent = Color3.fromRGB(255, 220, 240), size = 2 },
	PulpitoAzul = { name = "Pulpito Azul", rarity = "Rara", shape = "medusa", color = Color3.fromRGB(40, 90, 255), accent = Color3.fromRGB(120, 220, 255), size = 2.4 },
	-- Zona 2
	CangrejoCoral = { name = "Cangrejo Coral", rarity = "Rara", shape = "plana", color = Color3.fromRGB(255, 110, 80), accent = Color3.fromRGB(255, 200, 120), size = 2.6 },
	AnguilaVoltio = { name = "Anguila Voltio", rarity = "Epica", shape = "anguila", color = Color3.fromRGB(255, 240, 60), accent = Color3.fromRGB(120, 255, 255), size = 3 },
	RayaSombra = { name = "Raya Sombra", rarity = "Epica", shape = "plana", color = Color3.fromRGB(60, 30, 90), accent = Color3.fromRGB(200, 80, 255), size = 3.2 },
	-- Zona 3
	CalamarAbisal = { name = "Calamar Abisal", rarity = "Epica", shape = "medusa", color = Color3.fromRGB(150, 20, 40), accent = Color3.fromRGB(255, 120, 120), size = 3.2 },
	ReyLinterna = { name = "Rey Linterna", rarity = "Legendaria", shape = "pez", color = Color3.fromRGB(30, 30, 50), accent = Color3.fromRGB(255, 220, 80), size = 3.8 },
	LeviatanCristal = { name = "Leviatán de Cristal", rarity = "Mitica", shape = "anguila", color = Color3.fromRGB(180, 255, 255), accent = Color3.fromRGB(255, 255, 255), size = 5 },
	-- Secretas (solo por cría)
	FenixMarino = { name = "Fénix Marino", rarity = "Secreta", shape = "pez", color = Color3.fromRGB(255, 90, 20), accent = Color3.fromRGB(255, 240, 120), size = 4.5, secret = true },
	DragonCoral = { name = "Dragón de Coral", rarity = "Secreta", shape = "anguila", color = Color3.fromRGB(255, 70, 140), accent = Color3.fromRGB(120, 255, 180), size = 5, secret = true },
	KrakenEstelar = { name = "Kraken Estelar", rarity = "Secreta", shape = "medusa", color = Color3.fromRGB(30, 20, 80), accent = Color3.fromRGB(150, 200, 255), size = 5, secret = true },
} :: { [string]: Creature }

----------------------------------------------------------------------
-- Abismo y zonas
----------------------------------------------------------------------
Config.Abyss = {
	center = Vector3.new(0, 0, 0),
	halfWidth = 45, -- el pozo mide 90x90 studs
	depth = 600, -- fondo en Y = -600
	fallSpeed = 22, -- velocidad máxima de caída dentro del pozo (studs/s)
	captureRadius = 9, -- distancia a la que el cliente pide capturar
	serverCaptureRadius = 16, -- tolerancia del servidor (lag)
	creaturesPerZone = 28,
}

export type Zone = {
	name: string,
	top: number, -- profundidad positiva (studs bajo la superficie)
	bottom: number,
	color: Color3,
	spawns: { [string]: number }, -- id de criatura -> peso
}

Config.Zones = {
	{
		name = "Arrecife Brillante",
		top = 15,
		bottom = 200,
		color = Color3.fromRGB(40, 170, 220),
		spawns = { Burbujin = 55, Medusin = 35, PulpitoAzul = 10 },
	},
	{
		name = "Cueva Coral",
		top = 200,
		bottom = 400,
		color = Color3.fromRGB(120, 60, 200),
		spawns = { Medusin = 20, PulpitoAzul = 30, CangrejoCoral = 30, AnguilaVoltio = 12, RayaSombra = 8 },
	},
	{
		name = "Fosa Abisal",
		top = 400,
		bottom = 590,
		color = Color3.fromRGB(150, 20, 60),
		spawns = { CangrejoCoral = 30, AnguilaVoltio = 20, RayaSombra = 20, CalamarAbisal = 20, ReyLinterna = 8, LeviatanCristal = 2 },
	},
} :: { Zone }

----------------------------------------------------------------------
-- Oxígeno
----------------------------------------------------------------------
Config.Oxygen = {
	base = 14, -- segundos
	perLevel = 4,
}

----------------------------------------------------------------------
-- Racha de buceo (premia jugar activo)
----------------------------------------------------------------------
Config.Streak = {
	multipliers = { 1, 1.25, 1.5, 2, 3 }, -- índice = nivel de racha + 1
	minDepth = 40, -- hay que bajar al menos esto para que cuente
	timeout = 180, -- segundos sin bucear antes de perder la racha
}

----------------------------------------------------------------------
-- Campana AFK
----------------------------------------------------------------------
Config.Bell = {
	cycle = 30, -- segundos por bajada
	catchChance = 0.6, -- probabilidad de atrapar algo por bajada
	zones = { 1, 2 }, -- zonas que alcanza
	count = 4,
}

----------------------------------------------------------------------
-- Nido (cría)
----------------------------------------------------------------------
Config.Nest = {
	baseTime = 60, -- segundos
	perLevel = 8,
	minTime = 15,
	mutateUpChance = 0.22, -- sube una rareza
	mutateUp2Chance = 0.04, -- sube dos rarezas
	recipeChance = 0.30, -- si la pareja es una receta secreta
}

-- Recetas secretas: pareja (sin orden) -> criatura secreta
Config.Recipes = {
	{ a = "ReyLinterna", b = "AnguilaVoltio", result = "FenixMarino" },
	{ a = "CangrejoCoral", b = "CalamarAbisal", result = "DragonCoral" },
	{ a = "LeviatanCristal", b = "RayaSombra", result = "KrakenEstelar" },
}

----------------------------------------------------------------------
-- Ruleta
----------------------------------------------------------------------
Config.Roulette = {
	chargeTime = 15 * 60, -- segundos para una tirada gratis
	activeMultiplier = 2, -- carga el doble de rápido buceando / con racha
	maxSpins = 3,
	-- El orden importa: el Mítico está entre premios normales para el "casi".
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
	oxygen = { name = "Oxígeno", description = "+4 s de oxígeno por nivel", maxLevel = 12, baseCost = 150, growth = 1.8 },
	sanctuary = { name = "Santuario", description = "+2 huecos que generan dinero", maxLevel = 10, baseCost = 300, growth = 2.0 },
	nest = { name = "Nido", description = "Crías 8 s más rápidas", maxLevel = 6, baseCost = 500, growth = 2.2 },
} :: { [string]: Upgrade }

Config.UpgradeOrder = { "oxygen", "sanctuary", "nest" }

Config.Sanctuary = {
	baseSlots = 3,
	perLevel = 2,
	maxInventory = 150,
}

Config.SellSeconds = 30 -- vender = ingresos de 30 s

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

function Config.zoneForDepth(depth: number): number?
	for i, z in Config.Zones do
		if depth >= z.top and depth < z.bottom then
			return i
		end
	end
	return nil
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
