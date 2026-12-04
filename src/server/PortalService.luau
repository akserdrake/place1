--!strict
-- Conjurar: la tirada principal. Cuesta 1 de maná y viaja por los portales:
-- en cada portal la suerte decide si pasas al mundo siguiente. La criatura sale
-- del mundo donde te quedas. Toda la aleatoriedad ocurre aquí, en el servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local PortalService = {}

-- Tiempo mínimo entre tiradas (lo que tarda el viaje en el cliente)
local BASE_COOLDOWN = 1.2
local PER_WORLD = 0.45

local function updateStreak(player: Player)
	local s = DataService.session(player)
	local now = os.clock()
	if s.lastRoll and now - s.lastRoll <= Config.Streak.timeout then
		s.rollCount = (s.rollCount or 0) + 1
	else
		s.rollCount = 1
	end
	s.lastRoll = now
	local maxLevel = #Config.Streak.multipliers - 1
	s.streak = math.min(maxLevel, (s.rollCount - 1) // Config.Streak.rollsPerLevel)
	s.streakExpires = workspace:GetServerTimeNow() + Config.Streak.timeout
end

-- Devuelve hasta qué mundo llega una tirada con la suerte dada
function PortalService.rollDepth(luck: number): number
	local depth = 1
	for i = 2, #Config.Worlds do
		if Luck.chance(Config.passChance(i, luck)) then
			depth = i
		else
			break
		end
	end
	return depth
end

local function onConjure(player: Player)
	local data = DataService.get(player)
	if not data then
		return { ok = false }
	end
	local s = DataService.session(player)
	local now = os.clock()
	if s.nextRollAt and now < s.nextRollAt then
		return { ok = false, busy = true }
	end
	if data.mana < 1 then
		return { ok = false, msg = "¡Sin maná! Espera a que se cargue" }
	end
	data.mana -= 1

	updateStreak(player)
	local luck = Config.wandLuck(data.upgrades.wand) * DataService.multiplier(player)
	local depth = PortalService.rollDepth(luck)
	local id = Luck.creatureFromWorld(depth, luck)
	local shiny = Luck.shiny(luck)
	local isNew = not data.discovered[id]
	local entry = DataService.addCreature(player, id, shiny)

	local record = depth > data.bestWorld
	if record then
		data.bestWorld = depth
	end
	s.nextRollAt = now + BASE_COOLDOWN + (depth - 1) * PER_WORLD

	if Config.Rarities[Config.Creatures[id].rarity].order >= 5 then
		-- Se anuncia cuando el viaje ya ha terminado en el cliente
		task.delay(BASE_COOLDOWN + depth * PER_WORLD, function()
			Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = id, shiny = shiny })
		end)
	end
	DataService.push(player)
	return {
		ok = true,
		depth = depth,
		id = id,
		shiny = shiny,
		stored = entry ~= nil,
		record = record,
		new = isNew,
	}
end

function PortalService.init()
	Remotes.func("Conjure").OnServerInvoke = onConjure
end

return PortalService
