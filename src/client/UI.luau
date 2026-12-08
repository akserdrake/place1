--!strict
-- Interfaz al estilo de los juegos de prado (vídeo de referencia):
--   · Izquierda: botones cuadrados oscuros con icono y nombre (Tienda, Animales, Índice).
--   · Abajo a la izquierda: huevos, maná y dinero en letras grandes con icono.
--   · Abajo en el centro: barra con tus mejores criaturas y lo que gana cada una.
--   · Botón de acción según dónde estés (CONJURAR / LEER / ABRIR HUEVO / PARAR).
--   · Ventanas con cabecera morada-rosa, cuerpo oscuro y botones verdes.
--   · Leyendo: burbujas de multiplicador que hay que tocar y contador grande del multiplicador.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local WandModel = require(ReplicatedStorage.Shared.WandModel)
local State = require(script.Parent.State)
local PortalController = require(script.Parent.PortalController)
local World = require(script.Parent.World)
local Hatch = require(script.Parent.Hatch)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)

local hex = Color3.fromHex
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local UI = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local CAST_SPOT = Vector3.new(0, 3, Config.Layout.castZ + 10)

-- Paleta de la interfaz
local COL = {
	panel = hex("1c1e2e"), panel2 = hex("262940"), tile = hex("2e3250"), tileHi = hex("3a3f66"),
	head1 = hex("b23cff"), head2 = hex("ff3fa8"),
	green1 = hex("5cf03c"), green2 = hex("22b528"), red1 = hex("ff4a5a"), red2 = hex("d81e32"),
	gold = hex("ffd23a"), blue = hex("4fb6ff"), purple = hex("c77dff"), money = hex("6dff5a"),
}

----------------------------------------------------------------------
-- Mini kit de interfaz
----------------------------------------------------------------------
local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function corner(p: Instance, r: number?)
	new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, p)
end

local function stroke(p: Instance, t: number?, c: Color3?)
	return new("UIStroke", { Thickness = t or 3, Color = c or BLACK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round }, p)
end

local function grad(p: Instance, a: Color3, b: Color3, rot: number?)
	return new("UIGradient", { Color = ColorSequence.new(a, b), Rotation = rot or 90 }, p)
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local z = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2
	local l = new("TextLabel", {
		BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = WHITE,
		Size = UDim2.fromScale(1, 1), ZIndex = z,
	}, parent)
	for k, v in props do
		if k ~= "strokeT" then
			(l :: any)[k] = v
		end
	end
	new("UIStroke", { Thickness = props.strokeT or 2.6, Color = BLACK, LineJoinMode = Enum.LineJoinMode.Round }, l)
	return l
end

-- Botón con rebote al pasar y al pulsar
local function pressable(b: GuiButton, fn: () -> ())
	local sc = b:FindFirstChild("Press") :: UIScale? or new("UIScale", { Name = "Press" }, b)
	local s = sc :: UIScale
	b.MouseEnter:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1.07 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.15), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.06), { Scale = 0.92 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(s, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1.05 }):Play()
	end)
	b.Activated:Connect(fn)
end

local function fitScale(root: GuiObject, base: number)
	local fit = new("UIScale", { Name = "Fit" }, root)
	local function doFit()
		local v = workspace.CurrentCamera.ViewportSize
		fit.Scale = math.clamp(v.Y / base, 0.55, 1.1)
	end
	doFit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
end

local function fmt(n: number): string
	return Config.formatNumber(n)
end

local function sound(pitch: number, vol: number?)
	Fx.sound(pitch, vol)
end

-- Icono de la GUI (imagen del pack de iconos) con sombra suave debajo. Devuelve el contenedor
-- (se puede mover, girar o escalar) y la imagen.
local function icon(parent: Instance, key: string, size: UDim2, pos: UDim2, z: number?, anchor: Vector2?): (Frame, ImageLabel)
	local zz = z or (if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2)
	local box = new("Frame", { Name = "IconBox", BackgroundTransparency = 1, Size = size, Position = pos, AnchorPoint = anchor or Vector2.zero, ZIndex = zz }, parent)
	new("ImageLabel", {
		Name = "Shadow", BackgroundTransparency = 1, Image = Config.Icons[key] or "", ImageColor3 = BLACK, ImageTransparency = 0.6,
		Size = UDim2.fromScale(1, 1), Position = UDim2.new(0, 2, 0, 4), ScaleType = Enum.ScaleType.Fit, ZIndex = zz,
	}, box)
	local img = new("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Image = Config.Icons[key] or "", Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit, ZIndex = zz + 1,
	}, box)
	return box, img
end

local function setIcon(box: Frame, key: string)
	for _, c in box:GetChildren() do
		if c:IsA("ImageLabel") then
			c.Image = Config.Icons[key] or ""
		end
	end
end

-- La varita de cuadritos dentro de un visor 3D
local function wandViewport(parent: GuiObject, idx: number, tilt: number?): ViewportFrame
	local vf = new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(205, 205, 220),
		LightColor = WHITE, LightDirection = Vector3.new(-1, -1, 1), ZIndex = parent.ZIndex + 1,
	}, parent)
	local m = WandModel.build(idx, 0.2, CFrame.Angles(0, math.rad(20), math.rad(tilt or -38)))
	m.Parent = vf
	local cam = new("Camera", { FieldOfView = 30 }, vf)
	vf.CurrentCamera = cam
	local cf, ext = m:GetBoundingBox()
	local d = math.max(ext.X, ext.Y) * 1.6
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, -d), cf.Position)
	return vf
end

----------------------------------------------------------------------
-- Avisos: banda verde arriba en el centro
----------------------------------------------------------------------
local toastGui: ScreenGui
local toastStack: Frame
function UI.toast(msg: string, color: Color3?, iconKey: string?)
	local c = color or COL.green1
	local f = new("Frame", { Size = UDim2.fromOffset(10, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = c, ZIndex = 60 }, toastStack)
	corner(f, 10)
	stroke(f, 3)
	grad(f, c:Lerp(WHITE, 0.25), c:Lerp(BLACK, 0.15))
	new("UIPadding", { PaddingLeft = UDim.new(0, if iconKey then 8 else 16), PaddingRight = UDim.new(0, 16) }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, f)
	if iconKey then
		local box = icon(f, iconKey, UDim2.fromOffset(38, 38), UDim2.new(), 61)
		box.LayoutOrder = 0
	end
	local l = new("TextLabel", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40),
		FontFace = FONT, TextSize = 24, TextColor3 = WHITE, Text = msg, ZIndex = 61, LayoutOrder = 1,
	}, f)
	new("UIStroke", { Thickness = 2.4, Color = BLACK }, l)
	local sc = new("UIScale", { Scale = 0.2 }, f)
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.4, function()
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.22, function()
			f:Destroy()
		end)
	end)
end

