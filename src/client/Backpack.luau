--!strict
-- La mochila (pestañas Mascotas / Huevos / Varitas, buscador y rejilla), la barra de huecos
-- 1-0 de abajo y los paneles laterales de "Huevos incubando" y "Mascotas activas".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local World = require(script.Parent.World)
local Kit = require(script.Parent.Kit)

local new, corner, stroke, text, COL = Kit.new, Kit.corner, Kit.stroke, Kit.text, Kit.COL

local Backpack = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local toast: (string, Color3?, string?) -> () = function() end

local gui: ScreenGui
local hotbar: Frame
local panel: Frame
local grid: ScrollingFrame
local titleLabel: TextLabel
local countLabel: TextLabel
local search: TextBox
local tabButtons: { [string]: TextButton } = {}
local tab = "pets"
local sidePanel: Frame
local sideTitle: TextLabel
local sideList: ScrollingFrame
local sideFooter: TextButton
local sideMode = ""
local slotActions: { () -> () } = {}
local hotbarKey = ""

----------------------------------------------------------------------
-- Acciones
----------------------------------------------------------------------
local function placePet(uid: number)
	task.spawn(function()
		local res = Remotes.func("Place"):InvokeServer("creature", uid)
		if res and res.ok then
			toast("¡Al prado!", COL.green)
		elseif res and res.msg then
			toast(res.msg, COL.red)
		end
	end)
end

local function storePet(uid: number)
	task.spawn(function()
		Remotes.func("Unplace"):InvokeServer(uid)
	end)
end

local function placeEgg(egg: { [string]: any })
	panel.Visible = false
	World.startPlacing(egg)
end

local function equipWand(i: number)
	task.spawn(function()
		local res = Remotes.func("Wand"):InvokeServer(i)
		if res and res.ok then
			toast(Config.Wands[i].name .. " equipada", COL.violet)
		elseif res and res.msg then
			toast(res.msg, COL.red)
		end
	end)
end

----------------------------------------------------------------------
-- Barra 1-0
----------------------------------------------------------------------
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero }

local function eggGroups(data: { [string]: any }): { any }
	local groups, order = {}, {}
	for _, e in data.eggs or {} do
		if not e.placed then
			local k = e.world .. ":" .. tostring(e.mut) .. ":" .. tostring(e.size)
			if not groups[k] then
				groups[k] = { list = {}, world = e.world, mut = e.mut, size = e.size }
				table.insert(order, k)
			end
			table.insert(groups[k].list, e)
		end
	end
	local out = {}
	for _, k in order do
		table.insert(out, groups[k])
	end
	return out
end

