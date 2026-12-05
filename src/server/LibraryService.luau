--!strict
-- El Grimorio: mientras lees ganas maná (también AFK). Canalizar (pulsar mientras lees)
-- da maná extra: jugar activo rinde más que estar AFK.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)

local LibraryService = {}

local TICK = 0.25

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

local function setReading(player: Player, on: boolean)
	local s = DataService.session(player)
	s.reading = on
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

local function onChannel(player: Player)
	local s = DataService.session(player)
	local data = DataService.get(player)
	if not s.reading or not data then
		return
	end
	-- límite de canalizaciones por segundo (anti autoclicker excesivo)
	local sec = math.floor(os.clock())
	if s.channelSec ~= sec then
		s.channelSec = sec
		s.channelCount = 0
	end
	if s.channelCount >= Config.Book.channelPerSecond then
		return
	end
	s.channelCount += 1
	data.mana += Config.manaRate(data.upgrades.book) * Config.Book.channelBonus
	player:SetAttribute("Mana", data.mana)
end

function LibraryService.init()
	Remotes.func("Read").OnServerInvoke = onRead
	Remotes.event("Channel").OnServerEvent:Connect(onChannel)
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(function()
			setReading(p, false)
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			for _, player in Players:GetPlayers() do
				local s = DataService.session(player)
				local data = DataService.get(player)
				if s.reading and data then
					if inRange(player) then
						data.mana += Config.manaRate(data.upgrades.book) * TICK
						player:SetAttribute("Mana", data.mana)
					else
						setReading(player, false)
					end
				end
			end
		end
	end)
end

return LibraryService