----------------------------------------------------------------------
-- Visor 3D de una criatura
----------------------------------------------------------------------
local function viewport(parent: GuiObject, id: string, shiny: boolean, mut: string?, silhouette: boolean?): ViewportFrame
	local vf = new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Ambient = if silhouette then BLACK else Color3.fromRGB(215, 215, 225),
		LightColor = if silhouette then BLACK else WHITE,
		LightDirection = Vector3.new(-1, -1, 1), ZIndex = parent.ZIndex + 1,
	}, parent)
	local model = CreatureModel.build(id, shiny and not silhouette, 1, if silhouette then nil else mut)
	model:PivotTo(CFrame.Angles(0, math.rad(-35), 0))
	model.Parent = vf
	local cam = new("Camera", { FieldOfView = 32 }, vf)
	vf.CurrentCamera = cam
	local cf, ext = model:GetBoundingBox()
	local d = math.max(ext.X, ext.Y, ext.Z) * 2
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, ext.Y * 0.15, -d), cf.Position)
	return vf
end

----------------------------------------------------------------------
-- HUD: botones de la izquierda y marcadores de abajo a la izquierda
----------------------------------------------------------------------
local hud: ScreenGui
local eggsLabel: TextLabel
local eggsSub: TextLabel
local manaLabel: TextLabel
local manaSub: TextLabel
local coinsLabel: TextLabel
local coinsSub: TextLabel
local hintLabel: TextLabel
local hintFrame: Frame
local hintIcon: Frame
local screens: { [string]: ScreenGui } = {}

local function openScreen(name: string)
	for n, g in screens do
		g.Enabled = n == name and not g.Enabled
	end
end

local function sideButton(parent: Instance, y: number, iconKey: string, name: string, c1: Color3, c2: Color3, opens: string)
	local b = new("TextButton", {
		Name = name, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(0, y),
		BackgroundColor3 = COL.panel2, ZIndex = 3,
	}, parent)
	corner(b, 16)
	stroke(b, 3.5)
	grad(b, hex("3a3d5c"), hex("1d1f30"))
	local inner = new("Frame", { Size = UDim2.new(1, -14, 1, -14), Position = UDim2.fromOffset(7, 7), BackgroundColor3 = c1, ZIndex = 3 }, b)
	corner(inner, 12)
	grad(inner, c1, c2)
	-- brillo arriba del cuadro de color
	local shine = new("Frame", { Size = UDim2.new(1, -10, 0.4, 0), Position = UDim2.fromOffset(5, 4), BackgroundColor3 = WHITE, BackgroundTransparency = 0.82, ZIndex = 3 }, inner)
	corner(shine, 9)
	local ic = icon(b, iconKey, UDim2.fromOffset(76, 76), UDim2.new(0.5, 0, 0.5, -8), 5, Vector2.new(0.5, 0.5))
	text(b, { Text = name, Size = UDim2.new(1, 16, 0, 24), Position = UDim2.new(0, -8, 1, -18), ZIndex = 8, strokeT = 3 })
	b.MouseEnter:Connect(function()
		TweenService:Create(ic, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Rotation = -10, Size = UDim2.fromOffset(84, 84) }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(ic, TweenInfo.new(0.2), { Rotation = 0, Size = UDim2.fromOffset(76, 76) }):Play()
	end)
	pressable(b, function()
		sound(1.3, 0.3)
		openScreen(opens)
	end)
end

local function statRow(parent: Instance, y: number, iconKey: string, color: Color3): (TextLabel, TextLabel)
	local row = new("Frame", { Size = UDim2.fromOffset(300, 46), Position = UDim2.fromOffset(0, y), BackgroundTransparency = 1 }, parent)
	icon(row, iconKey, UDim2.fromOffset(48, 48), UDim2.fromOffset(-2, -2), 3)
	local main = text(row, { Text = "0", Size = UDim2.fromOffset(250, 40), Position = UDim2.fromOffset(50, 0), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = color, strokeT = 3 })
	local sub = text(row, { Text = "", Size = UDim2.fromOffset(250, 18), Position = UDim2.fromOffset(52, 38), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = WHITE, strokeT = 2 })
	return main, sub
end

local function buildHud()
	hud = new("ScreenGui", { Name = "HUD", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local left = new("Frame", { Name = "Left", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 18, 0.42, 0), Size = UDim2.fromOffset(90, 330) }, hud)
	fitScale(left, 900)
	sideButton(left, 0, "shop", "Tienda", hex("ff5a6e"), hex("c4203a"), "Shop")
	sideButton(left, 108, "paw", "Animales", hex("ffb03a"), hex("e0661a"), "Bag")
	sideButton(left, 216, "book", "Índice", hex("4fb6ff"), hex("1f62d8"), "Index")

	local stats = new("Frame", { Name = "Stats", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 18, 1, -16), Size = UDim2.fromOffset(300, 180) }, hud)
	fitScale(stats, 900)
	eggsLabel, eggsSub = statRow(stats, 0, "egg", COL.blue)
	manaLabel, manaSub = statRow(stats, 60, "mana", COL.purple)
	coinsLabel, coinsSub = statRow(stats, 120, "cash", COL.money)

	-- pista de arriba: icono + texto, centrados
	hintFrame = new("Frame", { Name = "Hint", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X }, hud)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hintFrame)
	hintIcon = icon(hintFrame, "book", UDim2.fromOffset(36, 36), UDim2.new(), 3)
	hintIcon.LayoutOrder = 0
	hintLabel = new("TextLabel", {
		BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 30), FontFace = FONT,
		TextSize = 24, TextColor3 = hex("ffe14a"), Text = "", LayoutOrder = 1, ZIndex = 3,
	}, hintFrame)
	new("UIStroke", { Thickness = 2.6, Color = BLACK, LineJoinMode = Enum.LineJoinMode.Round }, hintLabel)
end

----------------------------------------------------------------------
-- Barra de criaturas (abajo en el centro)
----------------------------------------------------------------------
local hotbar: Frame
local hotbarKey = ""

local function sortedCreatures(data: { [string]: any }): { any }
	local list = table.clone(data.creatures or {})
	table.sort(list, function(a, b)
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut, a.ench) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut, b.ench)
	end)
	return list
end