local function rebuildHotbar()
	local data = State.data
	if not data then
		return
	end
	local eggs = eggGroups(data)
	local pets = {}
	for _, c in Kit.sortedCreatures(data) do
		if not c.placed then
			table.insert(pets, c)
		end
	end
	local parts = { "w" .. tostring(data.wand) }
	for _, g in eggs do
		table.insert(parts, "e" .. g.list[1].uid .. "x" .. #g.list)
	end
	for i = 1, math.min(#pets, 9) do
		table.insert(parts, "c" .. pets[i].uid)
	end
	local key = table.concat(parts, ",")
	if key == hotbarKey then
		return
	end
	hotbarKey = key
	for _, ch in hotbar:GetChildren() do
		if ch:IsA("GuiButton") and ch.Name ~= "Open" then
			ch:Destroy()
		end
	end
	slotActions = {}
	local n = 0
	local function slot(fill: (Frame) -> (), badge: string?, action: () -> ())
		if n >= 10 then
			return
		end
		n += 1
		local b = new("TextButton", { Name = "Slot" .. n, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(60, 60), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.3, LayoutOrder = n, ZIndex = 4 }, hotbar)
		corner(b, 8)
		stroke(b, 2)
		local holder = new("Frame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 5 }, b)
		fill(holder)
		text(b, { Text = tostring(n % 10), Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(4, 2), ZIndex = 9, strokeT = 1.5 })
		if badge then
			text(b, { Text = badge, Size = UDim2.fromOffset(40, 15), Position = UDim2.new(1, -43, 1, -17), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 9, strokeT = 1.5 })
		end
		slotActions[n] = action
		Kit.pressable(b, action)
	end
	slot(function(h)
		Kit.wandView(h, data.wand or 1)
	end, nil, function()
		Backpack.open("wands")
	end)
	for _, g in eggs do
		slot(function(h)
			Kit.eggView(h, g.world, g.mut)
		end, "x" .. #g.list, function()
			placeEgg(g.list[1])
		end)
	end
	for _, c in pets do
		slot(function(h)
			Kit.creatureView(h, c.id, c.shiny == true, c.mut)
		end, nil, function()
			placePet(c.uid)
		end)
	end
	-- huecos vacíos hasta 10
	while n < 10 do
		slot(function() end, nil, function() end)
	end
end

----------------------------------------------------------------------
-- Panel de la mochila
----------------------------------------------------------------------
local function clear(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if not c:IsA("UIGridLayout") and not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function cellButton(order: number): TextButton
	local b = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 4 }, grid)
	return b
end

local function rebuildGrid()
	local data = State.data
	if not data or not panel.Visible then
		return
	end
	clear(grid)
	local q = string.lower(search.Text)
	local function matches(name: string): boolean
		return q == "" or string.find(string.lower(name), q, 1, true) ~= nil
	end
	for k, b in tabButtons do
		b.BackgroundTransparency = if k == tab then 0.05 else 0.45
		;(b:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = if k == tab then Kit.WHITE else COL.line
	end
	if tab == "pets" then
		titleLabel.Text = "Mascotas"
		countLabel.Text = string.format("%d/%d  ·  toca para colocar o guardar", #(data.creatures or {}), Config.MaxInventory)
		for i, c in Kit.sortedCreatures(data) do
			if i > 120 then
				break
			end
			if not matches(Config.Creatures[c.id].name .. " " .. Config.variantTag(c.size, c.mut, c.shiny, c.ench)) then
				continue
			end
			local b = cellButton(i)
			local tile = Kit.creatureTile(b, 92, c)
			if c.placed then
				local tag = new("Frame", { Size = UDim2.fromOffset(52, 14), Position = UDim2.new(1, -56, 0, 20), BackgroundColor3 = COL.green, ZIndex = 8 }, tile)
				corner(tag, 4)
				text(tag, { Text = "ACTIVA", ZIndex = 9, strokeT = 1 })
			end
			Kit.pressable(b, function()
				if c.placed then
					storePet(c.uid)
				else
					placePet(c.uid)
				end
			end)
		end
	elseif tab == "eggs" then
		local groups = eggGroups(data)
		local total = 0
		for _, g in groups do
			total += #g.list
		end
		titleLabel.Text = "Huevos"
		countLabel.Text = string.format("%d/%d  ·  toca para colocarlo en tu recinto", total, data.bagEggs or Config.EggBag)
		for i, g in groups do
			local name = Config.Worlds[g.world].name
			if not matches(name .. " " .. Config.variantTag(g.size, g.mut, false)) then
				continue
			end
			local b = cellButton(i)
			local tile = new("Frame", { Size = UDim2.fromOffset(92, 92), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.1, ZIndex = 4 }, b)
			corner(tile, 10)
			stroke(tile, 2, Config.Worlds[g.world].color:Lerp(COL.line, 0.35))
			local vp = new("Frame", { Size = UDim2.new(1, -16, 1, -24), Position = UDim2.fromOffset(8, 4), BackgroundTransparency = 1, ZIndex = 5 }, tile)
			Kit.eggView(vp, g.world, g.mut)
			text(tile, { Text = "x" .. #g.list, Size = UDim2.fromOffset(34, 16), Position = UDim2.new(1, -38, 0, 3), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8 })
			local tag = Config.variantTag(g.size, g.mut, false)
			if tag ~= "" then
				text(tile, { Text = tag, Size = UDim2.new(1, -6, 0, 12), Position = UDim2.new(0, 3, 1, -30), TextColor3 = COL.gold, ZIndex = 8, strokeT = 1.5 })
			end
			text(tile, { Text = name, Size = UDim2.new(1, -6, 0, 15), Position = UDim2.new(0, 3, 1, -17), ZIndex = 8, strokeT = 1.5 })
			Kit.pressable(b, function()
				placeEgg(g.list[1])
			end)
		end
	else
		titleLabel.Text = "Varitas"
		countLabel.Text = "toca una para equiparla  ·  se compran en la tienda VARITAS"
		for i, w in Config.Wands do
			local owned = data.wands and data.wands[tostring(i)]
			if not owned and i ~= 1 then
				continue
			end
			if not matches(w.name) then
				continue
			end
			local b = cellButton(i)
			local tile = new("Frame", { Size = UDim2.fromOffset(92, 92), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.1, ZIndex = 4 }, b)
			corner(tile, 10)
			stroke(tile, 2, if data.wand == i then COL.green else w.color:Lerp(COL.line, 0.4))
			local vp = new("Frame", { Size = UDim2.new(1, -8, 1, -20), Position = UDim2.fromOffset(4, 2), BackgroundTransparency = 1, ZIndex = 5 }, tile)
			Kit.wandView(vp, i)
			text(tile, { Text = w.name, Size = UDim2.new(1, -6, 0, 15), Position = UDim2.new(0, 3, 1, -17), ZIndex = 8, strokeT = 1.5 })
			Kit.pressable(b, function()
				equipWand(i)
			end)
		end
	end
end

function Backpack.open(which: string?)
	if which then
		tab = which
	end
	panel.Visible = true
	sidePanel.Visible = false
	sideMode = ""
	rebuildGrid()
end

function Backpack.toggle()
	if panel.Visible then
		panel.Visible = false
	else
		Backpack.open()
	end
end

----------------------------------------------------------------------
-- Paneles laterales
----------------------------------------------------------------------
local function sideRow(order: number): (Frame, Frame)
	local row = new("Frame", { Size = UDim2.new(1, -8, 0, 62), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.15, LayoutOrder = order, ZIndex = 4 }, sideList)
	corner(row, 8)
	stroke(row, 2)
	local vp = new("Frame", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(3, 3), BackgroundTransparency = 1, ZIndex = 5 }, row)
	return row, vp
end

local timers: { { label: TextLabel, readyAt: number } } = {}

local function rebuildSide()
	local data = State.data
	if not data or not sidePanel.Visible then
		return
	end
	clear(sideList)
	timers = {}
	if sideMode == "eggs" then
		local placed, bag = {}, {}
		for _, e in data.eggs or {} do
			table.insert(if e.placed then placed else bag, e)
		end
		table.sort(placed, function(a, b)
			return (a.readyAt or 0) < (b.readyAt or 0)
		end)
		sideTitle.Text = string.format("Incubando %d/%d", #placed, data.incubators or 2)
		sideFooter.Visible = false
		local i = 0
		for _, list in { placed, bag } do
			for _, e in list do
				i += 1
				if i > 30 then
					break
				end
				local row, vp = sideRow(i)
				Kit.eggView(vp, e.world, e.mut)
				text(row, { Text = Config.Worlds[e.world].name, Size = UDim2.new(1, -160, 0, 22), Position = UDim2.fromOffset(62, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
				local sub = text(row, { Text = Config.variantTag(e.size, e.mut, false), Size = UDim2.new(1, -160, 0, 18), Position = UDim2.fromOffset(62, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, ZIndex = 6, strokeT = 1.5 })
				if e.placed then
					local t = text(row, { Text = "", Size = UDim2.fromOffset(90, 24), Position = UDim2.new(1, -96, 0.5, -12), TextColor3 = COL.money, ZIndex = 6 })
					table.insert(timers, { label = t, readyAt = e.readyAt or 0 })
				else
					sub.Text = if sub.Text == "" then "En la mochila" else sub.Text
					Kit.button(row, "Colocar", COL.green, UDim2.fromOffset(88, 34), UDim2.new(1, -94, 0.5, -17), function()
						sidePanel.Visible = false
						World.startPlacing(e)
					end)
				end
			end
		end
	else
		local active = {}
		for _, c in Kit.sortedCreatures(data) do
			if c.placed then
				table.insert(active, c)
			end
		end
		sideTitle.Text = string.format("Activas %d/%d", #active, data.pedestals or 4)
		sideFooter.Visible = true
		for i, c in active do
			local row, vp = sideRow(i)
			Kit.creatureView(vp, c.id, c.shiny == true, c.mut)
			text(row, { Text = Config.Creatures[c.id].name, Size = UDim2.new(1, -160, 0, 22), Position = UDim2.fromOffset(62, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
			text(row, { Text = "$" .. Kit.fmt(Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench)) .. "/s", Size = UDim2.new(1, -160, 0, 18), Position = UDim2.fromOffset(62, 34), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.money, ZIndex = 6, strokeT = 1.5 })
			Kit.button(row, "Quitar", COL.red, UDim2.fromOffset(88, 34), UDim2.new(1, -94, 0.5, -17), function()
				storePet(c.uid)
			end)
		end
	end
end

function Backpack.side(mode: string)
	if sidePanel.Visible and sideMode == mode then
		sidePanel.Visible = false
		sideMode = ""
		return
	end
	sideMode = mode
	sidePanel.Visible = true
	panel.Visible = false
	rebuildSide()
end

function Backpack.close()
	panel.Visible = false
	sidePanel.Visible = false
	sideMode = ""
end

function Backpack.setVisible(v: boolean)
	gui.Enabled = v
end

function Backpack.update()
	if sidePanel.Visible and sideMode == "eggs" then
		local now = workspace:GetServerTimeNow()
		for _, t in timers do
			local left = t.readyAt - now
			t.label.Text = if left <= 0 then "¡LISTO!" else Config.formatTime(left)
		end
	end
end

----------------------------------------------------------------------
-- Construcción
----------------------------------------------------------------------
function Backpack.init(toastFn: (string, Color3?, string?) -> ())
	toast = toastFn
	task.spawn(function()
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
	end)
	gui = new("ScreenGui", { Name = "Hotbar", ResetOnSpawn = false, DisplayOrder = 12, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)

	hotbar = new("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.fromOffset(724, 60) }, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, hotbar)
	Kit.fitScale(hotbar, 820)
	local open = new("TextButton", { Name = "Open", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(60, 60), BackgroundColor3 = COL.panel, BackgroundTransparency = 0.12, LayoutOrder = 0, ZIndex = 4 }, hotbar)
	corner(open, 8)
	stroke(open, 2)
	Kit.icon(open, "backpack", UDim2.fromOffset(46, 46), UDim2.fromScale(0.5, 0.45), 5, Vector2.new(0.5, 0.5))
	text(open, { Text = "B", Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -17, 1, -16), ZIndex = 6, strokeT = 1.5 })
	Kit.pressable(open, Backpack.toggle)

	-- panel de la mochila
	panel = Kit.panel(gui, { Name = "Panel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 36, 1, -82), Size = UDim2.fromOffset(620, 350), Visible = false })
	Kit.fitScale(panel, 820)
	local tabs = new("Frame", { Size = UDim2.fromOffset(70, 220), Position = UDim2.fromOffset(-76, 0), BackgroundTransparency = 1, ZIndex = 3 }, panel)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
	for i, spec in { { "pets", "Mascotas", "paw" }, { "eggs", "Huevos", "egg" }, { "wands", "Varitas", "" } } do
		local b = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(70, 66), BackgroundColor3 = COL.panel, LayoutOrder = i, ZIndex = 4 }, tabs)
		corner(b, 10)
		stroke(b, 2)
		if spec[3] ~= "" then
			Kit.icon(b, spec[3], UDim2.fromOffset(40, 40), UDim2.new(0.5, 0, 0, 3), 5, Vector2.new(0.5, 0))
		else
			local h = new("Frame", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0.5, -22, 0, 1), BackgroundTransparency = 1, ZIndex = 5 }, b)
			Kit.wandView(h, 3)
		end
		text(b, { Text = spec[2], Size = UDim2.new(1, -6, 0, 16), Position = UDim2.new(0, 3, 1, -19), ZIndex = 6, strokeT = 1.5 })
		tabButtons[spec[1]] = b
		Kit.pressable(b, function()
			tab = spec[1]
			rebuildGrid()
		end)
	end
	titleLabel = text(panel, { Text = "Mascotas", Size = UDim2.fromOffset(300, 26), Position = UDim2.fromOffset(14, 8), TextXAlignment = Enum.TextXAlignment.Left })
	countLabel = text(panel, { Text = "", Size = UDim2.fromOffset(360, 15), Position = UDim2.fromOffset(14, 36), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, strokeT = 1 })
	search = new("TextBox", {
		Size = UDim2.fromOffset(170, 30), Position = UDim2.new(1, -184, 0, 12), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.1,
		FontFace = Kit.FONT, TextSize = 18, TextColor3 = Kit.WHITE, PlaceholderText = "buscar…", PlaceholderColor3 = COL.gray, Text = "",
		ClearTextOnFocus = false, ZIndex = 4,
	}, panel)
	corner(search, 8)
	stroke(search, 2)
	search:GetPropertyChangedSignal("Text"):Connect(rebuildGrid)
	grid = new("ScrollingFrame", {
		Size = UDim2.new(1, -20, 1, -68), Position = UDim2.fromOffset(12, 60), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3,
	}, panel)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(92, 92), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2) }, grid)

	-- panel lateral
	sidePanel = Kit.panel(gui, { Name = "Side", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -90, 0.5, 0), Size = UDim2.fromOffset(340, 380), Visible = false })
	Kit.fitScale(sidePanel, 820)
	sideTitle = text(sidePanel, { Text = "", Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(12, 8), TextXAlignment = Enum.TextXAlignment.Left })
	sideList = new("ScrollingFrame", {
		Size = UDim2.new(1, -14, 1, -96), Position = UDim2.fromOffset(8, 44), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 6, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3,
	}, sidePanel)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, sideList)
	sideFooter = Kit.button(sidePanel, "Equipar mejores", COL.green, UDim2.new(1, -20, 0, 40), UDim2.new(0, 10, 1, -48), function()
		task.spawn(function()
			local res = Remotes.func("EquipBest"):InvokeServer()
			if res and res.ok then
				toast("¡Las mejores al prado!", COL.green)
			end
		end)
	end)

	UserInputService.InputBegan:Connect(function(io, processed)
		if processed or not gui.Enabled then
			return
		end
		if io.KeyCode == Enum.KeyCode.B or io.KeyCode == Enum.KeyCode.Backquote then
			Backpack.toggle()
			return
		end
		local i = table.find(KEYS, io.KeyCode)
		if i and slotActions[i] then
			slotActions[i]()
		end
	end)

	State.Changed:Connect(function()
		rebuildHotbar()
		rebuildGrid()
		rebuildSide()
	end)
	rebuildHotbar()
end

return Backpack
