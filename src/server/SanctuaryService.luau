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
		local pad = plot:FindFirstChild("CollectPad")
		local cg = pad and pad:FindFirstChild("CollectGui")
		if cg then
			((cg :: any).Amount :: TextLabel).Text = "$0"
		end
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
		-- sitio en la hierba: un círculo fino (vacío = verde claro, ocupado = color de la rareza)
		local rarity = if c then Config.Rarities[Config.Creatures[c.id].rarity] else nil
		local spotPart = Instance.new("Part")
		spotPart.Name = "Spot" .. i
		spotPart.Anchored = true
		spotPart.CanCollide = false
		spotPart.Shape = Enum.PartType.Cylinder
		spotPart.Size = Vector3.new(0.2, 7, 7)
		spotPart.CFrame = base * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90))
		spotPart.Material = if rarity then Enum.Material.Neon else Enum.Material.SmoothPlastic
		spotPart.Color = if rarity then rarity.color else Color3.fromHex("9fd88a")
		spotPart.Transparency = if rarity then 0.55 else 0.4
		spotPart.Parent = display
		if c and rarity then
			local model = CreatureModel.build(c.id, c.shiny, 1.15)
			-- miran hacia la entrada del recinto
			model:PivotTo(base * CFrame.new(0, 0.5, 0))
			model:SetAttribute("Display", true)
			model.Parent = display
			-- cartel flotante: nombre, rareza y dinero por segundo
			local _, ext = model:GetBoundingBox()
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(160, 58)
			bb.StudsOffsetWorldSpace = Vector3.new(0, ext.Y + 0.5, 0)
			bb.MaxDistance = 70
			bb.Adornee = spotPart
			local function line(name: string, text: string, color: Color3, y: number, h: number)
				local l = Instance.new("TextLabel")
				l.Name = name
				l.Size = UDim2.fromScale(1, h)
				l.Position = UDim2.fromScale(0, y)
				l.BackgroundTransparency = 1
				l.TextScaled = true
				l.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
				l.TextColor3 = color
				l.Text = text
				local st = Instance.new("UIStroke")
				st.Thickness = 2
				st.Parent = l
				l.Parent = bb
			end
			line("Name", (if c.shiny then "✨ " else "") .. Config.Creatures[c.id].name, Color3.new(1, 1, 1), 0, 0.4)
			line("Rarity", rarity.name, rarity.color, 0.4, 0.28)
			line("Income", "$" .. Config.formatNumber(Config.creatureIncome(c.id, c.shiny)) .. "/s", Color3.fromHex("8cff6a"), 0.68, 0.32)
			bb.Parent = spotPart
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

	-- Plataformas de cobro: el dueño las pisa y se lleva lo acumulado
	local lastCollect: { [Player]: number } = {}
	for _, plot in plots do
		local pad = plot:FindFirstChild("CollectPad") :: BasePart?
		if pad then
			pad.Touched:Connect(function(hit)
				local owner = owners[plot]
				if not owner or not owner.Character or not hit:IsDescendantOf(owner.Character) then
					return
				end
				local now = os.clock()
				if lastCollect[owner] and now - lastCollect[owner] < 0.5 then
					return
				end
				lastCollect[owner] = now
				local data = DataService.get(owner)
				if not data or (data.stored or 0) < 1 then
					return
				end
				local amount = math.floor(data.stored)
				data.coins += amount
				data.stored -= amount
				DataService.push(owner)
				Remotes.event("Collected"):FireClient(owner, amount)
			end)
		end
	end

	-- Bucle de economía (1 s)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local income = DataService.income(data)
					-- el dinero se acumula en la plataforma de cobro del recinto
					data.stored = (data.stored or 0) + income
					player:SetAttribute("Coins", data.coins)
					player:SetAttribute("Income", income)
					player:SetAttribute("Stored", data.stored)
					local plot = playerPlot[player]
					local pad = plot and plot:FindFirstChild("CollectPad")
					local cg = pad and pad:FindFirstChild("CollectGui")
					if cg then
						((cg :: any).Amount :: TextLabel).Text = "$" .. Config.formatNumber(data.stored)
					end
					SanctuaryService.refreshDisplay(player)
					SanctuaryService.refreshEggs(player)
				end
			end
		end
	end)
end

return SanctuaryService