local function creatureTile(parent: Instance, size: number, c: { [string]: any }, found: boolean?, compact: boolean?): Frame
	local info = Config.Creatures[c.id]
	local rarity = Config.Rarities[info.rarity]
	local isFound = found ~= false
	local f = new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = COL.tile, ZIndex = 4 }, parent)
	corner(f, 12)
	stroke(f, 3)
	grad(f, (if isFound then rarity.color else COL.tile):Lerp(COL.tile, 0.55), COL.panel)
	local vp = new("Frame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 5 }, f)
	viewport(vp, c.id, c.shiny == true, c.mut, not isFound)
	if isFound then
		local income = Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench)
		text(f, { Text = "$" .. fmt(income) .. "/s", Size = UDim2.new(1, -4, 0, if compact then 16 else 20), Position = UDim2.fromOffset(2, 2), TextColor3 = COL.money, ZIndex = 8, strokeT = 2 })
		local tag = Config.variantTag(c.size, c.mut, c.shiny, c.ench)
		if tag ~= "" then
			local mut = Config.mutation(c.mut)
			text(f, { Text = tag, Size = UDim2.new(1, -4, 0, if compact then 12 else 15), Position = UDim2.new(0, 2, 1, if compact then -14 else -18), TextColor3 = mut.color or COL.gold, ZIndex = 8, strokeT = 2 })
		end
	else
		text(f, { Text = "???", Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0.5, -11), ZIndex = 8 })
	end
	return f
end

-- Visor 3D de un huevo
local function eggViewport(parent: GuiObject, world: number, mut: string?): ViewportFrame
	local vf = new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(215, 215, 225),
		LightColor = WHITE, LightDirection = Vector3.new(-1, -1, 1), ZIndex = parent.ZIndex + 1,
	}, parent)
	local egg = EggModel.build(world, 1, mut)
	egg.Parent = vf
	local cam = new("Camera", { FieldOfView = 32 }, vf)
	vf.CurrentCamera = cam
	local h = egg:GetAttribute("Height") :: number
	cam.CFrame = CFrame.lookAt(Vector3.new(0, h * 0.55, -h * 2.2), Vector3.new(0, h * 0.5, 0))
	return vf
end

local function placeThing(kind: string, uid: number)
	sound(1.3, 0.4)
	task.spawn(function()
		local res = Remotes.func("Place"):InvokeServer(kind, uid)
		if res and res.ok then
			UI.toast(if kind == "egg" then "¡Huevo colocado!" else "¡Al prado!", nil, if kind == "egg" then "egg" else "paw")
		elseif res and res.msg then
			UI.toast(res.msg, COL.red1)
		end
	end)
end

