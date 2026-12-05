--!strict
-- Tiradas de suerte. Toda la aleatoriedad del juego ocurre en el servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Luck = {}

local rng = Random.new()

function Luck.chance(p: number): boolean
	return rng:NextNumber() < p
end

function Luck.pick<T>(list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- weights: clave -> peso. Devuelve la clave elegida.
function Luck.weighted(weights: { [string]: number }): string
	local total = 0
	for _, w in weights do
		total += w
	end
	local r = rng:NextNumber() * total
	for k, w in weights do
		r -= w
		if r <= 0 then
			return k
		end
	end
	local last
	for k in weights do
		last = k
	end
	return last
end

-- Aplica un multiplicador de suerte a los pesos según la rareza de cada criatura
function Luck.boostCreatureWeights(spawns: { [string]: number }, luck: number): { [string]: number }
	local out = {}
	for id, w in spawns do
		local order = Config.Rarities[Config.Creatures[id].rarity].order
		out[id] = w * (1 + (luck - 1) * (order - 1))
	end
	return out
end

-- Criatura de un mundo de los portales (con suerte opcional)
function Luck.creatureFromWorld(worldIndex: number, luck: number?): string
	local world = Config.Worlds[worldIndex]
	local weights = if luck and luck > 1 then Luck.boostCreatureWeights(world.spawns, luck) else world.spawns
	return Luck.weighted(weights)
end

-- Criatura aleatoria (no secreta) de una rareza dada
function Luck.creatureOfRarity(rarity: string): string
	local options = {}
	for id, c in Config.Creatures do
		if c.rarity == rarity and c.rarity ~= "Secreta" then
			table.insert(options, id)
		end
	end
	return Luck.pick(options)
end

-- Tamaño y mutación: se prueba de la más rara a la más común
local function rollVariant(list: { Config.Variant }, luck: number): (string, number)
	for i = #list, 2, -1 do
		local p = math.min(0.6, list[i].chance * luck)
		if Luck.chance(p) then
			return list[i].key, p
		end
	end
	local miss = 1
	for i = 2, #list do
		miss *= 1 - math.min(0.6, list[i].chance * luck)
	end
	return list[1].key, miss
end

function Luck.size(luck: number): (string, number)
	return rollVariant(Config.Sizes, luck)
end

function Luck.mutation(luck: number): (string, number)
	return rollVariant(Config.Mutations, luck)
end

function Luck.enchant(luck: number): (string, number)
	return rollVariant(Config.Enchants, luck)
end

function Luck.shiny(luck: number, bonus: number?): boolean
	return Luck.chance(Config.ShinyBaseChance * luck * (bonus or 1))
end

return Luck
