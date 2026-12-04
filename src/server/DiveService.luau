--!strict
-- Inmersiones en el abismo: criaturas, capturas, oxígeno y racha.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local DiveService = {}

local A = Config.Abyss
local CAPTURE_COOLDOWN = 0.12
local RESPAWN_DELAY = 4

type Spawned = { id: string, zone: number, pos: Vector3, model: Model }

local spawned: { [number]: Spawned } = {}
local nextSpawnId = 1
local folder: Folder

local function randomPosInZone(zoneIndex: number): Vector3
	local z = Config.Zones[zoneIndex]
	local m = A.halfWidth - 6
	local depth = z.top + 5 + math.random() * (z.bottom - z.top - 10)
	return Vector3.new((math.random() * 2 - 1) * m, -depth, (math.random() * 2 - 1) * m)
end

local function spawnCreature(zoneIndex: number)
	local id = Luck.creatureFromZone(zoneIndex)
	local pos = randomPosInZone(zoneIndex)
	local model = CreatureModel.build(id, false, 1)
	local sid = nextSpawnId
	nextSpawnId += 1
	model.Name = tostring(sid)
	model:SetAttribute("CreatureId", id)
	model:SetAttribute("SpawnId", sid)
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	model.Parent = folder
	spawned[sid] = { id = id, zone = zoneIndex, pos = pos, model = model }
end

local function isInShaft(pos: Vector3): boolean
	return math.abs(pos.X) < A.halfWidth and math.abs(pos.Z) < A.halfWidth and pos.Y < -3
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Comprueba si el personaje está sentado en una campana
local function isSeatedInBell(player: Player): boolean
	return DataService.session(player).inBell == true
end

function DiveService.grantCreature(player: Player, id: string, shiny: boolean, source: string)
	local entry = DataService.addCreature(player, id, shiny)
	local rarity = Config.Creatures[id].rarity
	Remotes.event("Reveal"):FireClient(player, { id = id, shiny = shiny, source = source, stored = entry ~= nil })
	if Config.Rarities[rarity].order >= 5 then
		Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = id, shiny = shiny })
	end
	DataService.push(player)
end

local function onCapture(player: Player, spawnId: any)
	if typeof(spawnId) ~= "number" then
		return
	end
	local s = DataService.session(player)
	if not s.diving then
		return
	end
	local now = os.clock()
	if s.lastCapture and now - s.lastCapture < CAPTURE_COOLDOWN then
		return
	end
	local entry = spawned[spawnId]
	local root = rootOf(player)
	if not entry or not root then
		return
	end
	if (root.Position - entry.pos).Magnitude > A.serverCaptureRadius then
		return
	end
	s.lastCapture = now
	spawned[spawnId] = nil
	entry.model:Destroy()

	local luck = DataService.multiplier(player)
	local shiny = Luck.shiny(luck)
	s.catches = (s.catches or 0) + 1
	DiveService.grantCreature(player, entry.id, shiny, "dive")

	task.delay(RESPAWN_DELAY, spawnCreature, entry.zone)
end

local function oxygenFor(player: Player): number
	local data = DataService.get(player)
	local lvl = if data then data.upgrades.oxygen else 0
	return Config.Oxygen.base + lvl * Config.Oxygen.perLevel
end

local function startDive(player: Player)
	local s = DataService.session(player)
	s.diving = true
	s.oxygenMax = oxygenFor(player)
	s.oxygen = s.oxygenMax
	s.maxDepth = 0
	s.catches = 0
	player:SetAttribute("Diving", true)
	player:SetAttribute("OxygenMax", s.oxygenMax)
	player:SetAttribute("Oxygen", s.oxygen)
end

local function surface(player: Player)
	local root = rootOf(player)
	if root then
		local char = player.Character :: Model
		local spot = Vector3.new((math.random() - 0.5) * 30, 4, -A.halfWidth - 25)
		char:PivotTo(CFrame.lookAt(spot, Vector3.new(0, 4, 0)))
		root.AssemblyLinearVelocity = Vector3.zero
	end
end

local function endDive(player: Player, teleport: boolean)
	local s = DataService.session(player)
	if not s.diving then
		return
	end
	s.diving = false
	player:SetAttribute("Diving", false)

	local counted = (s.maxDepth or 0) >= Config.Streak.minDepth
	if counted then
		s.streak = math.min((s.streak or 0) + 1, #Config.Streak.multipliers - 1)
		s.streakExpires = workspace:GetServerTimeNow() + Config.Streak.timeout
	end
	if teleport then
		surface(player)
	end
	Remotes.event("DiveEnded"):FireClient(player, {
		depth = math.floor(s.maxDepth or 0),
		catches = s.catches or 0,
		streak = s.streak or 0,
		counted = counted,
	})
	DataService.push(player)
end

function DiveService.resetStreak(player: Player)
	local s = DataService.session(player)
	s.streak = 0
	s.streakExpires = nil
end

local TICK = 0.2
local function tick()
	local nowServer = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local s = DataService.session(player)
		local root = rootOf(player)
		local inShaft = root ~= nil and isInShaft((root :: BasePart).Position) and not isSeatedInBell(player)

		if inShaft and not s.diving then
			startDive(player)
		end

		if s.diving then
			if not root then
				endDive(player, false)
			else
				local depth = -(root :: BasePart).Position.Y
				s.maxDepth = math.max(s.maxDepth or 0, depth)
				s.oxygen -= TICK
				player:SetAttribute("Oxygen", math.max(s.oxygen, 0))
				if s.oxygen <= 0 then
					endDive(player, true)
				elseif not inShaft then
					endDive(player, false)
				end
			end
		end

		-- Caducidad de la racha
		if (s.streak or 0) > 0 and s.streakExpires and nowServer > s.streakExpires and not s.diving then
			DiveService.resetStreak(player)
			DataService.push(player)
		end
	end
end

function DiveService.isActive(player: Player): boolean
	local s = DataService.session(player)
	return s.diving == true or (s.streak or 0) > 0
end

function DiveService.init()
	folder = Instance.new("Folder")
	folder.Name = "AbyssCreatures"
	folder.Parent = workspace

	for zi in Config.Zones do
		for _ = 1, A.creaturesPerZone do
			spawnCreature(zi)
		end
		task.wait()
	end

	Remotes.event("Capture").OnServerEvent:Connect(onCapture)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.Died:Connect(function()
				endDive(player, false)
			end)
		end)
	end)

	task.spawn(function()
		while true do
			task.wait(TICK)
			tick()
		end
	end)
end

return DiveService