-- Abajo: lo que tienes en la BOLSA sin colocar (huevos y criaturas). Tócalo para colocarlo.
local function rebuildHotbar()
	local data = State.data
	if not data then
		return
	end
	local eggs = {}
	for _, e in data.eggs or {} do
		if not e.placed then
			table.insert(eggs, e)
		end
	end
	local creatures = {}
	for _, c in sortedCreatures(data) do
		if not c.placed then
			table.insert(creatures, c)
		end
	end
	local parts = {}
	for _, e in eggs do
		table.insert(parts, "e" .. e.uid)
	end
	for i = 1, math.min(#creatures, 10) do
		table.insert(parts, "c" .. creatures[i].uid)
	end
	local key = table.concat(parts, ",")
	if key == hotbarKey then
		return
	end
	hotbarKey = key
	for _, ch in hotbar:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local order = 0
	-- huevos (agrupados por mundo y mutación)
	local groups, gorder = {}, {}
	for _, e in eggs do
		local k = e.world .. ":" .. tostring(e.mut) .. ":" .. tostring(e.size)
		if not groups[k] then
			groups[k] = { list = {}, world = e.world, mut = e.mut }
			table.insert(gorder, k)
		end
		table.insert(groups[k].list, e)
	end
	for _, k in gorder do
		local g = groups[k]
		order += 1
		local b = new("TextButton", { Name = "Egg" .. order, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(64, 64), BackgroundColor3 = COL.tile, LayoutOrder = order, ZIndex = 4 }, hotbar)
		corner(b, 12)
		stroke(b, 3)
		grad(b, Config.Worlds[g.world].color:Lerp(COL.tile, 0.5), COL.panel)
		local vp = new("Frame", { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 5 }, b)
		eggViewport(vp, g.world, g.mut)
		text(b, { Text = "x" .. #g.list, Size = UDim2.fromOffset(30, 18), Position = UDim2.new(1, -32, 0, 2), ZIndex = 8, TextXAlignment = Enum.TextXAlignment.Right, strokeT = 2 })
		text(b, { Text = "COLOCAR", Size = UDim2.new(1, -4, 0, 13), Position = UDim2.new(0, 2, 1, -15), ZIndex = 8, TextColor3 = COL.green1, strokeT = 2 })
		pressable(b, function()
			World.startPlacing(g.list[1])
		end)
	end
	for i = 1, math.min(#creatures, 10) do
		local c = creatures[i]
		order += 1
		local b = new("TextButton", { Name = "Creature" .. i, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 4 }, hotbar)
		creatureTile(b, 64, c, true, true)
		pressable(b, function()
			placeThing("creature", c.uid)
		end)
	end
end

local function buildHotbar()
	local g = new("ScreenGui", { Name = "Hotbar", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	hotbar = new("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(740, 66) }, g)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, hotbar)
	fitScale(hotbar, 900)
end

----------------------------------------------------------------------
-- Botón de acción
----------------------------------------------------------------------
local actionGui: ScreenGui
local actionBtn: TextButton
local actionLabel: TextLabel
local actionSub: TextLabel
local actionMode = ""
local actionIcon: Frame

local MODES = {
	conjure = { text = "CONJURAR", c1 = hex("d46bff"), c2 = hex("8a1fe0"), icon = "portal" },
	read = { text = "LEER", c1 = hex("ffd84a"), c2 = hex("f08a10"), icon = "book" },
	stop = { text = "PARAR", c1 = hex("ff7ab8"), c2 = hex("e0306e"), icon = "close" },
	hatch = { text = "ABRIR HUEVO", c1 = COL.green1, c2 = COL.green2, icon = "egg" },
}

local function doAction()
	if actionMode == "conjure" then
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
	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -96), Size = UDim2.fromOffset(280, 100) }, actionGui)
	fitScale(root, 900)
	actionBtn = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(260, 64), Position = UDim2.fromOffset(10, 0), BackgroundColor3 = WHITE, ZIndex = 3 }, root)
	corner(actionBtn, 32)
	stroke(actionBtn, 4)
	grad(actionBtn, MODES.conjure.c1, MODES.conjure.c2)
	-- brillo superior
	local shine = new("Frame", { Size = UDim2.new(1, -24, 0.35, 0), Position = UDim2.fromOffset(12, 5), BackgroundColor3 = WHITE, BackgroundTransparency = 0.7, ZIndex = 4 }, actionBtn)
	corner(shine, 20)
	actionLabel = text(actionBtn, { Text = "CONJURAR", Size = UDim2.new(1, -86, 0.72, 0), Position = UDim2.fromOffset(62, 9), ZIndex = 5, strokeT = 3.2 })
	actionIcon = icon(actionBtn, "portal", UDim2.fromOffset(78, 78), UDim2.new(0, 22, 0.5, -2), 6, Vector2.new(0.5, 0.5))
	local key = new("Frame", { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, -26, 0, -10), BackgroundColor3 = COL.panel2, ZIndex = 6 }, actionBtn)
	corner(key, 8)
	stroke(key, 2.5)
	text(key, { Text = "E", ZIndex = 7, strokeT = 0 })
	actionSub = text(root, { Text = "", Size = UDim2.fromOffset(280, 22), Position = UDim2.fromOffset(0, 70), strokeT = 2.4 })
	pressable(actionBtn, doAction)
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
		setIcon(actionIcon, m.icon)
		local g = actionBtn:FindFirstChildOfClass("UIGradient") :: UIGradient
		g.Color = ColorSequence.new(m.c1, m.c2)
		local s = actionBtn:FindFirstChild("Press") :: UIScale
		s.Scale = 0.6
		TweenService:Create(s, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

----------------------------------------------------------------------
-- Lectura: burbujas de multiplicador y contador
----------------------------------------------------------------------
local readGui: ScreenGui
local multFrame: Frame
local multLabel: TextLabel
local multSub: TextLabel
local lastMult = 1

local BUBBLE_COLORS = {
	[1.25] = { hex("7ee8ff"), hex("1f9bff") },
	[1.5] = { hex("8cff6a"), hex("1fb83a") },
	[2] = { hex("ffd84a"), hex("ff8a10") },
	[3] = { hex("ff7ae0"), hex("b21fff") },
}

local function multText(m: number): string
	if m >= 10 then
		return string.format("x%d", math.floor(m + 0.5))
	end
	return string.format("x%.1f", m)
end

local function onBubble(info: { [string]: any })
	if player:GetAttribute("Reading") ~= true then
		return
	end
	local cols = BUBBLE_COLORS[info.mult] or BUBBLE_COLORS[2]
	local d = 104 + (if info.mult >= 2 then 18 else 0) + (if info.mult >= 3 then 18 else 0)
	-- posición al azar en un anillo alrededor del centro de la pantalla (sin tapar el centro)
	local a = math.random() * math.pi * 2
	local rx, ry = 0.18 + math.random() * 0.14, 0.16 + math.random() * 0.12
	local px, py = 0.5 + math.cos(a) * rx, 0.45 + math.sin(a) * ry
	local b = new("TextButton", {
		Name = "Bubble", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(px, py),
		Size = UDim2.fromOffset(d, d), BackgroundColor3 = WHITE, ZIndex = 20,
	}, readGui)
	corner(b, 999)
	stroke(b, 3.5, WHITE)
	new("UIGradient", { Color = ColorSequence.new(cols[1], cols[2]), Rotation = 45 }, b)
	local hl = new("Frame", { Size = UDim2.fromScale(0.42, 0.24), Position = UDim2.fromScale(0.18, 0.12), BackgroundColor3 = WHITE, BackgroundTransparency = 0.45, Rotation = -25, ZIndex = 21 }, b)
	corner(hl, 999)
	text(b, { Text = "x" .. tostring(info.mult), Size = UDim2.fromScale(0.78, 0.5), Position = UDim2.fromScale(0.11, 0.26), ZIndex = 22, strokeT = 3 })
	-- anillo que se vacía (tiempo que queda)
	local timer = new("UIStroke", { Thickness = 5, Color = cols[1], Transparency = 0.1 }, new("Frame", {
		Size = UDim2.new(1, 14, 1, 14), Position = UDim2.fromOffset(-7, -7), BackgroundTransparency = 1, ZIndex = 19,
	}, b))
	corner(timer.Parent :: Instance, 999)
	local sc = new("UIScale", { Scale = 0 }, b)
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	Sounds.play("star", 0.25, 1.4 + info.mult * 0.1)
	local born = os.clock()
	local life = info.life or 3
	local popped = false
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - born
		if not b.Parent then
			conn:Disconnect()
			return
		end
		-- flota y se balancea
		b.Position = UDim2.fromScale(px + math.sin(t * 2.3 + a) * 0.008, py - t * 0.012 + math.sin(t * 3.1) * 0.006)
		b.Rotation = math.sin(t * 2) * 6
		timer.Transparency = 0.1 + (t / life) * 0.9
		if t > life and not popped then
			popped = true
			TweenService:Create(sc, TweenInfo.new(0.2), { Scale = 0 }):Play()
			task.delay(0.22, function()
				b:Destroy()
			end)
		end
	end)
	b.Activated:Connect(function()
		if popped then
			return
		end
		popped = true
		-- estalla en el sitio
		TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Scale = 1.6 }):Play()
		for _, d2 in b:GetDescendants() do
			if d2:IsA("TextLabel") then
				TweenService:Create(d2, TweenInfo.new(0.18), { TextTransparency = 1 }):Play()
			elseif d2:IsA("UIStroke") then
				TweenService:Create(d2, TweenInfo.new(0.18), { Transparency = 1 }):Play()
			end
		end
		TweenService:Create(b, TweenInfo.new(0.18), { BackgroundTransparency = 1 }):Play()
		-- chispas de interfaz
		for k = 1, 10 do
			local ang = k / 10 * math.pi * 2
			local s = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(12, 12), Position = b.Position, BackgroundColor3 = cols[1], ZIndex = 23 }, readGui)
			corner(s, 999)
			TweenService:Create(s, TweenInfo.new(0.45, Enum.EasingStyle.Quart), {
				Position = b.Position + UDim2.fromOffset(math.cos(ang) * 90, math.sin(ang) * 90), Size = UDim2.fromOffset(0, 0),
			}):Play()
			task.delay(0.5, function()
				s:Destroy()
			end)
		end
		task.delay(0.2, function()
			b:Destroy()
		end)
		task.spawn(function()
			local res = Remotes.func("Pop"):InvokeServer(info.id)
			if res and res.ok then
				World.pulseAura()
				Sounds.play("pop", 0.8, 0.9 + math.min(res.mult, 15) * 0.04)
				Fx.shakePlayer(0.25 + math.min(res.mult, 25) * 0.03, 0.35)
				if res.capped then
					UI.toast("¡MULTIPLICADOR AL MÁXIMO! " .. multText(res.mult), hex("ff5ad6"))
				end
			end
		end)
	end)
end

local function buildReading()
	readGui = new("ScreenGui", { Name = "Reading", ResetOnSpawn = false, DisplayOrder = 10, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	multFrame = new("Frame", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -30, 0.36, 0), Size = UDim2.fromOffset(300, 110), BackgroundTransparency = 1, Visible = false }, readGui)
	fitScale(multFrame, 900)
	multLabel = text(multFrame, { Text = "x1.0", Size = UDim2.fromOffset(300, 74), TextColor3 = hex("ffe14a"), strokeT = 4 })
	new("UIGradient", { Color = ColorSequence.new(hex("fff7a0"), hex("ff9a1f")), Rotation = 90 }, multLabel)
	multSub = text(multFrame, { Text = "MANÁ", Size = UDim2.fromOffset(300, 28), Position = UDim2.fromOffset(0, 74), strokeT = 2.6 })
	Remotes.event("Bubble").OnClientEvent:Connect(onBubble)
