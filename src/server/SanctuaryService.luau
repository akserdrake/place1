--!strict
-- Recintos: asigna uno a cada jugador, muestra sus huevos en las incubadoras y sus mejores
-- criaturas en los pedestales, genera dinero y gestiona eclosión, tienda y venta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local DataService = require(script.Parent.DataService)
local MapBuilder = require(script.Parent.MapBuilder)

local SanctuaryService = {}

local plots: { Model } = {}
local owners: { [Model]: Player } = {}
local playerPlot: { [Player]: Model } = {}
local lastDisplayKey: { [Player]: string } = {}
local lastEggKey: { [Player]: string } = {}

local LOCKED = Color3.fromHex("3a3550")
local OPEN = Color3.fromHex("00e5ff")
local READY = Color3.fromHex("8cff00")

local function setOwnerLabel(plot: Model, text: string)
	local sign = plot:FindFirstChild("Sign")
	if sign then
		((sign :: any).OwnerGui.Owner :: TextLabel).Text = text
	end
end

function SanctuaryService.plotOf(player: Player): Model?
	return playerPlot[player]
end

local function assignPlot(player: Player)
	for _, plot in plots do
		if not owners[plot] then
			owners[plot] = player
			playerPlot[player] = plot
			setOwnerLabel(plot, player.DisplayName)
			player:SetAttribute("PlotIndex", plot:GetAttribute("Index"))
			local function toPlot(character: Model)
				local spawnPoint = plot:FindFirstChild("SpawnPoint") :: BasePart?
				if spawnPoint then
					task.spawn(function()
						character:WaitForChild("HumanoidRootPart", 5)
						task.wait(0.15)
						character:PivotTo(spawnPoint.CFrame + Vector3.new(0, 3, 0))
					end)
				end
			end
			player.CharacterAdded:Connect(toPlot)
			if player.Character then
				toPlot(player.Character)
			end
			return
		end
	end
end

local function releasePlot(player: Player)
	local plot = playerPlot[player]
	if plot then
		owners[plot] = nil
		playerPlot[player] = nil
		setOwnerLabel(plot, "Recinto libre");
		(plot :: any).Display:ClearAllChildren()
		for _, inc in (plot :: any).Incubators:GetChildren() do
			local egg = inc:FindFirstChild("Egg")
			if egg then
				egg:Destroy()
			end
			(inc :: any).Ring.Color = LOCKED
		end
	end
	lastDisplayKey[player] = nil
	lastEggKey[player] = nil
end

