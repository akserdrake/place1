--!strict
-- Recintos: asigna uno a cada jugador. Huevos y criaturas se guardan en la BOLSA; tú los
-- colocas: los huevos en los nidos (ahí empieza la cuenta atrás) y las criaturas en el prado
-- (pasean y te dan dinero, que entra directo). Aquí también: abrir huevo, tienda, venta y
-- recompensa por completar un mundo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Luck = require(script.Parent.Luck)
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
			task.spawn(function()
				-- el rincón de lectura con el nivel de este jugador
				for _ = 1, 50 do
					local data = DataService.get(player)
					if data then
						MapBuilder.buildNook(plot, data.upgrades.book)
						MapBuilder.buildSigns(plot, data.upgrades)
						return
					end
					task.wait(0.1)
				end
			end)
			local function toPlot(character: Model)
				local spawnPoint = plot:FindFirstChild("SpawnPoint") :: BasePart?
				if spawnPoint then
					task.spawn(function()
						local hum = character:WaitForChild("Humanoid", 5) :: Humanoid?
						if hum then
							hum.WalkSpeed = Config.WalkSpeed
						end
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
		MapBuilder.buildNook(plot, 0)
		MapBuilder.buildSigns(plot, {})
		setOwnerLabel(plot, "Recinto libre");
		(plot :: any).Display:ClearAllChildren();
		(plot :: any).Eggs:ClearAllChildren()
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
		local tag = Config.variantTag(c.size, c.mut, c.shiny, c.ench)
		local mut = Config.mutation(c.mut)
		label(bb, "Variant", tag, mut.color or Color3.fromHex("ffe14a"), 0, 0.24)
		label(bb, "Name", Config.Creatures[c.id].name, Color3.new(1, 1, 1), 0.24, 0.3)
		label(bb, "Rarity", rarity.name, rarity.color, 0.54, 0.2)
		label(bb, "Income", "$" .. Config.formatNumber(Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench)) .. "/s", Color3.fromHex("8cff6a"), 0.74, 0.26)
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
	local eggs = {}
	for _, e in data.eggs do
		if e.placed and e.readyAt then
			table.insert(eggs, e)
		end
	end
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
		local spot = if e.x and e.z then Vector3.new(e.x, 0, e.z) else MapBuilder.EggSpots[((i - 1) % #MapBuilder.EggSpots) + 1]
		local scale = 1.2 * math.sqrt(Config.size(e.size).scale or 1)
		local egg = EggModel.build(e.world, scale, e.mut)
		egg.Name = "Egg" .. e.uid
		egg:PivotTo(floor.CFrame * CFrame.new(spot.X, 1, spot.Z) * CFrame.Angles(0, math.rad(i * 37), 0))
		egg:SetAttribute("EggUid", e.uid)
		egg:SetAttribute("ReadyAt", e.readyAt)
		egg:SetAttribute("World", e.world)
		egg:SetAttribute("Size", e.size)
		egg:SetAttribute("Mut", e.mut)
		egg:SetAttribute("Shiny", e.shiny)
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
	if not egg.placed or not egg.readyAt or os.time() < egg.readyAt then
		return { ok = false, msg = "Todavía no está listo" }
	end
	table.remove(data.eggs, index)
	local isNew = not data.discovered[egg.id]
	data.discovered[egg.id] = true
	data.totalHatched += 1
	-- ENCANTAMIENTO: se sortea ahora, al abrirlo (la suerte de tu varita ayuda)
	local ench, enchP = Luck.enchant(Config.wandLuck(data.wand))
	local odds = (egg.odds or 1) * enchP
	local stored = #data.creatures < Config.MaxInventory
	if stored then
		-- va a la bolsa: la colocas tú en el prado
		table.insert(data.creatures, { uid = DataService.newUid(data), id = egg.id, shiny = egg.shiny, size = egg.size, mut = egg.mut, ench = ench, placed = false })
	else
		data.coins += Config.creatureIncome(egg.id, egg.shiny, egg.size, egg.mut, ench) * Config.SellSeconds
	end
	if Config.Rarities[Config.Creatures[egg.id].rarity].order >= 5 or Config.totalMult(egg.size, egg.mut, ench, egg.shiny) >= 50 then
		task.delay(6, function()
			Remotes.event("Announce"):FireAllClients({ player = player.DisplayName, id = egg.id, shiny = egg.shiny, size = egg.size, mut = egg.mut, ench = ench })
		end)
	end
	-- ¿mundo completado? (todas sus criaturas descubiertas)
	local reward
	for wi, w in Config.Worlds do
		if not data.claimed[tostring(wi)] then
			local all = true
			for id in w.spawns do
				if not data.discovered[id] then
					all = false
				end
			end
			if all then
				data.claimed[tostring(wi)] = true
				local coins = Config.WorldReward.coins[wi] or 0
				data.coins += coins
				reward = { world = wi, coins = coins, bonus = DataService.worldBonus(data) }
			end
		end
	end
	DataService.push(player)
	SanctuaryService.refreshEggs(player)
	if reward then
		task.delay(8, function()
			Remotes.event("Reward"):FireClient(player, reward)
		end)
	end
	return {
		ok = true, id = egg.id, shiny = egg.shiny, world = egg.world, new = isNew, stored = stored,
		odds = odds, size = egg.size, mut = egg.mut, ench = ench, enchOdds = enchP,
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
	local plot = playerPlot[player]
	if plot then
		if key == "book" and MapBuilder.nookTier(lvl + 1) ~= MapBuilder.nookTier(lvl) then
			MapBuilder.buildNook(plot, lvl + 1)
		end
		MapBuilder.buildSign(plot, key, lvl + 1)
	end
	DataService.push(player)
	SanctuaryService.refreshDisplay(player)
	SanctuaryService.refreshEggs(player)
	return { ok = true }
end

-- Colocar desde la bolsa: huevo -> nido libre (empieza la cuenta atrás); criatura -> prado
local function onPlace(player: Player, kind: any, uid: any, pos: any)
	local data = DataService.get(player)
	if not data or typeof(uid) ~= "number" then
		return { ok = false }
	end
	if kind == "egg" then
		if DataService.placedEggs(data) >= Config.incubatorSlots(data.upgrades.incubator) then
			return { ok = false, msg = "Ya tienes el máximo de huevos: abre alguno o mejora \"Huevos\"" }
		end
		-- hay que ir a ponerlo: dentro de tu recinto, cerca de ti y sin pisar otro huevo
		local plot = playerPlot[player]
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not plot or not root or typeof(pos) ~= "Vector3" then
			return { ok = false }
		end
		local floor = plot.PrimaryPart :: BasePart
		local lp = floor.CFrame:PointToObjectSpace(pos)
		local lr = floor.CFrame:PointToObjectSpace(root.Position)
		local hx, hz = floor.Size.X / 2 - 4, floor.Size.Z / 2 - 4
		if math.abs(lp.X) > hx or math.abs(lp.Z) > hz then
			return { ok = false, msg = "Ponlo dentro de tu recinto" }
		end
		if math.abs(lr.X) > floor.Size.X / 2 + 2 or math.abs(lr.Z) > floor.Size.Z / 2 + 2 then
			return { ok = false, msg = "Entra en tu recinto para colocarlo" }
		end
		if (Vector3.new(pos.X, root.Position.Y, pos.Z) - root.Position).Magnitude > 30 then
			return { ok = false, msg = "Acércate más al sitio" }
		end
		for _, e in data.eggs do
			if e.placed and e.x and e.z and (Vector2.new(e.x, e.z) - Vector2.new(lp.X, lp.Z)).Magnitude < 5 then
				return { ok = false, msg = "Demasiado cerca de otro huevo" }
			end
		end
		local nook = plot:FindFirstChild("ReadingNook")
		if nook and (nook:GetPivot().Position - pos).Magnitude < 9 then
			return { ok = false, msg = "No lo pongas encima del rincón de lectura" }
		end
		for _, m in plot:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Upgrade") and (m:GetPivot().Position - pos) * Vector3.new(1, 0, 1) ~= Vector3.zero and ((m:GetPivot().Position - pos) * Vector3.new(1, 0, 1)).Magnitude < 7 then
				return { ok = false, msg = "Muy pegado a un cartel" }
			end
		end
		for _, e in data.eggs do
			if e.uid == uid and not e.placed then
				e.x, e.z = lp.X, lp.Z
				e.placed = true
				e.readyAt = os.time() + math.ceil(Config.hatchTime(e.world, data.upgrades.warmth))
				DataService.push(player)
				SanctuaryService.refreshEggs(player)
				return { ok = true }
			end
		end
	elseif kind == "creature" then
		if #DataService.displayed(data) >= Config.pedestalSlots(data.upgrades.pedestal) then
			return { ok = false, msg = "Prado lleno: guarda alguna criatura o mejora el prado" }
		end
		local c = DataService.findCreature(data, uid)
		if c and not c.placed then
			c.placed = true
			DataService.push(player)
			SanctuaryService.refreshDisplay(player)
			return { ok = true }
		end
	end
	return { ok = false }
end

local function onUnplace(player: Player, uid: any)
	local data = DataService.get(player)
	if not data or typeof(uid) ~= "number" then
		return { ok = false }
	end
	local c = DataService.findCreature(data, uid)
	if c and c.placed then
		c.placed = false
		DataService.push(player)
		SanctuaryService.refreshDisplay(player)
		return { ok = true }
	end
	return { ok = false }
end

-- Coloca en el prado las que más dinero dan
local function onEquipBest(player: Player)
	local data = DataService.get(player)
	if not data then
		return { ok = false }
	end
	local sorted = table.clone(data.creatures)
	table.sort(sorted, function(a, b)
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut, a.ench) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut, b.ench)
	end)
	local slots = Config.pedestalSlots(data.upgrades.pedestal)
	for i, c in sorted do
		c.placed = i <= slots
	end
	DataService.push(player)
	SanctuaryService.refreshDisplay(player)
	return { ok = true }
end

local function nearStall(player: Player, name: string): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, pos in MapBuilder.Stalls[name] or {} do
		if (root.Position - pos).Magnitude < 30 then
			return true
		end
	end
	return false
end

local function onSell(player: Player, uid: any)
	local data = DataService.get(player)
	if not data or typeof(uid) ~= "number" then
		return { ok = false }
	end
	if not nearStall(player, "Sell") then
		return { ok = false, msg = "Ve a la tienda de VENDER" }
	end
	local c, i = DataService.findCreature(data, uid)
	if not c or not i then
		return { ok = false }
	end
	table.remove(data.creatures, i)
	local value = Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench) * Config.SellSeconds
	data.coins += value
	DataService.push(player)
	SanctuaryService.refreshDisplay(player)
	return { ok = true, value = value }
end

-- Varitas: comprar del catálogo (en la tienda de varitas) y equipar
local function onBuyWand(player: Player, index: any)
	local data = DataService.get(player)
	local w = typeof(index) == "number" and Config.Wands[index]
	if not data or not w then
		return { ok = false }
	end
	if not nearStall(player, "Wand") then
		return { ok = false, msg = "Ve a la tienda de VARITAS" }
	end
	local key = tostring(index)
	if not data.wands[key] then
		if data.coins < w.price then
			return { ok = false, msg = "No tienes suficiente dinero" }
		end
		data.coins -= w.price
		data.wands[key] = true
	end
	data.wand = index :: number
	DataService.push(player)
	return { ok = true }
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
	Remotes.func("Place").OnServerInvoke = onPlace
	Remotes.func("Unplace").OnServerInvoke = onUnplace
	Remotes.func("EquipBest").OnServerInvoke = onEquipBest
	Remotes.func("Wand").OnServerInvoke = onBuyWand

	-- Bucle de economía (1 s)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local income = DataService.income(data)
					-- el dinero entra directo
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
