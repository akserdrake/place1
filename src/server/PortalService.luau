--!strict
-- Conjurar en el portal comunitario. Tu MANÁ (fuerza) y tu suerte deciden hasta qué mundo
-- llegas; de ese mundo sale un HUEVO que va a una de tus incubadoras. La criatura se decide
-- aquí (servidor) pero no se revela hasta que el huevo eclosiona.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)
local MapBuilder = require(script.Parent.MapBuilder)

local PortalService = {}

local PORTAL_RANGE = 40
local onEggAdded: ((Player) -> ())? = nil

function PortalService.rollDepth(mana: number, luck: number): number
	local depth = 1
	for i = 2, #Config.Worlds do
		if Luck.chance(Config.passChance(i, mana, luck)) then
			depth = i
		else
			break
		end
	end
	return depth
end

local function nearPortal(player: Player): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - MapBuilder.PortalPosition).Magnitude <= PORTAL_RANGE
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
	if not nearPortal(player) then
		return { ok = false, msg = "Acércate al PORTAL para conjurar" }
	end
	if #data.eggs >= Config.incubatorSlots(data.upgrades.incubator) then
		return { ok = false, msg = "¡Incubadoras llenas! Abre tus huevos o compra otra incubadora" }
	end

	local luck = Config.wandLuck(data.upgrades.wand)
	local depth = PortalService.rollDepth(data.mana, luck)
	local id = Luck.creatureFromWorld(depth, luck)
	local egg = {
		uid = DataService.newUid(data),
		world = depth,
		readyAt = os.time() + Config.hatchTime(depth, data.upgrades.warmth),
		id = id,
		shiny = Luck.shiny(luck),
		size = "Normal",
		mut = "Normal",
	}
	local sizeP, mutP
	egg.size, sizeP = Luck.size(luck)
	egg.mut, mutP = Luck.mutation(luck)
	table.insert(data.eggs, egg)
	data.totalConjured += 1
	local record = depth > data.bestWorld
	if record then
		data.bestWorld = depth
	end
	s.nextRollAt = now + Config.ConjureCooldown + (depth - 1) * 0.45
	-- probabilidades de cada portal para mostrarlas en el viaje
	local chances = {}
	for i = 2, #Config.Worlds do
		chances[i] = Config.passChance(i, data.mana, luck)
	end
	-- probabilidad total de este resultado: llegar a ese mundo, quedarse ahí y que salga esa criatura
	local odds = 1
	for i = 2, depth do
		odds *= chances[i]
	end
	if depth < #Config.Worlds then
		odds *= 1 - chances[depth + 1]
	end
	local weights = if luck > 1 then Luck.boostCreatureWeights(Config.Worlds[depth].spawns, luck) else Config.Worlds[depth].spawns
	local total = 0
	for _, w in weights do
		total += w
	end
	odds *= (weights[id] or 0) / math.max(total, 1e-9)
	odds *= sizeP * mutP
	egg.odds = odds
	DataService.push(player)
	if onEggAdded then
		onEggAdded(player)
	end
	local rarity = Config.Creatures[id].rarity
	return { ok = true, depth = depth, record = record, chances = chances, rarity = rarity, shiny = egg.shiny, odds = odds, size = egg.size, mut = egg.mut, uid = egg.uid }
end

function PortalService.setEggCallback(fn: (Player) -> ())
	onEggAdded = fn
end

function PortalService.init()
	Remotes.func("Conjure").OnServerInvoke = onConjure
end

return PortalService
