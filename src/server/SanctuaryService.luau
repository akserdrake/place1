--!strict
-- Recintos: asigna uno a cada jugador. Los HUEVOS están en el suelo (en nidos) hasta que se
-- abren; las CRIATURAS que más ganan están sueltas por el prado (el cliente las hace pasear).
-- El dinero se acumula en la plataforma de cobro. Aquí también: abrir huevo, tienda y venta.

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

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")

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

local function setPadAmount(plot: Model, text: string)
	local pad = plot:FindFirstChild("CollectPad")
	local cg = pad and pad:FindFirstChild("CollectGui")
	if cg then
		((cg :: any).Amount :: TextLabel).Text = text
	end
end

local function releasePlot(player: Player)
	local plot = playerPlot[player]
	if plot then
		owners[plot] = nil
		playerPlot[player] = nil
		setOwnerLabel(plot, "Recinto libre");
		(plot :: any).Display:ClearAllChildren();
		(plot :: any).Eggs:ClearAllChildren()
		setPadAmount(plot, "$0")
	end
	lastDisplayKey[player] = nil
	lastEggKey[player] = nil
end

local function label(bb: BillboardGui, name: string, text: string, color: Color3, y: number, h: number)
	local l = Instance.new("TextLabel")
	l.Name = name
	l.Size = UDim2.fromScale(1, h)
	l.Position = UDim2.fromScale(0, y)
	l.BackgroundTransparency = 1
	l.TextScaled = true
	l.FontFace = FONT
	l.TextColor3 = color
	l.Text = text
	local st = Instance.new("UIStroke")
	st.Thickness = 2.4
	st.Parent = l
	l.Parent = bb
end

-- Criaturas sueltas por el prado (las que más ganan)
function SanctuaryService.refreshDisplay(player: Player)
	local plot = playerPlot[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	-- mientras se ve la animación de abrir el huevo, la criatura nueva aún no aparece
	local hold = DataService.session(player).holdDisplay
	if hold and os.clock() < hold then
		return
	end
	local shown = DataService.displayed(data)
	local parts = {}
	for _, c in shown do
		table.insert(parts, tostring(c.uid))
	end
	local key = table.concat(parts, ",")
	if lastDisplayKey[player] == key then
		return
	end
	lastDisplayKey[player] = key

	local display = (plot :: any).Display :: Folder
	display:ClearAllChildren()
	local floor = plot.PrimaryPart :: BasePart
	for i, c in shown do
		local spot = MapBuilder.MeadowSpots[((i - 1) % #MapBuilder.MeadowSpots) + 1]
		local rarity = Config.Rarities[Config.Creatures[c.id].rarity]
		local size = Config.size(c.size)
		local model = CreatureModel.build(c.id, c.shiny, 1.15 * (size.scale or 1), c.mut)
		model:PivotTo(floor.CFrame * CFrame.new(spot.X, 0.5, spot.Z) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
		model:SetAttribute("Display", true)
		model:SetAttribute("Uid", c.uid)
		model.Name = "Creature" .. c.uid
		-- cartel flotante: variantes, nombre, rareza y dinero por segundo
		local _, ext = model:GetBoundingBox()
		local bb = Instance.new("BillboardGui")
		bb.Name = "Tag"
		bb.Size = UDim2.fromOffset(170, 76)
		bb.StudsOffsetWorldSpace = Vector3.new(0, ext.Y + 1, 0)
		bb.MaxDistance = 80
		bb.LightInfluence = 0
		bb.Adornee = model.PrimaryPart
		local tag = Config.variantTag(c.size, c.mut, c.shiny)
		local mut = Config.mutation(c.mut)
		label(bb, "Variant", tag, mut.color or Color3.fromHex("ffe14a"), 0, 0.24)
		label(bb, "Name", Config.Creatures[c.id].name, Color3.new(1, 1, 1), 0.24, 0.3)
		label(bb, "Rarity", rarity.name, rarity.color, 0.54, 0.2)
		label(bb, "Income", "$" .. Config.formatNumber(Config.creatureIncome(c.id, c.shiny, c.size, c.mut)) .. "/s", Color3.fromHex("8cff6a"), 0.74, 0.26)
		bb.Parent = model
		model.Parent = display
	end
end

-- Huevos en el suelo de los nidos (por orden de llegada)
function SanctuaryService.refreshEggs(player: Player)
	local plot = playerPlot[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local eggs = table.clone(data.eggs)
	table.sort(eggs, function(a, b)
		return a.uid < b.uid
	end)
	local parts = {}
	for _, e in eggs do
		table.insert(parts, tostring(e.uid))
	end
	local key = table.concat(parts, ",")
	if lastEggKey[player] == key then
		return
	end
	lastEggKey[player] = key

	local folder = (plot :: any).Eggs :: Folder
	folder:ClearAllChildren()
	local floor = plot.PrimaryPart :: BasePart
	for i, e in eggs do
		local spot = MapBuilder.EggSpots[((i - 1) % #MapBuilder.EggSpots) + 1]
		local scale = 1.2 * math.sqrt(Config.size(e.size).scale or 1)
		local egg = EggModel.build(e.world, scale, e.mut)
		egg.Name = "Egg" .. e.uid
		egg:PivotTo(floor.CFrame * CFrame.new(spot.X, 1, spot.Z) * CFrame.Angles(0, math.rad(i * 37), 0))
		egg:SetAttribute("EggUid", e.uid)
		egg:SetAttribute("ReadyAt", e.readyAt)
		egg:SetAttribute("World", e.world)
		egg.Parent = folder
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
		return { ok = false, msg = "Todavía no está listo" }
	end
	table.remove(data.eggs, index)
	local isNew = not data.discovered[egg.id]
	data.discovered[egg.id] = true
	data.totalHatched += 1
	local stored = #data.creatures < Config.MaxInventory
	if stored then
		table.insert(data.creatures, { uid = DataService.newUid(data), id = egg.id, shiny = egg.shiny, size = egg.size, mut = egg.mut })
	else
		data.coins += Config.creatureIncome(egg.id, egg.shiny, egg.size, egg.mut) * Config.SellSeconds
	end
	if Config.Rarities[Config.Creatures[egg.id].rarity].order >= 5 or Config.mutation(egg.mut).mult >= 30 or Config.size(egg.size).mult >= 25 then
		task.delay(4, function()
			Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = egg.id, shiny = egg.shiny, size = egg.size, mut = egg.mut })
		end)
	end
	DataService.push(player)
	-- el huevo desaparece de inmediato; la criatura aparece en el prado tras la animación
	SanctuaryService.refreshEggs(player)
	DataService.session(player).holdDisplay = os.clock() + 7
	task.delay(7.1, function()
		SanctuaryService.refreshDisplay(player)
	end)
	return {
		ok = true, id = egg.id, shiny = egg.shiny, world = egg.world, new = isNew, stored = stored,
		odds = egg.odds, size = egg.size, mut = egg.mut,
	}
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
	local value = Config.creatureIncome(c.id, c.shiny, c.size, c.mut) * Config.SellSeconds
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
					if plot then
						setPadAmount(plot, "$" .. Config.formatNumber(data.stored))
					end
					SanctuaryService.refreshDisplay(player)
					SanctuaryService.refreshEggs(player)
				end
			end
		end
	end)
end

return SanctuaryService
