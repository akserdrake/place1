--!strict
-- La ruleta: el servidor elige el premio y lo entrega; el cliente solo gira hasta ahí.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)
local SanctuaryService = require(script.Parent.SanctuaryService)

local WheelService = {}

local rng = Random.new()
local busy: { [Player]: number } = {}

local function pick(): number
	local total = 0
	for _, p in Config.Wheel.prizes do
		total += p.weight
	end
	local r = rng:NextNumber() * total
	for i, p in Config.Wheel.prizes do
		r -= p.weight
		if r <= 0 then
			return i
		end
	end
	return 1
end

local function bagEggs(data: any): number
	local n = 0
	for _, e in data.eggs do
		if not e.placed then
			n += 1
		end
	end
	return n
end

-- entrega el premio y devuelve el texto de lo que ha tocado
local function give(data: any, key: string): string
	local tier = Config.wheelTier(data.mana)
	local coinMult = (Config.Wheel.coinMult :: any)[key]
	local function coins(mult: number): string
		local c = Config.Wheel.coinBase[tier] * mult
		data.coins += c
		return "$" .. Config.formatNumber(c)
	end
	if coinMult then
		return coins(coinMult)
	elseif key == "luck" then
		data.luckUntil = math.max(os.time(), data.luckUntil or 0) + Config.Wheel.luckSeconds
		return "Suerte x2 durante 10 minutos"
	elseif key == "potion" then
		local m = Config.potionMana(data.mana)
		data.mana += m
		return "+" .. Config.formatNumber(m) .. " de maná"
	elseif key == "pet" then
		if #data.creatures >= Config.MaxInventory then
			return "Mochila llena: " .. coins(4)
		end
		local id = Luck.creatureFromWorld(tier, 1.5)
		table.insert(data.creatures, { uid = DataService.newUid(data), id = id, shiny = Luck.shiny(1), size = (Luck.size(1)), mut = (Luck.mutation(1)), placed = false })
		data.discovered[id] = true
		return Config.Creatures[id].name
	else
		if bagEggs(data) >= Config.EggBag then
			return "Mochila de huevos llena: " .. coins(12)
		end
		local world = math.min(#Config.Worlds, tier + 1)
		local id = Luck.creatureFromWorld(world, 1)
		local size, sizeP = Luck.size(1)
		local mut, mutP = Luck.mutation(1)
		table.insert(data.eggs, { uid = DataService.newUid(data), world = world, placed = false, id = id, shiny = Luck.shiny(1), size = size, mut = mut, odds = sizeP * mutP * 0.03 })
		return "Huevo de " .. Config.Worlds[world].name
	end
end

local function onSpin(player: Player)
	local data = DataService.get(player)
	if not data then
		return { ok = false }
	end
	local now = os.clock()
	if now < (busy[player] or 0) then
		return { ok = false }
	end
	if (data.spins or 0) < 1 then
		return { ok = false, msg = "No tienes tiradas. A veces toca una al conjurar" }
	end
	busy[player] = now + 4.5
	data.spins -= 1
	local index = pick()
	local text = give(data, Config.Wheel.prizes[index].key)
	player:SetAttribute("Mana", data.mana)
	player:SetAttribute("Coins", data.coins)
	-- el cliente enseña el premio cuando la ruleta para
	task.delay(4.2, function()
		if player.Parent then
			DataService.push(player)
			SanctuaryService.refreshEggs(player)
		end
	end)
	return { ok = true, index = index, text = text, spins = data.spins }
end

function WheelService.init()
	Remotes.func("Spin").OnServerInvoke = onSpin
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
end

return WheelService
