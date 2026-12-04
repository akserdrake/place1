--!strict
-- Configuración central del juego: rarezas, criaturas, capas del cielo, recetas y mejoras.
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
	secret: boolean?,
}

Config.Creatures = {
	GorrionChispa = { name = "Gorrión Chispa", rarity = "Comun", shape = "pez", color = Color3.fromRGB(240, 170, 90), accent = Color3.fromRGB(255, 240, 200), size = 2 },
	AbejorroPelusa = { name = "Abejorro Pelusa", rarity = "Comun", shape = "medusa", color = Color3.fromRGB(255, 210, 60), accent = Color3.fromRGB(60, 40, 20), size = 2 },
	ColibriZafiro = { name = "Colibrí Zafiro", rarity = "Rara", shape = "pez", color = Color3.fromRGB(40, 90, 255), accent = Color3.fromRGB(120, 255, 200), size = 2.2 },
	OvejaNube = { name = "Oveja Nube", rarity = "Rara", shape = "medusa", color = Color3.fromRGB(245, 245, 255), accent = Color3.fromRGB(180, 200, 255), size = 2.6 },
	MantaCeleste = { name = "Manta Celeste", rarity = "Epica", shape = "plana", color = Color3.fromRGB(120, 200, 255), accent = Color3.fromRGB(255, 255, 255), size = 3.2 },
	SerpienteRayo = { name = "Serpiente Rayo", rarity = "Epica", shape = "anguila", color = Color3.fromRGB(255, 240, 60), accent = Color3.fromRGB(120, 220, 255), size = 3 },
	HalconTormenta = { name = "Halcón Tormenta", rarity = "Legendaria", shape = "pez", color = Color3.fromRGB(60, 60, 90), accent = Color3.fromRGB(150, 220, 255), size = 3.6 },
	BallenaAurora = { name = "Ballena Aurora", rarity = "Legendaria", shape = "plana", color = Color3.fromRGB(80, 255, 170), accent = Color3.fromRGB(200, 120, 255), size = 4.5 },
	DragonBoreal = { name = "Dragón Boreal", rarity = "Mitica", shape = "anguila", color = Color3.fromRGB(150, 255, 230), accent = Color3.fromRGB(255, 120, 220), size = 5 },
	MedusaEstelar = { name = "Medusa Estelar", rarity = "Mitica", shape = "medusa", color = Color3.fromRGB(40, 20, 90), accent = Color3.fromRGB(255, 230, 120), size = 4.5 },
	-- Secretas (solo por cría)
	FenixSolar = { name = "Fénix Solar", rarity = "Secreta", shape = "pez", color = Color3.fromRGB(255, 90, 20), accent = Color3.fromRGB(255, 240, 120), size = 4.5, secret = true },
	QuimeraNebulosa = { name = "Quimera Nebulosa", rarity = "Secreta", shape = "plana", color = Color3.fromRGB(180, 60, 255), accent = Color3.fromRGB(255, 150, 220), size = 4.5, secret = true },
	TitanEstelar = { name = "Titán Estelar", rarity = "Secreta", shape = "anguila", color = Color3.fromRGB(20, 20, 40), accent = Color3.fromRGB(120, 200, 255), size = 5.5, secret = true },
} :: { [string]: Creature }

----------------------------------------------------------------------
-- Capas del cielo (alturas en studs sobre el suelo)
----------------------------------------------------------------------
export type Layer = {
	name: string,
	bottom: number,
	top: number,
	color: Color3,
	spawns: { [string]: number }, -- id de criatura -> peso
	creatures: number,
	rings: number,
	clouds: number,
	hazards: number,
}

Config.Layers = {
	{
		name = "Prado",
		bottom = 25,
		top = 250,
		color = Color3.fromRGB(120, 220, 120),
		spawns = { GorrionChispa = 55, AbejorroPelusa = 35, ColibriZafiro = 10 },
		creatures = 40, rings = 8, clouds = 4, hazards = 0,
	},
	{
		name = "Nubes",
		bottom = 250,
		top = 650,
		color = Color3.fromRGB(200, 230, 255),
		spawns = { AbejorroPelusa = 15, ColibriZafiro = 30, OvejaNube = 35, MantaCeleste = 15, SerpienteRayo = 5 },
		creatures = 45, rings = 10, clouds = 8, hazards = 0,
	},
	{
		name = "Tormenta",
		bottom = 650,
		top = 1150,
		color = Color3.fromRGB(120, 100, 200),
		spawns = { OvejaNube = 20, MantaCeleste = 30, SerpienteRayo = 35, HalconTormenta = 15 },
		creatures = 45, rings = 10, clouds = 5, hazards = 8,
	},
	{
		name = "Aurora",
		bottom = 1150,
		top = 1750,
		color = Color3.fromRGB(80, 255, 170),
		spawns = { SerpienteRayo = 25, HalconTormenta = 35, BallenaAurora = 30, DragonBoreal = 10 },
		creatures = 40, rings = 10, clouds = 4, hazards = 6,
	},
	{
		name = "Espacio",
		bottom = 1750,
		top = 2600,
		color = Color3.fromRGB(150, 100, 255),
		spawns = { HalconTormenta = 25, BallenaAurora = 35, DragonBoreal = 25, MedusaEstelar = 15 },
		creatures = 40, rings = 10, clouds = 0, hazards = 10,
	},
} :: { Layer }

