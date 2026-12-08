--!strict
-- Interfaz minimalista:
--   · Izquierda: Tienda e Índice (botones planos).
--   · Derecha: huevos incubando, mascotas activas y ruleta.
--   · Abajo a la izquierda: maná y dinero. Abajo en el centro: mochila y huecos 1-0 (Backpack).
--   · Botón de acción solo cuando hay algo que hacer. Ventanas sencillas para las tiendas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local PortalController = require(script.Parent.PortalController)
local World = require(script.Parent.World)
local Hatch = require(script.Parent.Hatch)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)
local Kit = require(script.Parent.Kit)
local Backpack = require(script.Parent.Backpack)
local Bubbles = require(script.Parent.Bubbles)
local Wheel = require(script.Parent.Wheel)

local new, corner, stroke, text, COL, fmt = Kit.new, Kit.corner, Kit.stroke, Kit.text, Kit.COL, Kit.fmt
local WHITE, BLACK = Kit.WHITE, Kit.BLACK
local hex = Color3.fromHex

local UI = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local CAST_SPOT = Vector3.new(0, 3, Config.Layout.castZ + 10)

----------------------------------------------------------------------
-- Avisos: texto grande arriba con una banda suave
----------------------------------------------------------------------
local toastStack: Frame

function UI.toast(msg: string, color: Color3?, iconKey: string?)
	local f = new("Frame", { Size = UDim2.fromOffset(10, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = COL.tile, BackgroundTransparency = 0.35, ZIndex = 60 }, toastStack)
	corner(f, 8)
	new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, f)
	if iconKey then
		local img = Kit.icon(f, iconKey, UDim2.fromOffset(32, 32), UDim2.new(), 61)
		img.LayoutOrder = 0
	end
	local l = new("TextLabel", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40),
		FontFace = Kit.FONT, TextSize = 24, TextColor3 = if color == COL.red then hex("ff8a96") else WHITE, Text = msg, ZIndex = 61, LayoutOrder = 1,
	}, f)
	new("UIStroke", { Thickness = 2.4, Color = BLACK }, l)
	local sc = new("UIScale", { Scale = 0.6 }, f)
	TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.4, function()
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.22, function()
			f:Destroy()
		end)
	end)
end

----------------------------------------------------------------------
-- Ventanas
----------------------------------------------------------------------
local screens: { [string]: ScreenGui } = {}

local function openScreen(name: string)
	Backpack.close()
	Wheel.close()
	for n, g in screens do
		g.Enabled = n == name and not g.Enabled
	end
end

local function closeScreens()
	for _, g in screens do
		g.Enabled = false
	end
end

local function window(name: string, title: string, width: number, height: number): ScrollingFrame
	local g = new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = 20, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local root = Kit.panel(g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(width, height) })
	Kit.fitScale(root, 820)
	text(root, { Text = title, Size = UDim2.new(1, -80, 0, 32), Position = UDim2.fromOffset(16, 9), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5 })
	local close = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -30, 0, -12), BackgroundColor3 = COL.red, ZIndex = 8 }, root)
	corner(close, 8)
	stroke(close, 2)
	text(close, { Text = "X", Size = UDim2.fromScale(0.6, 0.6), Position = UDim2.fromScale(0.2, 0.2), ZIndex = 9 })
	Kit.pressable(close, function()
		g.Enabled = false
	end)
	local list = new("ScrollingFrame", {
		Size = UDim2.new(1, -20, 1, -58), Position = UDim2.fromOffset(10, 48), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3,
	}, root)
	g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if g.Enabled then
			local fit = root:FindFirstChild("Fit") :: UIScale
			local target = fit.Scale
			fit.Scale = target * 0.85
			TweenService:Create(fit, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = target }):Play()
		end
	end)
	screens[name] = g
	return list
end

local function clear(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function listLayout(list: ScrollingFrame)
	if not list:FindFirstChildOfClass("UIListLayout") then
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)
		new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingRight = UDim.new(0, 10), PaddingLeft = UDim.new(0, 2) }, list)
	end
