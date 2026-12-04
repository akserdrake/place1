--!strict
-- Torre: asigna una a cada jugador, genera dinero pasivo con las mejores criaturas
-- (en pedestales), carga el maná y gestiona la tienda de mejoras y la venta.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local DataService = require(script.Parent.DataService)
local RouletteService = require(script.Parent.RouletteService)

local SanctuaryService = {}

local plots: { Model } = {}
local owners: { [Model]: Player } = {}
local playerPlot: { [Player]: Model } = {}
local lastDisplayKey: { [Player]: string } = {}

local MAX_DISPLAY = 12

local function setOwnerLabel(plot: Model, text: string)
	local label = plot:FindFirstChild("Sign") and (plot :: any).Sign.OwnerGui.Owner :: TextLabel
	if label then
		label.Text = text
	end
end

local function assignPlot(player: Player)
	for _, plot in plots do
		if not owners[plot] then
			owners[plot] = player
			playerPlot[player] = plot
			setOwnerLabel(plot, "Torre de " .. player.DisplayName)
			player:SetAttribute("PlotIndex", tonumber((plot.Name:gsub("Plot", ""))))
			-- Cada vez que aparece, el jugador va a la entrada de su torre
			local function toPlot(character: Model)
				local spawnPoint = plot:FindFirstChild("SpawnPoint") :: BasePart?
				if spawnPoint then
					task.spawn(function()
						character:WaitForChild("HumanoidRootPart", 5)
						task.wait(0.15) -- después de que Roblox lo coloque en el spawn
						character:PivotTo(spawnPoint.CFrame)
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
		setOwnerLabel(plot, "Torre libre")
		local display = plot:FindFirstChild("Display")
		if display then
			display:ClearAllChildren()
		end
	end
	lastDisplayKey[player] = nil
end

-- Muestra las mejores criaturas flotando en la parcela
function SanctuaryService.refreshDisplay(player: Player)
	local plot = playerPlot[player]
	local data = DataService.get(player)
	if not plot or not data then
		return
	end
	local sorted = table.clone(data.creatures)
	table.sort(sorted, function(a, b)
		return Config.creatureIncome(a.id, a.shiny) > Config.creatureIncome(b.id, b.shiny)
	end)
	local slots = Config.Sanctuary.baseSlots + data.upgrades.sanctuary * Config.Sanctuary.perLevel
	local n = math.min(#sorted, slots, MAX_DISPLAY)

	local keyParts = {}
	for i = 1, n do
		table.insert(keyParts, sorted[i].id .. (if sorted[i].shiny then "*" else ""))
	end
	local key = table.concat(keyParts, ",")
	if lastDisplayKey[player] == key then
		return
	end
	lastDisplayKey[player] = key

	local display = (plot :: any).Display :: Folder
	display:ClearAllChildren()
	local floor = plot.PrimaryPart :: BasePart
	for i = 1, n do
		local c = sorted[i]
		local col = (i - 1) % 4
		local row = math.floor((i - 1) / 4)
		local px, pz = -21 + col * 14, -16 + row * 13
		local cf = floor.CFrame * CFrame.new(px, 6, pz)
		local pedestal = Instance.new("Part")
		pedestal.Anchored = true
		pedestal.Size = Vector3.new(6, 2, 6)
		pedestal.CFrame = floor.CFrame * CFrame.new(px, 1.5, pz)
		pedestal.Color = Config.Rarities[Config.Creatures[c.id].rarity].color
		pedestal.Material = Enum.Material.Neon
		pedestal.Parent = display
		local model = CreatureModel.build(c.id, c.shiny, 0.9)
		model:PivotTo(cf * CFrame.Angles(0, math.pi, 0))
		model:SetAttribute("Display", true)
		model.Parent = display
	end
end

-- Pozo de maná: se carga siempre que estés en el servidor (también AFK)
function SanctuaryService.chargeMana(player: Player, data: DataService.Data, dt: number)
	local level = data.upgrades.mana
	local max = Config.manaMax(level)
	local chargeTime = Config.manaChargeTime(level)
	if data.mana >= max then
		data.manaCharge = 0
	else
		data.manaCharge += dt
		while data.manaCharge >= chargeTime and data.mana < max do
			data.manaCharge -= chargeTime
			data.mana += 1
		end
	end
	player:SetAttribute("Mana", data.mana)
	player:SetAttribute("ManaMax", max)
	player:SetAttribute("ManaProgress", if data.mana >= max then 1 else data.manaCharge / chargeTime)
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

	Remotes.func("Buy").OnServerInvoke = onBuy
	Remotes.func("Sell").OnServerInvoke = onSell


	-- Bucle de economía (1 s)
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					local income = DataService.baseIncome(data) * DataService.multiplier(player)
					data.coins += income
					player:SetAttribute("Coins", data.coins)
					player:SetAttribute("Income", income)
					RouletteService.charge(player, 1)
					SanctuaryService.chargeMana(player, data, 1)
					SanctuaryService.refreshDisplay(player)
				end
			end
		end
	end)
end

return SanctuaryService
