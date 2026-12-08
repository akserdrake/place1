--!strict
-- Conjurar en el portal comunitario. Tu MANÁ (fuerza) y tu suerte deciden hasta qué mundo
-- llegas; de ese mundo sale un HUEVO que va a una de tus incubadoras. La criatura se decide
-- aquí (servidor) pero no se revela hasta que el huevo eclosiona.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local PortalService = {}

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
	return root ~= nil and Config.inCastZone(root.Position)
end

-- Medidor de fuerza: el servidor apunta cuándo empieza la barra; al conjurar calcula dónde
-- estaba con SU hora de llegada (menos el ping), así no se puede trucar fácilmente.
local function onCharge(player: Player)
	local s = DataService.session(player)
	s.chargeT0 = workspace:GetServerTimeNow()
	-- los demás jugadores ven la animación a través de estos atributos
	local data = DataService.get(player)
	local char = player.Character
	if char and data and nearPortal(player) then
		char:SetAttribute("CastWand", data.wand)
		char:SetAttribute("CastStart", s.chargeT0)
	end
	return { t0 = s.chargeT0, period = Config.PowerMeter.period }
end

local wheelRng = Random.new()

local function meterValue(player: Player): number
	local s = DataService.session(player)
	local t0 = s.chargeT0
	s.chargeT0 = nil
	if not t0 then
		return 0
	end
	local t = workspace:GetServerTimeNow() - math.clamp(player:GetNetworkPing(), 0, 0.3)
	if t - t0 > 30 then
		return 0
	end
	local phase = ((t - t0) / Config.PowerMeter.period) % 1
	return 1 - math.abs(2 * phase - 1) -- 0 abajo, 1 arriba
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
		return { ok = false, msg = "Ponte detrás de la línea de lanzamiento" }
	end
	local inBag = 0
	for _, e in data.eggs do
		if not e.placed then
			inBag += 1
		end
	end
	if inBag >= Config.EggBag then
		return { ok = false, msg = "¡Mochila de huevos llena! Coloca alguno en tu recinto" }
	end

	-- la fuerza del medidor multiplica la suerte (premia parar arriba del todo)
	local power = meterValue(player)
	local meterLuck = 1 + (Config.PowerMeter.maxLuck - 1) * power ^ 3
	local boost = if os.time() < (data.luckUntil or 0) then 2 else 1
	local luck = Config.wandLuck(data.wand) * meterLuck * boost
	local depth = PortalService.rollDepth(data.mana, luck)
	local id = Luck.creatureFromWorld(depth, luck)
	local egg = {
		uid = DataService.newUid(data),
		world = depth,
		readyAt = nil, -- empieza a contar cuando lo colocas en un nido
		placed = false,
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
	-- premio extra rarísimo: una tirada de ruleta (probabilidad fija, no mira la suerte ni el maná)
	local wonSpin = wheelRng:NextNumber() < Config.Wheel.chancePerConjure
	if wonSpin then
		data.spins += 1
	end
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
	if player.Character then
		player.Character:SetAttribute("CastFire", workspace:GetServerTimeNow())
	end
	if onEggAdded then
		onEggAdded(player)
	end
	local rarity = Config.Creatures[id].rarity
	return { ok = true, depth = depth, record = record, chances = chances, rarity = rarity, shiny = egg.shiny, odds = odds, size = egg.size, mut = egg.mut, uid = egg.uid, power = power, perfect = power >= Config.PowerMeter.perfect, wheel = wonSpin }
end

function PortalService.setEggCallback(fn: (Player) -> ())
	onEggAdded = fn
end

function PortalService.init()
	Remotes.func("Conjure").OnServerInvoke = onConjure
	Remotes.func("Charge").OnServerInvoke = onCharge
end

return PortalService
