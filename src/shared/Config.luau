--!strict
-- Configuración central: rarezas, criaturas, mundos, maná (fuerza), huevos y tienda.
-- Todo el balance se ajusta aquí.

local Config = {}
local rgb = Color3.fromRGB

----------------------------------------------------------------------
-- Rarezas
----------------------------------------------------------------------
export type Rarity = { name: string, order: number, color: Color3, income: number }

Config.Rarities = {
	Comun = { name = "Común", order = 1, color = rgb(180, 190, 200), income = 2 },
	Rara = { name = "Rara", order = 2, color = rgb(10, 108, 255), income = 10 },
	Epica = { name = "Épica", order = 3, color = rgb(204, 0, 255), income = 50 },
	Legendaria = { name = "Legendaria", order = 4, color = rgb(255, 196, 0), income = 250 },
	Mitica = { name = "Mítica", order = 5, color = rgb(255, 10, 60), income = 1200 },
	Secreta = { name = "Secreta", order = 6, color = rgb(0, 240, 255), income = 6000 },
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
	{ name = "Bosque Encantado", color = rgb(90, 220, 110), sky = rgb(30, 70, 45), pass = 1, need = 0, hatch = 15,
		egg = { rgb(140, 240, 120), rgb(255, 255, 255) }, spawns = { ZorroArcano = 55, ConejoMusgo = 40, BuhoLunar = 5 } },
	{ name = "Cueva de Cristal", color = rgb(110, 200, 255), sky = rgb(30, 40, 90), pass = 0.55, need = 400, hatch = 40,
		egg = { rgb(110, 220, 255), rgb(180, 100, 255) }, spawns = { AjoloteCristal = 60, BuhoLunar = 30, PinguinoGema = 10 } },
	{ name = "Volcán", color = rgb(255, 100, 30), sky = rgb(70, 20, 10), pass = 0.45, need = 3500, hatch = 90,
		egg = { rgb(255, 90, 30), rgb(255, 220, 60) }, spawns = { PandaBrasa = 55, PinguinoGema = 35, PatoIgneo = 10 } },
	{ name = "Abismo", color = rgb(40, 90, 230), sky = rgb(5, 10, 30), pass = 0.38, need = 30000, hatch = 180,
		egg = { rgb(30, 50, 150), rgb(0, 255, 210) }, spawns = { AjoloteAbisal = 55, PatoIgneo = 38, BuhoSombrio = 7 } },
	{ name = "Reino Celestial", color = rgb(255, 225, 120), sky = rgb(120, 160, 230), pass = 0.32, need = 220000, hatch = 360,
		egg = { rgb(255, 230, 120), rgb(255, 255, 255) }, spawns = { ZorroAstral = 60, ConejoAurora = 32, BuhoSombrio = 8 } },
	{ name = "Vacío", color = rgb(180, 60, 255), sky = rgb(8, 0, 15), pass = 0.26, need = 1500000, hatch = 720,
		egg = { rgb(40, 20, 60), rgb(200, 80, 255) }, spawns = { PandaVacio = 80, PinguinoEterno = 20 } },
	{ name = "Origen", color = rgb(255, 255, 255), sky = rgb(255, 240, 200), pass = 0.2, need = 8000000, hatch = 1500,
		egg = { rgb(255, 255, 255), rgb(255, 60, 220) }, spawns = { PinguinoEterno = 50, PatoPrimordial = 50 } },
} :: { World }

Config.MaxPass = 0.85

----------------------------------------------------------------------
-- Maná = fuerza. Se gana leyendo el Grimorio (también AFK) y canalizando (activo).
----------------------------------------------------------------------
Config.Book = {
	range = 14, -- distancia máxima al atril para seguir leyendo
	perSecond = 1, -- maná por segundo leyendo (nivel 0)
	perLevel = 0.5, -- +50 % por nivel del Grimorio
	-- Multiplicadores: mientras lees aparecen burbujas (x1.25, x1.5, x2, x3); al tocarlas el maná
	-- por segundo se multiplica (se acumulan) hasta un máximo, y poco a poco vuelve a x1.
	bubbleEvery = { 2.2, 3.6 }, -- segundos entre burbujas
	bubbleLife = 3.2, -- segundos que dura una burbuja antes de desaparecer
	bubbles = { { mult = 1.25, weight = 50 }, { mult = 1.5, weight = 30 }, { mult = 2, weight = 14 }, { mult = 3, weight = 6 } },
	maxMult = 15, -- tope del multiplicador
	holdSeconds = 6, -- tiempo que se mantiene el multiplicador tras la última burbuja
	decayPerSecond = 0.35, -- luego cae un 35 % por segundo hacia x1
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
	coins = { 300, 3000, 30000, 300000, 3000000, 30000000, 300000000 },
}

----------------------------------------------------------------------
-- Incubadoras
----------------------------------------------------------------------
Config.Incubators = { base = 2, max = 8 }

----------------------------------------------------------------------
-- Tienda
----------------------------------------------------------------------
export type Upgrade = { name: string, description: string, icon: string, maxLevel: number, baseCost: number, growth: number }

Config.Upgrades = {
	wand = { name = "Varita", description = "+15 % de suerte en los portales", icon = "🪄", maxLevel = 25, baseCost = 250, growth = 2 },
	book = { name = "Rincón de lectura", description = "+50 % de maná al leer · cada 5 niveles cambia de aspecto", icon = "📖", maxLevel = 25, baseCost = 120, growth = 1.85 },
	incubator = { name = "Nido", description = "+1 huevo a la vez en tu recinto", icon = "🥚", maxLevel = 6, baseCost = 600, growth = 3.5 },
	warmth = { name = "Calor mágico", description = "Los huevos eclosionan un 10 % antes", icon = "🔥", maxLevel = 8, baseCost = 900, growth = 2.5 },
	pedestal = { name = "Prado", description = "+2 criaturas sueltas que dan dinero", icon = "🌿", maxLevel = 5, baseCost = 1000, growth = 3 },
} :: { [string]: Upgrade }

Config.UpgradeOrder = { "book", "wand", "incubator", "warmth", "pedestal" }

Config.Pedestals = { base = 4, perLevel = 2 }
Config.MaxInventory = 200
Config.SellSeconds = 30

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
function Config.upgradeCost(key: string, level: number): number
	local u = Config.Upgrades[key]
	return math.floor(u.baseCost * u.growth ^ level)
end

function Config.creatureIncome(id: string, shiny: boolean?, size: string?, mut: string?): number
	local base = Config.Rarities[Config.Creatures[id].rarity].income
	base *= Config.size(size).mult * Config.mutation(mut).mult
	return if shiny then base * Config.ShinyMultiplier else base
end

-- Etiqueta corta de las variantes: "GIGANTE · ORO"
function Config.variantTag(size: string?, mut: string?, shiny: boolean?): string
	local parts = {}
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

function Config.wandLuck(level: number): number
	return 1 + level * 0.15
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
