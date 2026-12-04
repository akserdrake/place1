--!strict
-- Vuelo: lanzamiento desde el cañón, objetos del cielo (criaturas, anillos, nubes,
-- obstáculos), capturas, combos de anillos y racha.
-- La física del vuelo la hace el cliente; el servidor valida y reparte premios.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)

local FlightService = {}

local L = Config.Launch
local CAPTURE_COOLDOWN = 0.08
local RESPAWN_DELAY = 5
local MAX_FLIGHT = 180

type Spawned = { id: string, layer: number, pos: Vector3, model: Model }

local spawned: { [number]: Spawned } = {}
local rings: { [number]: BasePart } = {}
local nextId = 1
local sky: Folder
local creatureFolder: Folder
local ringFolder: Folder

local function newId(): number
	local id = nextId
	nextId += 1
	return id
end

local function randomInLayer(layerIndex: number, margin: number?): Vector3
	local layer = Config.Layers[layerIndex]
	local m = margin or 10
	local r = math.sqrt(math.random()) * (L.columnRadius - m)
	local a = math.random() * math.pi * 2
	local h = layer.bottom + m + math.random() * (layer.top - layer.bottom - m * 2)
	return L.padPosition + Vector3.new(math.cos(a) * r, h, math.sin(a) * r)
end

local function plain(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

----------------------------------------------------------------------
-- Objetos del cielo
----------------------------------------------------------------------
local function spawnCreature(layerIndex: number)
	local id = Luck.creatureFromLayer(layerIndex)
	local pos = randomInLayer(layerIndex)
	local model = CreatureModel.build(id, false, 1.3)
	local sid = newId()
	model.Name = tostring(sid)
	model:SetAttribute("CreatureId", id)
	model:SetAttribute("SpawnId", sid)
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	model.Parent = creatureFolder
	spawned[sid] = { id = id, layer = layerIndex, pos = pos, model = model }
end

local function spawnRing(layerIndex: number, golden: boolean)
	local pos = randomInLayer(layerIndex, 20)
	local rid = newId()
	local size = if golden then 16 else 22
	local ring = plain(
		if golden then "GoldenRing" else "Ring",
		Vector3.new(1, size, size),
		CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		if golden then Color3.fromRGB(255, 215, 60) else Color3.fromRGB(80, 230, 255),
		Enum.Material.Neon,
		ringFolder
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = if golden then 0.15 else 0.45
	ring:SetAttribute("RingId", rid)
	ring:SetAttribute("Golden", golden)
	ring:SetAttribute("Layer", layerIndex)
	ring:SetAttribute("Radius", size / 2)
	if golden then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 215, 60)
		light.Range = 30
		light.Brightness = 3
		light.Parent = ring
	end
	rings[rid] = ring
end

local function buildSky()
	sky = Instance.new("Folder")
	sky.Name = "Sky"
	sky.Parent = workspace
	creatureFolder = Instance.new("Folder")
	creatureFolder.Name = "Creatures"
	creatureFolder.Parent = sky
	ringFolder = Instance.new("Folder")
	ringFolder.Name = "Rings"
	ringFolder.Parent = sky
	local clouds = Instance.new("Folder")
	clouds.Name = "Clouds"
	clouds.Parent = sky
	local hazards = Instance.new("Folder")
	hazards.Name = "Hazards"
	hazards.Parent = sky

	for li, layer in Config.Layers do
		for _ = 1, layer.creatures do
			spawnCreature(li)
		end
		for _ = 1, layer.rings do
			spawnRing(li, false)
		end
		if li >= 2 and math.random() < L.goldenChance then
			spawnRing(li, true)
		end
		for _ = 1, layer.clouds do
			local c = plain("Cloud", Vector3.new(22, 4, 22), CFrame.new(randomInLayer(li, 15)), Color3.fromRGB(250, 250, 255), Enum.Material.SmoothPlastic, clouds)
			c.Transparency = 0.1
			c:SetAttribute("Cloud", true)
		end
		for _ = 1, layer.hazards do
			local h = plain("Hazard", Vector3.new(9, 9, 9), CFrame.new(randomInLayer(li, 12)), if li >= 5 then Color3.fromRGB(140, 70, 40) else Color3.fromRGB(60, 40, 90), Enum.Material.Neon, hazards)
			h.Shape = Enum.PartType.Ball
			h:SetAttribute("Hazard", true)
		end
		task.wait()
	end
end

----------------------------------------------------------------------
-- Utilidades de jugador
----------------------------------------------------------------------
local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

function FlightService.resetStreak(player: Player)
	local s = DataService.session(player)
	s.streak = 0
	s.streakExpires = nil
end

function FlightService.isActive(player: Player): boolean
	local s = DataService.session(player)
	return s.flying == true or (s.streak or 0) > 0
end

function FlightService.grantCreature(player: Player, id: string, shiny: boolean, source: string)
	local entry = DataService.addCreature(player, id, shiny)
	Remotes.event("Reveal"):FireClient(player, { id = id, shiny = shiny, source = source, stored = entry ~= nil })
	if Config.Rarities[Config.Creatures[id].rarity].order >= 5 then
		Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = id, shiny = shiny })
	end
	DataService.push(player)
end