end

local function updateReading()
	local reading = player:GetAttribute("Reading") == true
	multFrame.Visible = reading
	if not reading then
		lastMult = 1
		return
	end
	local m = (player:GetAttribute("ManaMult") :: number?) or 1
	local data = State.data
	multLabel.Text = multText(m)
	multSub.Text = string.format("+%s maná/s · toca las burbujas", fmt((data and data.manaRate or 1) * m))
	if m > lastMult + 0.01 then
		-- ¡sube! el número salta y tiembla
		local s = multLabel:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, multLabel)
		;(s :: UIScale).Scale = 1.6
		TweenService:Create(s :: UIScale, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
	end
	lastMult = m
	local heat = math.clamp((m - 1) / (Config.Book.maxMult - 1), 0, 1)
	multLabel.Rotation = math.sin(os.clock() * 30) * heat * 4
end

----------------------------------------------------------------------
-- Ventanas
----------------------------------------------------------------------
local shopList: ScrollingFrame
local bagList: ScrollingFrame
local indexList: ScrollingFrame

local function window(name: string, title: string, iconKey: string, height: number?): (ScreenGui, ScrollingFrame)
	local g = new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = 20, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local root = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(660, height or 470), BackgroundColor3 = COL.panel, ZIndex = 2 }, g)
	corner(root, 16)
	stroke(root, 4)
	fitScale(root, 820)
	local head = new("Frame", { Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = WHITE, ZIndex = 3 }, root)
	corner(head, 16)
	grad(head, COL.head1, COL.head2, 0)
	new("Frame", { Size = UDim2.new(1, 0, 0, 16), Position = UDim2.new(0, 0, 1, -16), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 3 }, head):FindFirstChild("x")
	local fill = head:FindFirstChildOfClass("Frame") :: Frame
	grad(fill, COL.head1, COL.head2, 0)
	-- icono grande que sobresale por arriba a la izquierda
	if iconKey == "wand" then
		local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromOffset(78, 78), Position = UDim2.fromOffset(4, -20), ZIndex = 6 }, head)
		wandViewport(holder, 7, -40)
	else
		icon(head, iconKey, UDim2.fromOffset(74, 74), UDim2.fromOffset(6, -18), 6)
	end
	text(head, { Text = title, Size = UDim2.new(1, -170, 0, 38), Position = UDim2.fromOffset(90, 9), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5, strokeT = 3 })
	local close = new("ImageButton", { Image = "", BackgroundTransparency = 1, AutoButtonColor = false, Size = UDim2.fromOffset(58, 58), Position = UDim2.new(1, -46, 0, -14), ZIndex = 6 }, head)
	icon(close, "close", UDim2.fromScale(1, 1), UDim2.new(), 7)
	pressable(close, function()
		g.Enabled = false
	end)
	local list = new("ScrollingFrame", {
		Size = UDim2.new(1, -24, 1, -72), Position = UDim2.fromOffset(12, 64), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, ScrollBarImageColor3 = COL.head1, AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(), ZIndex = 3,
	}, root)
	-- aparece con rebote
	g:GetPropertyChangedSignal("Enabled"):Connect(function()
		if g.Enabled then
			local fit = root:FindFirstChild("Fit") :: UIScale
			local target = fit.Scale
			fit.Scale = target * 0.6
			TweenService:Create(fit, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = target }):Play()
		end
	end)
	screens[name] = g
	return g, list
end

local function clear(list: ScrollingFrame)
	for _, c in list:GetChildren() do
		if not c:IsA("UIListLayout") and not c:IsA("UIGridLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
end

local function greenButton(parent: Instance, label: string, size: UDim2, pos: UDim2, enabled: boolean, fn: () -> (), iconKey: string?): TextButton
	local b = new("TextButton", { Text = "", AutoButtonColor = false, Size = size, Position = pos, BackgroundColor3 = WHITE, ZIndex = 6 }, parent)
	corner(b, 10)
	stroke(b, 3)
	grad(b, if enabled then COL.green1 else hex("8a8a9a"), if enabled then COL.green2 else hex("555566"))
	if iconKey then
		local h = size.Y.Offset
		icon(b, iconKey, UDim2.fromOffset(h + 6, h + 6), UDim2.new(0, 4 + h / 2, 0.5, 0), 8, Vector2.new(0.5, 0.5))
		text(b, { Text = label, Size = UDim2.new(1, -(h + 16), 1, -8), Position = UDim2.fromOffset(h + 8, 4), ZIndex = 7, strokeT = 2.6 })
	else
		text(b, { Text = label, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4), ZIndex = 7, strokeT = 2.6 })
	end
	pressable(b, fn)
	return b
end