end

local function row(list: ScrollingFrame, order: number, h: number): Frame
	local r = new("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.15, LayoutOrder = order, ZIndex = 4 }, list)
	corner(r, 10)
	stroke(r, 2)
	return r
end

-- Tienda de Robux (los productos hay que crearlos en Roblox; mientras, "Pronto")
local shopList: ScrollingFrame
local function rebuildShop()
	clear(shopList)
	listLayout(shopList)
	for i, item in Config.RobuxShop do
		local r = row(shopList, i, 72)
		Kit.icon(r, item.icon, UDim2.fromOffset(58, 58), UDim2.fromOffset(8, 7), 5)
		text(r, { Text = item.name, Size = UDim2.new(1, -240, 0, 28), Position = UDim2.fromOffset(76, 10), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		text(r, { Text = item.description, Size = UDim2.new(1, -240, 0, 20), Position = UDim2.fromOffset(76, 42), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, ZIndex = 6, strokeT = 1.5 })
		local ready = (item.productId or 0) > 0
		Kit.button(r, if ready then "R$ " .. item.robux else "Pronto", if ready then COL.green else COL.gray, UDim2.fromOffset(140, 44), UDim2.new(1, -152, 0, 14), function()
			if ready then
				local MPS = game:GetService("MarketplaceService")
				if item.gamepass then
					MPS:PromptGamePassPurchase(player, item.productId)
				else
					MPS:PromptProductPurchase(player, item.productId)
				end
			end
		end)
	end
end

-- Mejora de un cartel del recinto
local upgradeList: ScrollingFrame
local upgradeKey = "book"
local function rebuildUpgrade()
	local data = State.data
	if not data then
		return
	end
	clear(upgradeList)
	local key = upgradeKey
	local u = Config.Upgrades[key]
	local lvl = data.upgrades[key] or 0
	local maxed = lvl >= u.maxLevel
	local cost = Config.upgradeCost(key, lvl)
	local r = new("Frame", { Size = UDim2.new(1, -8, 0, 128), BackgroundTransparency = 1, ZIndex = 4 }, upgradeList)
	Kit.icon(r, u.icon, UDim2.fromOffset(72, 72), UDim2.fromOffset(6, 2), 5)
	text(r, { Text = u.name .. "  ·  Nivel " .. lvl .. " / " .. u.maxLevel, Size = UDim2.new(1, -96, 0, 28), Position = UDim2.fromOffset(90, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	text(r, { Text = u.description, Size = UDim2.new(1, -96, 0, 20), Position = UDim2.fromOffset(90, 44), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, ZIndex = 6, strokeT = 1.5 })
	Kit.button(r, if maxed then "¡MÁXIMO!" else "Mejorar  $" .. fmt(cost), if maxed or data.coins < cost then COL.gray else COL.green, UDim2.new(1, -12, 0, 44), UDim2.new(0, 6, 0, 82), function()
		if maxed then
			return
		end
		task.spawn(function()
			local res = Remotes.func("Buy"):InvokeServer(key)
			if res and res.ok then
				UI.toast("¡" .. u.name .. " nivel " .. (lvl + 1) .. "!", COL.green)
				Sounds.play("levelup", 0.8)
				Sounds.play("coin", 0.6)
			elseif res and res.msg then
				UI.toast(res.msg, COL.red)
			end
		end)
	end)
end

local function creatureValue(c: { [string]: any }): number
	return Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench) * Config.SellSeconds
end

local function sell(uid: number)
	task.spawn(function()
		local res = Remotes.func("Sell"):InvokeServer(uid)
		if res and res.ok then
			UI.toast("+$" .. fmt(res.value), COL.green, "cash")
			Sounds.play("coin", 0.8)
		elseif res and res.msg then
			UI.toast(res.msg, COL.red)
		end
	end)
end

-- Tienda de VENDER
local sellList: ScrollingFrame
local function rebuildSell()
	local data = State.data
	if not data then
		return
	end
	clear(sellList)
	if not sellList:FindFirstChildOfClass("UIGridLayout") then
		new("UIGridLayout", { CellSize = UDim2.fromOffset(96, 134), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, sellList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, sellList)
	end
	-- primero las de la mochila, de menos a más valiosas
	local list = Kit.sortedCreatures(data)
	table.sort(list, function(a, b)
		if (a.placed == true) ~= (b.placed == true) then
			return not a.placed
		end
		return creatureValue(a) < creatureValue(b)
	end)
	local bagTotal, bagN = 0, 0
	for _, c in list do
		if not c.placed then
			bagTotal += creatureValue(c)
			bagN += 1
		end
	end
	local first = new("Frame", { BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 4 }, sellList)
	Kit.button(first, "Vender mochila\n$" .. fmt(bagTotal), if bagN > 0 then COL.red else COL.gray, UDim2.fromOffset(96, 96), UDim2.new(), function()
		if bagN == 0 then
			UI.toast("No tienes mascotas en la mochila", COL.red)
			return
		end
		task.spawn(function()
			local total = 0
			for _, c in list do
				if not c.placed then
					local res = Remotes.func("Sell"):InvokeServer(c.uid)
					if res and res.ok then
						total += res.value
					end
				end
			end
			UI.toast("+$" .. fmt(total), COL.green, "cash")
			Sounds.play("coin", 0.9)
		end)
	end)
	text(first, { Text = "Las activas no entran", Size = UDim2.fromOffset(96, 28), Position = UDim2.fromOffset(0, 102), TextColor3 = COL.soft, ZIndex = 6, strokeT = 1.5 })
	for i = 1, math.min(#list, 90) do
		local c = list[i]
		local cell = new("Frame", { BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 4 }, sellList)
		Kit.creatureTile(cell, 96, c)
		Kit.button(cell, "$" .. fmt(creatureValue(c)), COL.red, UDim2.fromOffset(96, 30), UDim2.fromOffset(0, 101), function()
			sell(c.uid)
		end)
	end
end

-- Tienda de VARITAS
local wandList: ScrollingFrame
local function rebuildWands()
	local data = State.data
	if not data then
		return
	end
	clear(wandList)
	listLayout(wandList)
	for i, w in Config.Wands do
		local owned = i == 1 or (data.wands and data.wands[tostring(i)])
		local equipped = data.wand == i
		local r = row(wandList, i, 68)
		local box = new("Frame", { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(4, 3), BackgroundTransparency = 1, ZIndex = 5 }, r)
		Kit.wandView(box, i)
		text(r, { Text = w.name, Size = UDim2.new(1, -240, 0, 28), Position = UDim2.fromOffset(74, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		text(r, { Text = string.format("Suerte x%.2f", w.luck), Size = UDim2.new(1, -240, 0, 20), Position = UDim2.fromOffset(74, 40), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.money, ZIndex = 6, strokeT = 1.5 })
		local label = if equipped then "Equipada" elseif owned then "Equipar" else "$" .. fmt(w.price)
		local col = if equipped then COL.gray elseif owned then COL.teal elseif data.coins >= w.price then COL.green else COL.gray
		Kit.button(r, label, col, UDim2.fromOffset(148, 42), UDim2.new(1, -158, 0, 13), function()
			if equipped then
				return
			end
			task.spawn(function()
				local res = Remotes.func("Wand"):InvokeServer(i)
				if res and res.ok then
					UI.toast(if owned then w.name .. " equipada" else "¡Has comprado la " .. w.name .. "!", COL.green)
					Sounds.play(if owned then "click" else "levelup", 0.8)
				elseif res and res.msg then
					UI.toast(res.msg, COL.red)
				end
			end)
		end)
	end
end

local indexList: ScrollingFrame
local function rebuildIndex()
	local data = State.data
	if not data then
		return
	end
	clear(indexList)
	listLayout(indexList)
	local order = 0
	for wi, w in Config.Worlds do
		local ids = {}
		for id in w.spawns do
			table.insert(ids, id)
		end
		table.sort(ids, function(a, b)
			return Config.Rarities[Config.Creatures[a].rarity].order < Config.Rarities[Config.Creatures[b].rarity].order
		end)
		local found = 0
		for _, id in ids do
			if data.discovered[id] then
				found += 1
			end
		end
		order += 1
		local done = data.claimed and data.claimed[tostring(wi)]
		local reward = Config.WorldReward
		local head = row(indexList, order, 34)
		text(head, {
			Text = string.format("Mundo %d · %s  (%d/%d)", wi, w.name, found, #ids) .. (if done then "  ·  completado" else "  ·  premio $" .. fmt(reward.coins[wi] or 0) .. " y +" .. math.floor(reward.incomeBonus * 100) .. "%"),
			Size = UDim2.new(1, -50, 1, -10), Position = UDim2.fromOffset(10, 5), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = w.color:Lerp(WHITE, 0.35), ZIndex = 5,
		})
		Kit.icon(head, if done then "trophy" else "gift", UDim2.fromOffset(30, 30), UDim2.new(1, -36, 0, 2), 6)
		order += 1
		local line = new("Frame", { Size = UDim2.new(1, 0, 0, 94), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 4 }, indexList)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, line)
		for _, id in ids do
			local cell = new("Frame", { Size = UDim2.fromOffset(92, 92), BackgroundTransparency = 1, ZIndex = 4 }, line)
			Kit.creatureTile(cell, 92, { id = id }, data.discovered[id] == true)
		end
	end
end

local function buildWindows()
	shopList = window("Shop", "Tienda", 520, 420)
	indexList = window("Index", "Índice de mascotas", 600, 460)
	upgradeList = window("Upgrade", "Mejorar", 420, 190)
	sellList = window("Sell", "Vender", 560, 440)
	wandList = window("Wands", "Varitas", 520, 460)
	local builders = { Shop = rebuildShop, Index = rebuildIndex, Upgrade = rebuildUpgrade, Sell = rebuildSell, Wands = rebuildWands }
	for name, g in screens do
		g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if g.Enabled and builders[name] then
				Sounds.play("pop", 0.4, 1.2)
				builders[name]()
			end
		end)
	end
	-- los carteles y las tiendas del mapa abren su ventana
	World.setOpenHandler(function(kind: string, arg: string?)
		if kind == "Upgrade" and arg then
			upgradeKey = arg
			if screens.Upgrade.Enabled then
				rebuildUpgrade()
			end
		end
		if kind == "Wheel" then
			closeScreens()
			Backpack.close()
			Wheel.open()
		elseif screens[kind] and not screens[kind].Enabled then
			openScreen(kind)
		end
	end)
	State.Changed:Connect(function()
		for name, g in screens do
			if g.Enabled and name ~= "Index" and builders[name] then
				builders[name]()
			end
		end
	end)
end

----------------------------------------------------------------------
-- HUD
----------------------------------------------------------------------
local hud: ScreenGui
local manaLabel: TextLabel
local manaSub: TextLabel
local coinsLabel: TextLabel
local coinsSub: TextLabel
local eggBadge: TextLabel
local petBadge: TextLabel
local spinBadge: TextLabel
local hintLabel: TextLabel

local function leftButton(parent: Instance, y: number, iconKey: string, label: string, color: Color3, fn: () -> ())
	local b = new("TextButton", { Name = label, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(136, 46), Position = UDim2.fromOffset(0, y), BackgroundColor3 = color, ZIndex = 3 }, parent)
	corner(b, 8)
	stroke(b, 2.5)
	Kit.icon(b, iconKey, UDim2.fromOffset(34, 34), UDim2.fromOffset(8, 6), 4)
	text(b, { Text = label, Size = UDim2.fromOffset(84, 28), Position = UDim2.fromOffset(46, 9), ZIndex = 5 })
	Kit.pressable(b, fn)
end

local function rightButton(parent: Instance, y: number, iconKey: string, color: Color3, fn: () -> ()): TextLabel
	local b = new("TextButton", { Name = iconKey, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(0, y), BackgroundColor3 = color, ZIndex = 3 }, parent)
	corner(b, 10)
	stroke(b, 2.5)
	Kit.icon(b, iconKey, UDim2.fromOffset(44, 44), UDim2.fromScale(0.5, 0.5), 4, Vector2.new(0.5, 0.5))
	Kit.pressable(b, fn)
	return text(b, { Text = "", Size = UDim2.fromOffset(40, 18), Position = UDim2.new(1, -34, 0, -8), ZIndex = 6, TextColor3 = COL.money })
end

local function stat(parent: Instance, y: number, iconKey: string, color: Color3): (TextLabel, TextLabel)
	Kit.icon(parent, iconKey, UDim2.fromOffset(40, 40), UDim2.fromOffset(0, y), 3)
	local main = text(parent, { Text = "0", Size = UDim2.fromOffset(220, 36), Position = UDim2.fromOffset(46, y), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, strokeT = 3 })
	local sub = text(parent, { Text = "", Size = UDim2.fromOffset(220, 15), Position = UDim2.fromOffset(48, y + 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, strokeT = 1.5 })
	return main, sub
end

local function buildHud()
	hud = new("ScreenGui", { Name = "HUD", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local left = new("Frame", { Name = "Left", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.46, 0), Size = UDim2.fromOffset(140, 100) }, hud)
	Kit.fitScale(left, 820)
	leftButton(left, 0, "shop", "Tienda", COL.violet, function()
		openScreen("Shop")
	end)
	leftButton(left, 54, "book", "Índice", COL.teal, function()
		openScreen("Index")
	end)

	local right = new("Frame", { Name = "Right", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.46, 0), Size = UDim2.fromOffset(58, 198) }, hud)
	Kit.fitScale(right, 820)
	eggBadge = rightButton(right, 0, "egg", hex("c9485f"), function()
		closeScreens()
		Backpack.side("eggs")
	end)
	petBadge = rightButton(right, 70, "paw", hex("d9822b"), function()
		closeScreens()
		Backpack.side("pets")
	end)
	spinBadge = rightButton(right, 140, "wheel", hex("3d6fd6"), function()
		closeScreens()
		Backpack.close()
		Wheel.toggle()
	end)

	local stats = new("Frame", { Name = "Stats", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -12), Size = UDim2.fromOffset(260, 104) }, hud)
	Kit.fitScale(stats, 820)
	manaLabel, manaSub = stat(stats, 0, "mana", COL.mana)
	coinsLabel, coinsSub = stat(stats, 54, "cash", COL.money)

	hintLabel = text(hud, { Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.new(0.7, 0, 0, 26), strokeT = 2.6 })
	new("UISizeConstraint", { MaxSize = Vector2.new(760, 26) }, hintLabel)
end

----------------------------------------------------------------------
-- Botón de acción
----------------------------------------------------------------------
local actionGui: ScreenGui
local actionBtn: TextButton
local actionLabel: TextLabel
local actionSub: TextLabel
local actionMode = ""

local MODES = {
	conjure = { text = "Conjurar", color = COL.violet },
	read = { text = "Leer", color = hex("d9822b") },
	stop = { text = "Parar", color = COL.gray },
	hatch = { text = "Abrir huevo", color = COL.green },
}

local function doAction()
	if actionMode == "conjure" then
		Backpack.close()
		closeScreens()
		task.spawn(PortalController.conjure)
	elseif actionMode == "read" then
		task.spawn(World.startReading)
	elseif actionMode == "stop" then
		task.spawn(World.stopReading)
	elseif actionMode == "hatch" then
		local egg = World.nearReadyEgg()
		if egg then
			task.spawn(World.hatch, egg)
		end
	end
end

local function buildAction()
	actionGui = new("ScreenGui", { Name = "Action", ResetOnSpawn = false, DisplayOrder = 9, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false }, playerGui)
	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -84), Size = UDim2.fromOffset(300, 76) }, actionGui)
	Kit.fitScale(root, 820)
	actionBtn = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(200, 50), Position = UDim2.fromOffset(50, 0), BackgroundColor3 = COL.violet, ZIndex = 3 }, root)
	corner(actionBtn, 10)
	stroke(actionBtn, 3)
	actionLabel = text(actionBtn, { Text = "Conjurar", Size = UDim2.new(1, -52, 0, 32), Position = UDim2.fromOffset(40, 9), ZIndex = 5, strokeT = 2.6 })
	local key = new("Frame", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(10, 11), BackgroundColor3 = WHITE, ZIndex = 6 }, actionBtn)
	corner(key, 6)
	text(key, { Text = "E", ZIndex = 7, TextColor3 = COL.tile, strokeT = 0 })
	actionSub = text(root, { Text = "", Size = UDim2.fromOffset(300, 18), Position = UDim2.fromOffset(0, 55), strokeT = 2 })
	Kit.pressable(actionBtn, doAction)
	ContextActionService:BindAction("AccionPrincipal", function(_, state)
		if state == Enum.UserInputState.Begin and actionGui.Enabled and (actionMode == "conjure" or actionMode == "stop" or actionMode == "hatch") then
			doAction()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonA)
end

local function setMode(mode: string)
	if mode == actionMode then
		return
	end
	actionMode = mode
	if mode ~= "" then
		local m = MODES[mode]
		actionLabel.Text = m.text
		actionBtn.BackgroundColor3 = m.color
		local s = actionBtn:FindFirstChild("Press") :: UIScale
		s.Scale = 0.7
		TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

----------------------------------------------------------------------
-- Guía: pista de qué hacer y una línea hasta el sitio
----------------------------------------------------------------------
local beam: Beam
local att0: Attachment
local att1: Attachment
local targetPart: Part

local function buildGuide()
	targetPart = new("Part", { Name = "GuideTarget", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one }, workspace)
	att1 = new("Attachment", {}, targetPart)
	beam = new("Beam", {
		Attachment1 = att1, FaceCamera = true, Width0 = 1, Width1 = 1, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(hex("ffe14a")), Transparency = NumberSequence.new(0.3), Segments = 1, Enabled = false,
		Texture = Fx.SPARK, TextureSpeed = 3, TextureLength = 4, TextureMode = Enum.TextureMode.Wrap,
	}, targetPart)
end

local function guide(msg: string, target: Vector3?)
	hintLabel.Text = msg
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if target and root then
		if not att0 or att0.Parent ~= root then
			att0 = new("Attachment", { Name = "GuideAtt", Position = Vector3.new(0, -2.5, 0) }, root)
			beam.Attachment0 = att0
		end
		targetPart.Position = target
		beam.Enabled = (root.Position - target).Magnitude > 14
	else
		beam.Enabled = false
	end
end

----------------------------------------------------------------------
-- Bucle
----------------------------------------------------------------------
local shownCoins = 0

local function update(dt: number)
	local data = State.data
	local busy = PortalController.isBusy() or Hatch.isBusy()
	local coins = (player:GetAttribute("Coins") :: number?) or (data and data.coins) or 0
	local mana = (player:GetAttribute("Mana") :: number?) or (data and data.mana) or 0
	local reading = player:GetAttribute("Reading") == true
	shownCoins += (coins - shownCoins) * math.min(1, dt * 8)
	if math.abs(coins - shownCoins) < 1 then
		shownCoins = coins
	end
	coinsLabel.Text = "$" .. fmt(shownCoins)
	coinsSub.Text = "+$" .. fmt((player:GetAttribute("Income") :: number?) or 0) .. "/s"
	manaLabel.Text = fmt(mana)
	manaSub.Text = "maná (fuerza)"

	local placedE, readyE, activeP = 0, 0, 0
	local now = workspace:GetServerTimeNow()
	if data then
		for _, e in data.eggs or {} do
			if e.placed then
				placedE += 1
				if (e.readyAt or math.huge) <= now then
					readyE += 1
				end
			end
		end
		for _, c in data.creatures or {} do
			if c.placed then
				activeP += 1
			end
		end
	end
	eggBadge.Text = if readyE > 0 then readyE .. "!" elseif placedE > 0 then tostring(placedE) else ""
	petBadge.Text = if activeP > 0 then tostring(activeP) else ""
	Backpack.update()
	local spins = (data and data.spins) or 0
	spinBadge.Text = if spins > 0 then tostring(spins) else ""

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else Vector3.zero
	local canCast = Config.inCastZone(pos)
	local seat = World.mySeat()
	local nearBook = seat ~= nil and (pos - seat.Position).Magnitude < 13
	local nearEgg = World.nearReadyEgg()

	local mode = ""
	if not busy then
		if reading then
			mode = "stop"
		elseif nearEgg then
			mode = "hatch"
		elseif canCast then
			mode = "conjure"
		elseif nearBook then
			mode = "read"
		end
	end
	setMode(mode)
	actionGui.Enabled = mode ~= ""
	if mode == "conjure" and data then
		actionSub.Text = string.format("Récord: mundo %d", math.max(1, data.bestWorld or 0))
	elseif mode == "stop" then
		actionSub.Text = "Revienta las burbujas"
	else
		actionSub.Text = ""
	end

	if busy then
		hintLabel.Visible = false
		beam.Enabled = false
		return
	end
	hintLabel.Visible = not reading
	local ready, eggModel = World.readyEggs()
	local bagEgg = false
	local totalPets = 0
	if data then
		totalPets = #(data.creatures or {})
		for _, e in data.eggs or {} do
			if not e.placed then
				bagEgg = true
				break
			end
		end
	end
	if not data or reading then
		guide("", nil)
	elseif ready > 0 then
		guide("¡Huevo listo! Ábrelo en tu recinto", if eggModel then eggModel:GetPivot().Position + Vector3.new(0, 3, 0) else nil)
	elseif totalPets > 0 and (data.income or 0) <= 0 then
		guide("Toca tu mascota abajo para soltarla en tu recinto", nil)
	elseif bagEgg and placedE < (data.incubators or 2) then
		guide("Toca el huevo de abajo y déjalo en tu recinto", nil)
	elseif (data.totalConjured or 0) == 0 and mana < 10 then
		guide("Siéntate en tu máquina de lectura a por maná", if seat then seat.Position + Vector3.new(0, 2, 0) else nil)
	elseif (data.totalConjured or 0) < 3 then
		guide("Ve a la línea de lanzamiento y conjura un huevo", CAST_SPOT)
	else
		guide("", nil)
	end
end

function UI.init()
	local toastGui = new("ScreenGui", { Name = "Toasts", ResetOnSpawn = false, DisplayOrder = 60 }, playerGui)
	toastStack = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 150), Size = UDim2.fromOffset(700, 200), BackgroundTransparency = 1 }, toastGui)
	new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6) }, toastStack)
	buildHud()
	Backpack.init(UI.toast)
	buildAction()
	Bubbles.init()
	Wheel.init(UI.toast)
	buildWindows()
	buildGuide()
	Remotes.event("Reward").OnClientEvent:Connect(function(r)
		local w = Config.Worlds[r.world]
		UI.toast(string.format("¡MUNDO %d COMPLETADO! +$%s y dinero x%.2f", r.world, fmt(r.coins), r.bonus), w and w.color or COL.gold, "trophy")
		Sounds.play("excellent", 0.8)
		Fx.shakePlayer(0.5, 0.5)
	end)
	PortalController.setToast(UI.toast)
	World.setToast(UI.toast)
	RunService.RenderStepped:Connect(update)
end

return UI