----------------------------------------------------------------------
-- Lanzamiento
----------------------------------------------------------------------
local function onLaunch(player: Player, power: any, useEnergy: any)
	local data = DataService.get(player)
	local s = DataService.session(player)
	local root = rootOf(player)
	if not data or not root or s.flying then
		return { ok = false }
	end
	if typeof(power) ~= "number" or power ~= power then
		return { ok = false }
	end
	local offset = root.Position - L.padPosition
	if Vector2.new(offset.X, offset.Z).Magnitude > L.padRadius + 4 or offset.Y > 10 then
		return { ok = false, msg = "Súbete al cañón" }
	end
	power = math.clamp(power, 0.25, 1)
	local boosted = useEnergy == true and data.energy >= 1
	if boosted then
		data.energy -= 1
	end
	local vy = Config.launchSpeed(data.upgrades.cannon, power, boosted)

	s.flying = true
	s.flightStart = os.clock()
	s.maxHeight = 0
	s.catches = 0
	s.combo = 0
	s.bestCombo = 0
	s.usedRings = {}
	s.ringCoins = 0
	player:SetAttribute("Flying", true)
	DataService.push(player)
	return { ok = true, vy = vy, boosted = boosted, perfect = power >= 0.95 }
end

local function endFlight(player: Player, teleport: boolean)
	local s = DataService.session(player)
	if not s.flying then
		return
	end
	s.flying = false
	player:SetAttribute("Flying", false)
	local data = DataService.get(player)
	local height = math.floor(s.maxHeight or 0)
	local record = false
	if data and height > data.bestHeight then
		data.bestHeight = height
		record = true
	end
	local counted = height >= Config.Streak.minHeight
	if counted then
		s.streak = math.min((s.streak or 0) + 1, #Config.Streak.multipliers - 1)
		s.streakExpires = workspace:GetServerTimeNow() + Config.Streak.timeout
	end
	if teleport then
		local char = player.Character
		local root = rootOf(player)
		if char and root then
			local spot = Vector3.new((math.random() - 0.5) * 24, 4, -40)
			char:PivotTo(CFrame.lookAt(spot, Vector3.new(0, 4, 0)))
			root.AssemblyLinearVelocity = Vector3.zero
		end
	end
	Remotes.event("FlightEnded"):FireClient(player, {
		height = height,
		catches = s.catches or 0,
		bestCombo = s.bestCombo or 0,
		ringCoins = s.ringCoins or 0,
		streak = s.streak or 0,
		counted = counted,
		record = record,
	})
	DataService.push(player)
end

----------------------------------------------------------------------
-- Anillos y capturas
----------------------------------------------------------------------
local function onRing(player: Player, ringId: any)
	local s = DataService.session(player)
	local data = DataService.get(player)
	local root = rootOf(player)
	if not s.flying or not data or not root or typeof(ringId) ~= "number" then
		return
	end
	local ring = rings[ringId]
	if not ring or s.usedRings[ringId] then
		return
	end
	if (root.Position - ring.Position).Magnitude > 40 then
		return
	end
	s.usedRings[ringId] = true
	s.combo += 1
	s.bestCombo = math.max(s.bestCombo, s.combo)
	-- Premio en monedas que crece con el combo y la capa
	local layer = ring:GetAttribute("Layer") :: number
	local reward = math.floor(5 * layer * s.combo * DataService.multiplier(player))
	data.coins += reward
	s.ringCoins += reward

	if ring:GetAttribute("Golden") then
		rings[ringId] = nil
		ring:Destroy()
		task.delay(L.goldenRespawn, function()
			if math.random() < L.goldenChance * 2 then
				spawnRing(layer, true)
			end
		end)
	end
end

local function onCapture(player: Player, spawnId: any)
	if typeof(spawnId) ~= "number" then
		return
	end
	local s = DataService.session(player)
	if not s.flying then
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
	if (root.Position - entry.pos).Magnitude > L.serverCaptureRadius then
		return
	end
	s.lastCapture = now
	spawned[spawnId] = nil
	entry.model:Destroy()
	s.catches += 1

	local luck = DataService.multiplier(player)
	FlightService.grantCreature(player, entry.id, Luck.shiny(luck), "flight")
	task.delay(RESPAWN_DELAY, spawnCreature, entry.layer)
end

----------------------------------------------------------------------
-- Bucle
----------------------------------------------------------------------
local TICK = 0.2
local function tick()
	local nowServer = workspace:GetServerTimeNow()
	for _, player in Players:GetPlayers() do
		local s = DataService.session(player)
		if s.flying then
			local root = rootOf(player)
			if not root then
				endFlight(player, false)
			else
				local h = (root :: BasePart).Position.Y - L.padPosition.Y
				s.maxHeight = math.max(s.maxHeight or 0, h)
				player:SetAttribute("Height", h)
				local elapsed = os.clock() - s.flightStart
				if (elapsed > 1.5 and h < 4) or elapsed > MAX_FLIGHT then
					endFlight(player, true)
				end
			end
		end
		if (s.streak or 0) > 0 and s.streakExpires and nowServer > s.streakExpires and not s.flying then
			FlightService.resetStreak(player)
			DataService.push(player)
		end
	end
end

function FlightService.init()
	buildSky()

	Remotes.func("Launch").OnServerInvoke = onLaunch
	Remotes.event("Capture").OnServerEvent:Connect(onCapture)
	Remotes.event("Ring").OnServerEvent:Connect(onRing)
	Remotes.event("EndFlight").OnServerEvent:Connect(function(player)
		endFlight(player, true)
	end)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.Died:Connect(function()
				endFlight(player, false)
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

return FlightService