-- Tienda de Robux (los productos hay que crearlos en Roblox; mientras, "Próximamente")
local function rebuildShop()
	clear(shopList)
	if not shopList:FindFirstChildOfClass("UIListLayout") then
		new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, shopList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }, shopList)
	end
	for i, item in Config.RobuxShop do
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 84), BackgroundColor3 = COL.tile, LayoutOrder = i, ZIndex = 4 }, shopList)
		corner(row, 12)
		stroke(row, 3)
		grad(row, COL.tileHi, COL.tile)
		local iconBox = new("Frame", { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = COL.panel, ZIndex = 5 }, row)
		corner(iconBox, 10)
		stroke(iconBox, 2.5)
		grad(iconBox, COL.tileHi:Lerp(WHITE, 0.1), COL.panel)
		icon(iconBox, item.icon, UDim2.fromOffset(74, 74), UDim2.fromScale(0.5, 0.5), 6, Vector2.new(0.5, 0.5))
		text(row, { Text = item.name, Size = UDim2.new(1, -300, 0, 30), Position = UDim2.fromOffset(88, 12), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		text(row, { Text = item.description, Size = UDim2.new(1, -300, 0, 22), Position = UDim2.fromOffset(88, 46), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = hex("cfd3ff"), ZIndex = 6, strokeT = 2 })
		local ready = (item.productId or 0) > 0
		greenButton(row, if ready then tostring(item.robux) else "Pronto", UDim2.fromOffset(180, 54), UDim2.new(1, -194, 0, 15), ready, function()
			if ready then
				local MPS = game:GetService("MarketplaceService")
				if item.gamepass then
					MPS:PromptGamePassPurchase(player, item.productId)
				else
					MPS:PromptProductPurchase(player, item.productId)
				end
			end
		end, if ready then "robux" else nil)
	end
end

-- Mejora de un cartel del recinto (se abre al tocar el cartel)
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
	local row = new("Frame", { Size = UDim2.new(1, -10, 0, 150), BackgroundColor3 = COL.tile, ZIndex = 4 }, upgradeList)
	corner(row, 12)
	stroke(row, 3)
	grad(row, COL.tileHi, COL.tile)
	local iconBox = new("Frame", { Size = UDim2.fromOffset(90, 90), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = COL.panel, ZIndex = 5 }, row)
	corner(iconBox, 12)
	stroke(iconBox, 2.5)
	grad(iconBox, COL.tileHi:Lerp(WHITE, 0.1), COL.panel)
	icon(iconBox, u.icon, UDim2.fromOffset(100, 100), UDim2.fromScale(0.5, 0.5), 6, Vector2.new(0.5, 0.5))
	text(row, { Text = u.name .. "  ·  Nivel " .. lvl .. " / " .. u.maxLevel, Size = UDim2.new(1, -130, 0, 34), Position = UDim2.fromOffset(116, 14), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
	text(row, { Text = u.description, Size = UDim2.new(1, -130, 0, 24), Position = UDim2.fromOffset(116, 54), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = hex("cfd3ff"), ZIndex = 6, strokeT = 2 })
	-- barra de nivel
	local barBg = new("Frame", { Size = UDim2.new(1, -130, 0, 14), Position = UDim2.fromOffset(116, 88), BackgroundColor3 = COL.panel, ZIndex = 6 }, row)
	corner(barBg, 7)
	stroke(barBg, 2)
	local fill = new("Frame", { Size = UDim2.fromScale(lvl / u.maxLevel, 1), BackgroundColor3 = COL.green1, ZIndex = 7 }, barBg)
	corner(fill, 7)
	if maxed then
		greenButton(row, "¡MÁXIMO!", UDim2.fromOffset(220, 40), UDim2.new(0.5, -110, 1, -48), false, function() end)
	else
		greenButton(row, "MEJORAR  $" .. fmt(cost), UDim2.fromOffset(280, 40), UDim2.new(0.5, -140, 1, -48), data.coins >= cost, function()
			local res = Remotes.func("Buy"):InvokeServer(key)
			if res and res.ok then
				UI.toast("¡" .. u.name .. " mejorado a nivel " .. (lvl + 1) .. "!", nil, "upgrade")
				Sounds.play("levelup", 0.8)
				Sounds.play("coin", 0.6)
			elseif res and res.msg then
				UI.toast(res.msg, COL.red1)
			end
		end, "upgrade")
	end
end

-- Tienda de VENDER: vender criaturas (por su dinero x400)
local sellList: ScrollingFrame
local function rebuildSell()
	local data = State.data
	if not data then
		return
	end
	clear(sellList)
	if not sellList:FindFirstChildOfClass("UIGridLayout") then
		new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 152), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, sellList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, sellList)
	end
	local list = sortedCreatures(data)
	-- primero las de la bolsa (las que no están en el prado), de menos a más valiosas
	table.sort(list, function(a, b)
		if (a.placed == true) ~= (b.placed == true) then
			return not a.placed
		end
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut, a.ench) < Config.creatureIncome(b.id, b.shiny, b.size, b.mut, b.ench)
	end)
	local bagTotal, bagN = 0, 0
	for _, c in list do
		if not c.placed then
			bagTotal += Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench) * Config.SellSeconds
			bagN += 1
		end
	end
	local first = new("Frame", { BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 4 }, sellList)
	local allBtn = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(112, 100), BackgroundColor3 = WHITE, ZIndex = 6 }, first)
	corner(allBtn, 10)
	stroke(allBtn, 3)
	grad(allBtn, COL.red1, COL.red2)
	icon(allBtn, "sell", UDim2.fromOffset(58, 58), UDim2.new(0.5, 0, 0, 2), 8, Vector2.new(0.5, 0))
	text(allBtn, { Text = "VENDER TODO\n$" .. fmt(bagTotal), Size = UDim2.new(1, -10, 0, 38), Position = UDim2.new(0, 5, 1, -42), ZIndex = 7, strokeT = 2.4 })
	pressable(allBtn, function()
		if bagN == 0 then
			UI.toast("No tienes criaturas en la bolsa", COL.red1)
			return
		end
		local total = 0
		for _, c in list do
			if not c.placed then
				local res = Remotes.func("Sell"):InvokeServer(c.uid)
				if res and res.ok then
					total += res.value
				end
			end
		end
		UI.toast("+$" .. fmt(total) .. " por vender", nil, "cash")
		Sounds.play("coin", 0.9)
	end)
	text(first, { Text = "Las del prado no se venden solas", Size = UDim2.fromOffset(112, 40), Position = UDim2.fromOffset(0, 106), ZIndex = 6, strokeT = 2, TextColor3 = hex("cfd3ff") })
	for i = 1, math.min(#list, 80) do
		local c = list[i]
		local cell = new("Frame", { BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 4 }, sellList)
		local tile = creatureTile(cell, 112, c, true)
		if c.placed then
			text(tile, { Text = "EN EL PRADO", Size = UDim2.new(1, -6, 0, 14), Position = UDim2.new(0, 3, 0, 22), TextColor3 = COL.green1, ZIndex = 9, strokeT = 2 })
		end
		local value = Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench) * Config.SellSeconds
		local b = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(112, 32), Position = UDim2.fromOffset(0, 118), BackgroundColor3 = WHITE, ZIndex = 6 }, cell)
		corner(b, 8)
		stroke(b, 2.5)
		grad(b, COL.red1, COL.red2)
		text(b, { Text = "VENDER $" .. fmt(value), Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), ZIndex = 7, strokeT = 2 })
		pressable(b, function()
			local res = Remotes.func("Sell"):InvokeServer(c.uid)
			if res and res.ok then
				UI.toast("+$" .. fmt(res.value) .. " por vender", nil, "cash")
				Sounds.play("coin", 0.8)
			elseif res and res.msg then
				UI.toast(res.msg, COL.red1)
			end
		end)
	end
end

