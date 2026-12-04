--!strict
-- Ruleta: una tirada gratis cada X minutos (carga el doble de rápido si estás conjurando).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local RouletteService = {}

local R = Config.Roulette

local function pickSegment(luck: number): number
	local weights = {}
	for i, seg in R.segments do
		local w = seg.weight
		if seg.kind == "rarity" then
			local order = Config.Rarities[seg.value :: string].order
			w *= 1 + (luck - 1) * 0.5 * (order - 1)
		end
		weights[tostring(i)] = w
	end
	return tonumber(Luck.weighted(weights)) :: number
end

local function onSpin(player: Player)
	local data = DataService.get(player)
	if not data or data.spins <= 0 then
		return { ok = false, msg = "No te quedan tiradas" }
	end
	data.spins -= 1
	local luck = DataService.multiplier(player) * Config.wandLuck(data.upgrades.wand)
	local index = pickSegment(luck)
	local seg = R.segments[index]
	local result: { [string]: any } = { ok = true, index = index }

	if seg.kind == "coins" then
		data.coins += seg.value :: number
		result.coins = seg.value
	else
		local id = Luck.creatureOfRarity(seg.value :: string)
		local shiny = Luck.shiny(luck, 2)
		local entry = DataService.addCreature(player, id, shiny)
		result.id = id
		result.shiny = shiny
		result.stored = entry ~= nil
		if Config.Rarities[Config.Creatures[id].rarity].order >= 5 then
			Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = id, shiny = shiny })
		end
	end
	DataService.push(player)
	return result
end

-- Llamado cada segundo desde el bucle de economía
function RouletteService.charge(player: Player, dt: number)
	local data = DataService.get(player)
	if not data then
		return
	end
	if data.spins >= R.maxSpins then
		data.rouletteCharge = 0
		return
	end
	local last = DataService.session(player).lastRoll
	local rate = if last and os.clock() - last < 30 then R.activeMultiplier else 1
	data.rouletteCharge += dt * rate
	if data.rouletteCharge >= R.chargeTime then
		data.rouletteCharge -= R.chargeTime
		data.spins += 1
		DataService.push(player)
	end
	player:SetAttribute("RouletteCharge", data.rouletteCharge)
	player:SetAttribute("Spins", data.spins)
	player:SetAttribute("RouletteFast", rate > 1)
end

function RouletteService.init()
	Remotes.func("Spin").OnServerInvoke = onSpin
end

return RouletteService
