--!strict
-- El Grimorio: mientras lees ganas maná (también AFK). Además van apareciendo BURBUJAS de
-- multiplicador (x1.5, x2, x3, x5): si las tocas, el maná por segundo se multiplica (se
-- acumulan hasta un tope) y, si dejas de tocarlas, el multiplicador vuelve poco a poco a x1.
-- El servidor decide las burbujas: el cliente solo dice cuál ha tocado.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)

local LibraryService = {}

local TICK = 0.25
local rng = Random.new()

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function inRange(player: Player): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local d = root.Position - MapBuilder.BookPosition
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Config.Book.range
end

local function setMult(player: Player, s: { [string]: any }, m: number)
	s.mult = m
	player:SetAttribute("ManaMult", math.floor(m * 100 + 0.5) / 100)
end

local function setReading(player: Player, on: boolean)
	local s = DataService.session(player)
	s.reading = on
	s.bubbles = {}
	s.nextBubble = os.clock() + 1.2
	if not on then
		setMult(player, s, 1)
	end
	player:SetAttribute("Reading", on)
end

local function onRead(player: Player, start: any)
	if start == true then
		if not inRange(player) then
			return { ok = false, msg = "Acércate al GRIMORIO para leer" }
		end
		setReading(player, true)
	else
		setReading(player, false)
	end
	return { ok = true }
end

local function pickBubble(): number
	local total = 0
	for _, b in Config.Book.bubbles do
		total += b.weight
	end
	local r = rng:NextNumber() * total
	for _, b in Config.Book.bubbles do
		r -= b.weight
		if r <= 0 then
			return b.mult
		end
	end
	return Config.Book.bubbles[1].mult
end

local function onPop(player: Player, id: any)
	local s = DataService.session(player)
	if not s.reading or typeof(id) ~= "string" or not s.bubbles then
		return { ok = false }
	end
	local b = s.bubbles[id]
	if not b or os.clock() > b.expires + 0.3 then
		return { ok = false }
	end
	s.bubbles[id] = nil
	local m = math.min(Config.Book.maxMult, (s.mult or 1) * b.mult)
	setMult(player, s, m)
	s.holdUntil = os.clock() + Config.Book.holdSeconds
	return { ok = true, mult = m, capped = m >= Config.Book.maxMult }
end

function LibraryService.init()
	Remotes.func("Read").OnServerInvoke = onRead
	Remotes.func("Pop").OnServerInvoke = onPop
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			setReading(p, false)
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local s = DataService.session(player)
				local data = DataService.get(player)
				if s.reading and data then
					if inRange(player) then
						-- el multiplicador cae hacia x1 cuando pasa el tiempo de mantener
						local m = s.mult or 1
						if m > 1 and now > (s.holdUntil or 0) then
							m = math.max(1, 1 + (m - 1) * (1 - Config.Book.decayPerSecond * TICK))
							if m < 1.02 then
								m = 1
							end
							setMult(player, s, m)
						end
						data.mana += Config.manaRate(data.upgrades.book) * m * TICK
						player:SetAttribute("Mana", data.mana)
						-- nueva burbuja
						if now >= (s.nextBubble or 0) then
							local ev = Config.Book.bubbleEvery
							s.nextBubble = now + rng:NextNumber(ev[1], ev[2])
							local id = HttpService:GenerateGUID(false)
							local mult = pickBubble()
							s.bubbles[id] = { mult = mult, expires = now + Config.Book.bubbleLife }
							Remotes.event("Bubble"):FireClient(player, { id = id, mult = mult, life = Config.Book.bubbleLife })
						end
						for id, b in s.bubbles do
							if now > b.expires + 1 then
								s.bubbles[id] = nil
							end
						end
					else
						setReading(player, false)
					end
				end
			end
		end
	end)
end

return LibraryService