-- Tienda de VARITAS: catálogo, cada una más cara y con más suerte
local wandList: ScrollingFrame
local function rebuildWands()
	local data = State.data
	if not data then
		return
	end
	clear(wandList)
	if not wandList:FindFirstChildOfClass("UIListLayout") then
		new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, wandList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }, wandList)
	end
	for i, w in Config.Wands do
		local owned = data.wands and data.wands[tostring(i)]
		local equipped = data.wand == i
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 78), BackgroundColor3 = COL.tile, LayoutOrder = i, ZIndex = 4 }, wandList)
		corner(row, 12)
		stroke(row, 3)
		grad(row, w.color:Lerp(COL.tile, 0.65), COL.tile)
		-- la varita de verdad (de cuadritos) en 3D
		local box = new("Frame", { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(6, 4), BackgroundColor3 = COL.panel, ZIndex = 5 }, row)
		corner(box, 10)
		stroke(box, 2.5)
		grad(box, w.color:Lerp(COL.panel, 0.55), COL.panel)
		wandViewport(box, i)
		text(row, { Text = w.name, Size = UDim2.new(1, -320, 0, 30), Position = UDim2.fromOffset(88, 10), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 6 })
		icon(row, "luck2", UDim2.fromOffset(26, 26), UDim2.fromOffset(88, 42), 6)
		text(row, { Text = string.format("Suerte x%.2f", w.luck), Size = UDim2.new(1, -350, 0, 22), Position = UDim2.fromOffset(118, 44), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.green1, ZIndex = 6, strokeT = 2 })
		local label = if equipped then "EQUIPADA" elseif owned then "EQUIPAR" else "$" .. fmt(w.price)
		greenButton(row, label, UDim2.fromOffset(190, 50), UDim2.new(1, -204, 0, 14), not equipped and (owned or data.coins >= w.price), function()
			if equipped then
				return
			end
			local res = Remotes.func("Wand"):InvokeServer(i)
			if res and res.ok then
				UI.toast(if owned then w.name .. " equipada" else "¡Has comprado la " .. w.name .. "!", nil, "portal")
				Sounds.play(if owned then "click" else "levelup", 0.8)
			elseif res and res.msg then
				UI.toast(res.msg, COL.red1)
			end
		end, if equipped or owned then nil else "cash")
	end
end

local function rebuildBag()
	local data = State.data
	if not data then
		return
	end
	clear(bagList)
	if not bagList:FindFirstChildOfClass("UIGridLayout") then
		new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 152), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, bagList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4) }, bagList)
	end
	local list = sortedCreatures(data)
	local placedN = 0
	for _, c in list do
		if c.placed then
			placedN += 1
		end
	end
	-- primera celda: botón de equipar las mejores
	local first = new("Frame", { BackgroundTransparency = 1, LayoutOrder = 0, ZIndex = 4 }, bagList)
	greenButton(first, "EQUIPAR LOS MEJORES", UDim2.fromOffset(112, 90), UDim2.fromOffset(0, 0), #list > 0, function()
		local res = Remotes.func("EquipBest"):InvokeServer()
		if res and res.ok then
			UI.toast("¡Las mejores al prado!", nil, "paw")
			sound(1.5, 0.5)
		end
	end)
	text(first, { Text = string.format("En el prado: %d/%d", placedN, data.pedestals or 4), Size = UDim2.fromOffset(112, 40), Position = UDim2.fromOffset(0, 100), ZIndex = 6, strokeT = 2 })
	if #list == 0 then
		local e = text(bagList, { Text = "Conjura en el PORTAL y abre tus huevos", Size = UDim2.fromOffset(400, 40), ZIndex = 5 })
		e.LayoutOrder = 1
		return
	end
	for i = 1, math.min(#list, 80) do
		local c = list[i]
		local cell = new("Frame", { BackgroundTransparency = 1, LayoutOrder = i, ZIndex = 4 }, bagList)
		local tile = creatureTile(cell, 112, c, true)
		if c.placed then
			text(tile, { Text = "EN EL PRADO", Size = UDim2.new(1, -6, 0, 14), Position = UDim2.new(0, 3, 0, 22), TextColor3 = COL.green1, ZIndex = 9, strokeT = 2 })
		end
		local tog = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(112, 32), Position = UDim2.fromOffset(0, 116), BackgroundColor3 = WHITE, ZIndex = 6 }, cell)
		corner(tog, 8)
		stroke(tog, 2.5)
		if c.placed then
			grad(tog, hex("9aa0c8"), hex("5a6088"))
		else
			grad(tog, COL.green1, COL.green2)
		end
		text(tog, { Text = if c.placed then "GUARDAR" else "COLOCAR", Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), ZIndex = 7, strokeT = 2 })
		pressable(tog, function()
			if c.placed then
				Remotes.func("Unplace"):InvokeServer(c.uid)
			else
				placeThing("creature", c.uid)
			end
		end)
	end
end

local function rebuildIndex()
	local data = State.data
	if not data then
		return
	end
	clear(indexList)
	if not indexList:FindFirstChildOfClass("UIListLayout") then
		new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, indexList)
		new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 10) }, indexList)
	end
	local total, found = 0, 0
	local order = 0
	for wi, w in Config.Worlds do
		local ids = {}
		for id in w.spawns do
			table.insert(ids, id)
		end
		table.sort(ids, function(a, b)
			return Config.Rarities[Config.Creatures[a].rarity].order < Config.Rarities[Config.Creatures[b].rarity].order
		end)
		local wf = 0
		for _, id in ids do
			if data.discovered[id] then
				wf += 1
			end
		end
		order += 1
		local head = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = WHITE, LayoutOrder = order, ZIndex = 4 }, indexList)
		corner(head, 10)
		stroke(head, 3)
		grad(head, w.color, w.color:Lerp(BLACK, 0.45), 0)
		local done = data.claimed and data.claimed[tostring(wi)]
		local reward = Config.WorldReward
		text(head, {
			Text = string.format("Mundo %d · %s   (%d/%d)", wi, w.name, wf, #ids) .. (if done then "   COMPLETADO" else "   Premio: $" .. fmt(reward.coins[wi] or 0) .. " y +" .. math.floor(reward.incomeBonus * 100) .. "% de dinero"),
			Size = UDim2.new(1, -70, 1, -10), Position = UDim2.fromOffset(12, 5), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 5,
		})
		icon(head, if done then "trophy" else "gift", UDim2.fromOffset(46, 46), UDim2.new(1, -52, 0.5, 0), 6, Vector2.new(0, 0.5))
		order += 1
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundTransparency = 1, LayoutOrder = order, ZIndex = 4 }, indexList)
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10) }, row)
		for _, id in ids do
			local isF = data.discovered[id] == true
			local cell = new("Frame", { Size = UDim2.fromOffset(100, 120), BackgroundTransparency = 1, ZIndex = 4 }, row)
			creatureTile(cell, 100, { id = id }, isF)
			local rarity = Config.Rarities[Config.Creatures[id].rarity]
			text(cell, { Text = if isF then Config.Creatures[id].name else rarity.name, Size = UDim2.fromOffset(100, 18), Position = UDim2.fromOffset(0, 102), TextColor3 = if isF then WHITE else rarity.color, ZIndex = 6, strokeT = 2 })
			total += 1
			if isF then
				found += 1
			end
		end
	end
	local _ = total + found
end

