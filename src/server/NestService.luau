--!strict
-- Nido: junta dos criaturas y, al cabo de un tiempo, sale un huevo que puede mutar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local NestService = {}

local function nestTime(level: number): number
	return math.max(Config.Nest.minTime, Config.Nest.baseTime - level * Config.Nest.perLevel)
end

local function findRecipe(a: string, b: string): string?
	for _, r in Config.Recipes do
		if (r.a == a and r.b == b) or (r.a == b and r.b == a) then
			return r.result
		end
	end
	return nil
end

local function order(id: string): number
	return Config.Rarities[Config.Creatures[id].rarity].order
end

-- Calcula el resultado de la cría
local function breed(a: string, b: string, shinyParent: boolean, luck: number): (string, boolean, boolean)
	local recipe = findRecipe(a, b)
	if recipe and Luck.chance(math.min(Config.Nest.recipeChance * luck, 0.9)) then
		return recipe, Luck.shiny(luck, 2), true
	end

	local base = if Luck.chance(0.5) then math.max(order(a), order(b)) else math.min(order(a), order(b))
	local steps = 0
	if Luck.chance(Config.Nest.mutateUp2Chance * luck) then
		steps = 2
	elseif Luck.chance(Config.Nest.mutateUpChance * luck) then
		steps = 1
	end
	local target = math.min(base + steps, 5) -- las secretas solo por receta
	local rarityKey = Config.RarityOrder[target]

	local id: string
	if steps == 0 then
		-- Sin mutación: se parece a uno de los padres de esa rareza
		local options = {}
		for _, p in { a, b } do
			if order(p) == target then
				table.insert(options, p)
			end
		end
		id = if #options > 0 then Luck.pick(options) else Luck.creatureOfRarity(rarityKey)
	else
		id = Luck.creatureOfRarity(rarityKey)
	end

	local shinyBonus = if shinyParent then 6 else 2
	return id, Luck.shiny(luck, shinyBonus), false
end

local function onStart(player: Player, uidA: any, uidB: any)
	local data = DataService.get(player)
	if not data or typeof(uidA) ~= "number" or typeof(uidB) ~= "number" or uidA == uidB then
		return { ok = false, msg = "Elige dos criaturas distintas" }
	end
	if data.nest.readyAt then
		return { ok = false, msg = "El nido ya está ocupado" }
	end
	local ca = DataService.findCreature(data, uidA)
	local cb = DataService.findCreature(data, uidB)
	if not ca or not cb then
		return { ok = false, msg = "Criatura no encontrada" }
	end
	data.nest = { a = uidA, b = uidB, readyAt = workspace:GetServerTimeNow() + nestTime(data.upgrades.nest) }
	DataService.push(player)
	return { ok = true }
end

local function onHatch(player: Player)
	local data = DataService.get(player)
	if not data or not data.nest.readyAt then
		return { ok = false, msg = "No hay huevo" }
	end
	if workspace:GetServerTimeNow() < data.nest.readyAt then
		return { ok = false, msg = "El huevo aún no está listo" }
	end
	local ca = DataService.findCreature(data, data.nest.a :: number)
	local cb = DataService.findCreature(data, data.nest.b :: number)
	data.nest = {}
	if not ca or not cb then
		DataService.push(player)
		return { ok = false, msg = "Faltan los padres" }
	end

	local luck = DataService.multiplier(player)
	local id, shiny, secret = breed(ca.id, cb.id, ca.shiny or cb.shiny, luck)
	local entry = DataService.addCreature(player, id, shiny)
	if Config.Rarities[Config.Creatures[id].rarity].order >= 5 then
		Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = id, shiny = shiny })
	end
	DataService.push(player)
	return { ok = true, id = id, shiny = shiny, secret = secret, stored = entry ~= nil }
end

function NestService.init()
	Remotes.func("NestStart").OnServerInvoke = onStart
	Remotes.func("NestHatch").OnServerInvoke = onHatch
end

return NestService