-- Pedestales con las criaturas que más dinero dan
function SanctuaryService.refreshDisplay(player: Player)
	local plot = playerPlot[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local shown = DataService.displayed(data)
	local slots = Config.pedestalSlots(data.upgrades.pedestal)
	local parts = {}
	for _, c in shown do
		table.insert(parts, c.id .. (if c.shiny then "*" else ""))
	end
	local key = slots .. ":" .. table.concat(parts, ",")
	if lastDisplayKey[player] == key then
		return
	end
	lastDisplayKey[player] = key

	local display = (plot :: any).Display :: Folder
	display:ClearAllChildren()
	local floor = plot.PrimaryPart :: BasePart
	for i = 1, math.min(slots, #MapBuilder.PedestalSpots) do
		local spot = MapBuilder.PedestalSpots[i]
		local c = shown[i]
		local base = floor.CFrame * CFrame.new(spot.X, 0.5, spot.Z)
		local ped = Instance.new("Part")
		ped.Name = "Pedestal" .. i
		ped.Anchored = true
		ped.Size = Vector3.new(7, 2, 7)
		ped.CFrame = base * CFrame.new(0, 1, 0)
		ped.Material = Enum.Material.SmoothPlastic
		ped.TopSurface = Enum.SurfaceType.Smooth
		ped.Color = if c then Config.Rarities[Config.Creatures[c.id].rarity].color else Color3.fromHex("a8a4c8")
		ped.Parent = display
		local rim = Instance.new("Part")
		rim.Name = "Rim"
		rim.Anchored = true
		rim.CanCollide = false
		rim.Size = Vector3.new(7.6, 0.6, 7.6)
		rim.CFrame = base * CFrame.new(0, 0.3, 0)
		rim.Color = Color3.fromHex("6e6a94")
		rim.Material = Enum.Material.SmoothPlastic
		rim.Parent = display
		if c then
			local model = CreatureModel.build(c.id, c.shiny, 0.8)
			-- miran hacia la entrada del recinto
			model:PivotTo(base * CFrame.new(0, 2, 0))
			model:SetAttribute("Display", true)
			model.Parent = display
		end
	end
end

-- Huevos en las incubadoras (ordenados por el que antes eclosiona)
function SanctuaryService.refreshEggs(player: Player)
	local plot = playerPlot[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local slots = Config.incubatorSlots(data.upgrades.incubator)
	local eggs = table.clone(data.eggs)
	table.sort(eggs, function(a, b)
		return a.uid < b.uid
	end)
	local parts = {}
	for _, e in eggs do
		table.insert(parts, tostring(e.uid))
	end
	local key = slots .. ":" .. table.concat(parts, ",")
	if lastEggKey[player] == key then
		return
	end
	lastEggKey[player] = key

	for _, inc in (plot :: any).Incubators:GetChildren() do
		local i = inc:GetAttribute("Index") :: number
		local old = inc:FindFirstChild("Egg")
		if old then
			old:Destroy()
		end
		inc:SetAttribute("EggUid", nil)
		inc:SetAttribute("ReadyAt", nil)
		local ring = (inc :: any).Ring :: BasePart
		ring.Color = if i <= slots then OPEN else LOCKED
		local e = eggs[i]
		if e and i <= slots then
			local egg = EggModel.build(e.world, 1)
			egg.Name = "Egg"
			egg:PivotTo((inc.PrimaryPart :: BasePart).CFrame * CFrame.Angles(0, 0, math.rad(-90)) * CFrame.new(0, 0.6, 0))
			egg.Parent = inc
			inc:SetAttribute("EggUid", e.uid)
			inc:SetAttribute("ReadyAt", e.readyAt)
			inc:SetAttribute("World", e.world)
		end
	end
end

local function onHatch(player: Player, uid: any)
	local data = DataService.get(player)
	if not data or typeof(uid) ~= "number" then
		return { ok = false }
	end
	local index
	for i, e in data.eggs do
		if e.uid == uid then
			index = i
		end
	end
	if not index then
		return { ok = false }
	end
	local egg = data.eggs[index]
	if os.time() < egg.readyAt then
		return { ok = false, msg = "Todavía se está incubando" }
	end
	table.remove(data.eggs, index)
	local isNew = not data.discovered[egg.id]
	data.discovered[egg.id] = true
	data.totalHatched += 1
	local stored = #data.creatures < Config.MaxInventory
	if stored then
		table.insert(data.creatures, { uid = DataService.newUid(data), id = egg.id, shiny = egg.shiny })
	else
		data.coins += Config.creatureIncome(egg.id, egg.shiny) * Config.SellSeconds
	end
	if Config.Rarities[Config.Creatures[egg.id].rarity].order >= 5 then
		task.delay(3, function()
			Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = egg.id, shiny = egg.shiny })
		end)
	end
	DataService.push(player)
	SanctuaryService.refreshEggs(player)
	SanctuaryService.refreshDisplay(player)
	return { ok = true, id = egg.id, shiny = egg.shiny, world = egg.world, new = isNew, stored = stored, odds = (egg :: any).odds }
end

local function onBuy(player: Player, key: any)
	local data = DataService.get(player)
	if not data or typeof(key) ~= "string" or not Config.Upgrades[key] then
		return { ok = false, msg = "Mejora no válida" }
	end
	local lvl = data.upgrades[key]
	if lvl >= Config.Upgrades[key].maxLevel then
		return { ok = false, msg = "Nivel máximo" }
	end
	local cost = Config.upgradeCost(key, lvl)
	if data.coins < cost then
		return { ok = false, msg = "No tienes suficiente dinero" }
	end
	data.coins -= cost
	data.upgrades[key] = lvl + 1
	DataService.push(player)
	SanctuaryService.refreshDisplay(player)
	SanctuaryService.refreshEggs(player)
	return { ok = true }
end

local function onSell(player: Player, uid: any)
	local data = DataService.get(player)
	if not data or typeof(uid) ~= "number" then
		return { ok = false }
	end
	local c, i = DataService.findCreature(data, uid)
	if not c or not i then
		return { ok = false }
	end
	table.remove(data.creatures, i)
	local value = Config.creatureIncome(c.id, c.shiny) * Config.SellSeconds
	data.coins += value
	DataService.push(player)
	SanctuaryService.refreshDisplay(player)
	return { ok = true, value = value }
end

function SanctuaryService.init(builtPlots: { Model })
	plots = builtPlots
	Players.PlayerAdded:Connect(assignPlot)
	for _, p in Players:GetPlayers() do
		assignPlot(p)
	end
	Players.PlayerRemoving:Connect(releasePlot)

	Remotes.func("Hatch").OnServerInvoke = onHatch
	Remotes.func("Buy").OnServerInvoke = onBuy
	Remotes.func("Sell").OnServerInvoke = onSell

	-- Bucle de economía (1 s)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local income = DataService.income(data)
					data.coins += income
					player:SetAttribute("Coins", data.coins)
					player:SetAttribute("Income", income)
					SanctuaryService.refreshDisplay(player)
					SanctuaryService.refreshEggs(player)
				end
			end
		end
	end)
end

return SanctuaryService