local function buildWindows()
	local _, s = window("Shop", "Tienda", "robux")
	shopList = s
	local _, b = window("Bag", "Animales", "paw")
	bagList = b
	local _, ix = window("Index", "Índice de animales", "book")
	indexList = ix
	local _, up = window("Upgrade", "Mejorar", "upgrade", 240)
	upgradeList = up
	local _, sl = window("Sell", "Vender", "sell")
	sellList = sl
	local _, wl = window("Wands", "Varitas", "wand")
	wandList = wl
	local builders = { Shop = rebuildShop, Bag = rebuildBag, Index = rebuildIndex, Upgrade = rebuildUpgrade, Sell = rebuildSell, Wands = rebuildWands }
	for name, g in screens do
		g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if g.Enabled then
				Sounds.play("pop", 0.6, 1.1)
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
		if screens[kind] and not screens[kind].Enabled then
			openScreen(kind)
		end
	end)
	State.Changed:Connect(function()
		for name, g in screens do
			if g.Enabled and name ~= "Index" then
				builders[name]()
			end
		end
	end)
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
		Attachment1 = att1, FaceCamera = true, Width0 = 1.2, Width1 = 1.2, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(hex("FFE600")), Transparency = NumberSequence.new(0.2), Segments = 1, Enabled = false,
		Texture = Fx.SPARK, TextureSpeed = 3, TextureLength = 4, TextureMode = Enum.TextureMode.Wrap,
	}, targetPart)
end

local function guide(msg: string, target: Vector3?, iconKey: string?)
	hintLabel.Text = msg
	hintIcon.Visible = msg ~= "" and iconKey ~= nil
	if iconKey then
		setIcon(hintIcon, iconKey)
	end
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
local function hasBagEgg(data: { [string]: any }): boolean
	for _, e in data.eggs or {} do
		if not e.placed then
			return true
		end
	end
	return false
end

local function placedEggCount(data: { [string]: any }): number
	local n = 0
	for _, e in data.eggs or {} do
		if e.placed then
			n += 1
		end
	end
	return n
end

local function update(dt: number)
	local data = State.data
	local busy = PortalController.isBusy() or Hatch.isBusy()
	local coins = (player:GetAttribute("Coins") :: number?) or (data and data.coins) or 0
	local mana = (player:GetAttribute("Mana") :: number?) or (data and data.mana) or 0
	local reading = player:GetAttribute("Reading") == true
	-- el dinero sube rodando
	shownCoins += (coins - shownCoins) * math.min(1, dt * 8)
	if math.abs(coins - shownCoins) < 1 then
		shownCoins = coins
	end
	coinsLabel.Text = "$" .. fmt(shownCoins)
	coinsSub.Text = "+$" .. fmt((player:GetAttribute("Income") :: number?) or 0) .. "/s" .. (if data and (data.worldBonus or 1) > 1 then string.format("  (x%.2f mundos)", data.worldBonus) else "")
	manaLabel.Text = fmt(mana)
	local m = (player:GetAttribute("ManaMult") :: number?) or 1
	manaSub.Text = if reading and data then string.format("+%s/s leyendo (%s)", fmt(data.manaRate * m), multText(m)) else "Fuerza mágica"
	if data then
		local placedE, bagE = 0, 0
		for _, e in data.eggs or {} do
			if e.placed then
				placedE += 1
			else
				bagE += 1
			end
		end
		eggsLabel.Text = string.format("%d/%d", placedE, data.incubators or 2)
		eggsSub.Text = string.format("en nidos · bolsa %d/%d", bagE, data.bagEggs or 24)
	end
	updateReading()

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else Vector3.zero
	local nearPortal = Config.inCastZone(pos)
	local seat = World.mySeat()
	local nearBook = seat ~= nil and (pos - seat.Position).Magnitude < 13
	local nearEgg = World.nearReadyEgg()

	local mode = ""
	if not busy then
		if reading then
			mode = "stop"
		elseif nearEgg then
			mode = "hatch"
		elseif nearPortal then
			mode = "conjure"
		elseif nearBook then
			mode = "read"
		end
	end
	setMode(mode)
	actionGui.Enabled = mode ~= ""
	if mode == "conjure" and data then
		actionSub.Text = string.format("Récord: mundo %d · ¡para la barra arriba del todo!", math.max(1, data.bestWorld or 0))
	elseif mode == "stop" then
		actionSub.Text = "Toca las burbujas para multiplicar"
	elseif mode == "read" then
		actionSub.Text = "Siéntate: ganas maná (también AFK)"
	elseif mode == "hatch" then
		actionSub.Text = "¿Qué saldrá?"
	end

	if busy then
		hintFrame.Visible = false
		beam.Enabled = false
		return
	end
	hintFrame.Visible = true
	local ready, eggModel = World.readyEggs()
	if not data then
		guide("", nil)
	elseif ready > 0 and not reading then
		guide("¡Huevo listo! Ábrelo en tu recinto", if eggModel then eggModel:GetPivot().Position + Vector3.new(0, 3, 0) else nil, "egg")
	elseif not reading and #(data.creatures or {}) > 0 and (data.income or 0) <= 0 then
		guide("Toca tu criatura abajo para soltarla en el prado", nil, "paw")
	elseif not reading and hasBagEgg(data) and placedEggCount(data) < (data.incubators or 2) then
		guide("Toca el huevo de abajo y déjalo en el suelo de tu recinto", nil, "egg")
	elseif reading then
		guide("", nil)
	elseif (data.totalConjured or 0) == 0 and mana < 10 then
		guide("Siéntate en tu máquina de lectura a por maná", if seat then seat.Position + Vector3.new(0, 2, 0) else nil, "book")
	else
		guide(if (data.totalConjured or 0) < 3 then "Ve a la línea de lanzamiento y conjura un huevo" else "", if (data.totalConjured or 0) < 3 then CAST_SPOT else nil, "portal")
	end
end

function UI.init()
	toastGui = new("ScreenGui", { Name = "Toasts", ResetOnSpawn = false, DisplayOrder = 60 }, playerGui)
	toastStack = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.fromOffset(600, 200), BackgroundTransparency = 1 }, toastGui)
	new("UIListLayout", { HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 6) }, toastStack)
	buildHud()
	buildHotbar()
	buildAction()
	buildReading()
	buildWindows()
	buildGuide()
	rebuildHotbar()
	Remotes.event("Reward").OnClientEvent:Connect(function(r)
		local w = Config.Worlds[r.world]
		UI.toast(string.format("¡MUNDO %d COMPLETADO! +$%s y dinero x%.2f", r.world, fmt(r.coins), r.bonus), w and w.color or COL.gold, "trophy")
		sound(1, 0.8)
		Fx.shakePlayer(0.5, 0.5)
	end)
	PortalController.setToast(UI.toast)
	World.setToast(UI.toast)
	State.Changed:Connect(function()
		rebuildHotbar()
	end)
	RunService.RenderStepped:Connect(update)
end

return UI