----------------------------------------------------------------------
-- Lanzamiento y vuelo
----------------------------------------------------------------------
Config.Launch = {
	padPosition = Vector3.new(0, 0, 0),
	padRadius = 12,
	columnRadius = 60, -- radio de la zona de vuelo sobre el cañón
	gravity = 55, -- gravedad durante el vuelo (más suave que la normal)
	baseSpeed = 115, -- velocidad vertical inicial
	speedPerLevel = 14, -- por nivel de cañón
	perfectBonus = 1.15, -- soltar con la barra casi llena
	steerSpeed = 45, -- velocidad lateral
	ringBoost = 85, -- impulso de un anillo
	comboBoost = 8, -- impulso extra por cada anillo seguido
	cloudBounce = 95, -- rebote de nube
	hazardSlow = -25, -- velocidad vertical tras chocar con un obstáculo
	fallGrace = 2.5, -- segundos cayendo sin rebotar antes de volver al suelo
	captureRadius = 12,
	serverCaptureRadius = 24,
	goldenChance = 0.35, -- probabilidad de que una capa tenga anillo dorado activo
	goldenRespawn = 60,
}

----------------------------------------------------------------------
-- Energía (se carga estando AFK; potencia los lanzamientos)
----------------------------------------------------------------------
Config.Energy = {
	chargeTime = 120, -- segundos por unidad
	timePerLevel = 10, -- el generador carga más rápido
	minChargeTime = 45,
	baseMax = 3,
	maxPerLevel = 1,
	launchMultiplier = 1.5, -- un lanzamiento potenciado sale un 50 % más rápido
}

----------------------------------------------------------------------
-- Racha (premia jugar activo)
----------------------------------------------------------------------
Config.Streak = {
	multipliers = { 1, 1.25, 1.5, 2, 3 }, -- índice = nivel de racha + 1
	minHeight = 150, -- hay que subir al menos esto para que cuente
	timeout = 180, -- segundos sin lanzarse antes de perder la racha
}

----------------------------------------------------------------------
-- Nido (cría)
----------------------------------------------------------------------
Config.Nest = {
	baseTime = 60,
	perLevel = 8,
	minTime = 15,
	mutateUpChance = 0.22,
	mutateUp2Chance = 0.04,
	recipeChance = 0.30,
}

Config.Recipes = {
	{ a = "HalconTormenta", b = "SerpienteRayo", result = "FenixSolar" },
	{ a = "OvejaNube", b = "MantaCeleste", result = "QuimeraNebulosa" },
	{ a = "DragonBoreal", b = "BallenaAurora", result = "TitanEstelar" },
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
	cannon = { name = "Cañón", description = "Lanzamientos más potentes", maxLevel = 15, baseCost = 150, growth = 1.7 },
	generator = { name = "Generador", description = "Más energía y carga más rápida", maxLevel = 8, baseCost = 400, growth = 2.0 },
	sanctuary = { name = "Santuario", description = "+2 huecos que generan dinero", maxLevel = 10, baseCost = 300, growth = 2.0 },
	nest = { name = "Nido", description = "Crías 8 s más rápidas", maxLevel = 6, baseCost = 500, growth = 2.2 },
} :: { [string]: Upgrade }

Config.UpgradeOrder = { "cannon", "generator", "sanctuary", "nest" }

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

function Config.layerForHeight(h: number): number?
	for i, l in Config.Layers do
		if h >= l.bottom and h < l.top then
			return i
		end
	end
	return nil
end

function Config.energyMax(level: number): number
	return Config.Energy.baseMax + level * Config.Energy.maxPerLevel
end

function Config.energyChargeTime(level: number): number
	return math.max(Config.Energy.minChargeTime, Config.Energy.chargeTime - level * Config.Energy.timePerLevel)
end

function Config.launchSpeed(cannonLevel: number, power: number, boosted: boolean): number
	local L = Config.Launch
	local v = (L.baseSpeed + cannonLevel * L.speedPerLevel) * power
	if power >= 0.95 then
		v *= L.perfectBonus
	end
	if boosted then
		v *= Config.Energy.launchMultiplier
	end
	return v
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
