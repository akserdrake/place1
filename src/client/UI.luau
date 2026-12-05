--!strict
-- Interfaz con el kit Folk Stud UI (hoja blanca con studs, bordes negros, colores vivos):
--   · Arriba: monedas y maná (fuerza), y una pista de qué hacer ahora con una línea guía.
--   · Izquierda: Tienda, Criaturas e Índice.
--   · Abajo: el botón de acción según dónde estés (CONJURAR / LEER / CANALIZAR).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContextActionService = game:GetService("ContextActionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local Folk = require(ReplicatedStorage.Shared.FolkStudUI)
local State = require(script.Parent.State)
local PortalController = require(script.Parent.PortalController)
local World = require(script.Parent.World)

local K = Folk.kit
local C = Folk.COLOR
local hex = Color3.fromHex
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

local UI = {}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local PORTAL_POS = Vector3.new(0, 15, 0)
local BOOK_POS = Vector3.new(0, 0, -128)

local BACK = TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local QUICK = TweenInfo.new(0.07, Enum.EasingStyle.Quad)

-- hover y pulsación con el mismo tacto que el kit, para botones creados después de M.live
local function pressable(b: TextButton, fn: () -> ())
	local pop = b:FindFirstChild("Pop") :: UIScale
	b.MouseEnter:Connect(function()
		TweenService:Create(pop, BACK, { Scale = 1.06 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(pop, BACK, { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(pop, QUICK, { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(pop, BACK, { Scale = 1.06 }):Play()
	end)
	b.Activated:Connect(fn)
end

local function fmt(n: number): string
	return Config.formatNumber(n)
end

----------------------------------------------------------------------
-- Toast
----------------------------------------------------------------------
local toastGui: ScreenGui
function UI.toast(msg: string, color: Color3?)
	local holder = K.new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 1, -250), Size = UDim2.fromOffset(10, 10) }, toastGui)
	local l = K.text(holder, "Toast", msg, 5, 5, 30, 5, color or WHITE)
	local sc = K.new("UIScale", { Scale = 0.3 }, holder)
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(2.2, function()
		TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 }):Play()
		task.delay(0.25, function()
			holder:Destroy()
		end)
	end)
	local _ = l
end

----------------------------------------------------------------------
-- Barra de arriba: monedas y maná
----------------------------------------------------------------------
local coinsLabel: TextLabel
local coinsSub: TextLabel
local manaLabel: TextLabel
local manaSub: TextLabel
local hintLabel: TextLabel

local function pill(parent: Instance, name: string, x: number, w: number, pal: { Color3 }, icon: string): (TextLabel, TextLabel)
	K.shadow(parent, name, x, 0, w, 64, 16, 1)
	local f = K.rect(parent, name, x, 0, w, 64, 16, 2, pal[3])
	K.ink(f, 4)
	local face = K.rect(f, "Face", 0, 0, w, 58, 15, 2)
	K.grad(face, pal[1], pal[2])
	K.studs(face, Vector2.new(48, 48), 0.72, 15)
	K.text(f, "Icon", icon, 34, 29, 36, 5)
	local main = K.text(f, "Value", "0", 64, 22, 30, 5, WHITE, "left")
	local sub = K.text(f, "Sub", "", 64, 47, 17, 5, WHITE, "left")
	return main, sub
end

local function buildTop()
	local gui = K.new("ScreenGui", { Name = "TopBar", ResetOnSpawn = false, IgnoreGuiInset = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local root = K.new("Frame", { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(560, 130) }, gui)
	local fit = K.new("UIScale", { Name = "Fit" }, root)
	coinsLabel, coinsSub = pill(root, "Coins", 0, 270, C.gold, "💰")
	manaLabel, manaSub = pill(root, "Mana", 290, 270, C.purple, "🔮")
	hintLabel = K.text(root, "Hint", "", 280, 100, 26, 5, hex("FFE600"))
	local function doFit()
		local v = workspace.CurrentCamera.ViewportSize
		fit.Scale = math.clamp(math.min(v.X / 700, v.Y / 900), 0.55, 1)
	end
	doFit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
	return gui
end

----------------------------------------------------------------------
-- Botón de acción (abajo en el centro)
----------------------------------------------------------------------
local actionGui: ScreenGui
local actionBtn: TextButton
local actionLabel: TextLabel
local actionSub: TextLabel
local stopBtn: TextButton
local actionMode = ""
local channelAcc = 0

local MODES = {
	conjure = { text = "CONJURAR", pal = C.purple },
	read = { text = "LEER", pal = C.gold },
	channel = { text = "CANALIZAR", pal = C.amber },
}

local function setActionColors(pal: { Color3 })
	actionBtn.BackgroundColor3 = pal[3]
	local face = actionBtn:FindFirstChild("Face") :: Frame
	local g = face:FindFirstChildOfClass("UIGradient") :: UIGradient
	g.Color = ColorSequence.new(pal[1], pal[2])
end

local function doAction()
	if actionMode == "conjure" then
		task.spawn(PortalController.conjure)
	elseif actionMode == "read" then
		task.spawn(World.startReading)
	elseif actionMode == "channel" then
		Remotes.event("Channel"):FireServer()
		World.pulseAura()
		channelAcc += 1
	end
end

local function buildAction()
	actionGui = K.new("ScreenGui", { Name = "Action", ResetOnSpawn = false, DisplayOrder = 9, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	local root = K.new("Frame", { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.fromOffset(320, 140) }, actionGui)
	local fit = K.new("UIScale", { Name = "Fit" }, root)
	K.shadow(root, "Action", 10, 10, 300, 96, 20, 1)
	actionBtn = K.button(root, "Action", 10, 10, 300, 96, 20, C.purple, 3, { lip = 7, studs = 0.6 })
	actionLabel = K.text(actionBtn, "Label", "CONJURAR", 150, 42, 46, actionBtn.ZIndex + 2)
	actionSub = K.text(root, "Sub", "", 160, 126, 19, 5)
	K.text(actionBtn, "Key", "E", 278, 14, 20, actionBtn.ZIndex + 3, hex("FFE600"))
	stopBtn = K.button(root, "Stop", 300, -8, 48, 50, 12, C.red, 6, { plain = true })
	K.text(stopBtn, "X", "X", 24, 23, 36, 7)
	pressable(actionBtn, doAction)
	pressable(stopBtn, function()
		task.spawn(World.stopReading)
	end)
	ContextActionService:BindAction("AccionPrincipal", function(_, state)
		if state == Enum.UserInputState.Begin and actionGui.Enabled and actionMode ~= "" and actionMode ~= "read" then
			doAction()
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonA)
	local function doFit()
		local v = workspace.CurrentCamera.ViewportSize
		fit.Scale = math.clamp(v.Y / 900, 0.6, 1)
	end
	doFit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
end

----------------------------------------------------------------------
-- Visor 3D de una criatura (para las fichas)
----------------------------------------------------------------------
local function viewport(parent: GuiObject, id: string, shiny: boolean, size: number, cx: number, cy: number, silhouette: boolean?): ViewportFrame
	local vf = K.new("ViewportFrame", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(cx, cy), Size = UDim2.fromOffset(size, size),
		Ambient = if silhouette then BLACK else Color3.fromRGB(210, 210, 220),
		LightColor = if silhouette then BLACK else WHITE,
		LightDirection = Vector3.new(-1, -1, 1), ZIndex = parent.ZIndex + 1,
	}, parent)
	local model = CreatureModel.build(id, shiny and not silhouette, 1)
	model:PivotTo(CFrame.Angles(0, math.rad(-35), 0))
	model.Parent = vf
	local cam = K.new("Camera", { FieldOfView = 35 }, vf)
	vf.CurrentCamera = cam
	local cf, ext = model:GetBoundingBox()
	local d = math.max(ext.X, ext.Y, ext.Z) * 1.9
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, ext.Y * 0.15, -d), cf.Position)
	return vf
end

----------------------------------------------------------------------
-- Barra de abajo a la derecha: tus criaturas que trabajan en el recinto y lo que ganan
----------------------------------------------------------------------
local hotbarRoot: Frame
local hotbarKey = ""
local function rebuildHotbar()
	local data = State.data
	if not data then
		return
	end
	local list = table.clone(data.creatures or {})
	table.sort(list, function(a, b)
		return Config.creatureIncome(a.id, a.shiny) > Config.creatureIncome(b.id, b.shiny)
	end)
	local n = math.min(#list, data.pedestals or 4, 8)
	local parts = {}
	for i = 1, n do
		table.insert(parts, list[i].id .. (if list[i].shiny then "*" else ""))
	end
	local key = table.concat(parts, ",")
	if key == hotbarKey then
		return
	end
	hotbarKey = key
	hotbarRoot:ClearAllChildren()
	local fit = K.new("UIScale", { Name = "Fit" }, hotbarRoot)
	local v = workspace.CurrentCamera.ViewportSize
	fit.Scale = math.clamp(v.Y / 900, 0.6, 1)
	local size, gap = 72, 8
	hotbarRoot.Size = UDim2.fromOffset(math.max(1, n) * (size + gap), size + 12)
	for i = 1, n do
		local c = list[i]
		local rarity = Config.Rarities[Config.Creatures[c.id].rarity]
		local x = (i - 1) * (size + gap)
		K.shadow(hotbarRoot, "S" .. i, x, 4, size, size, 14, 1)
		local tile = K.rect(hotbarRoot, "T" .. i, x, 0, size, size, 14, 2, rarity.color)
		K.ink(tile, 3)
		viewport(tile, c.id, c.shiny, size - 6, size / 2, size / 2 - 4)
		K.text(tile, "Income", "$" .. fmt(Config.creatureIncome(c.id, c.shiny)) .. "/s", size / 2, size - 9, 15, tile.ZIndex + 3)
		if c.shiny then
			K.text(tile, "Shiny", "✨", 12, 12, 16, tile.ZIndex + 3)
		end
	end
end

local function buildHotbar()
	local gui = K.new("ScreenGui", { Name = "Hotbar", ResetOnSpawn = false, DisplayOrder = 7, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, playerGui)
	hotbarRoot = K.new("Frame", { Name = "Root", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(10, 84) }, gui)
end

----------------------------------------------------------------------
-- Ventanas (Tienda, Criaturas, Índice) con el marco del kit
----------------------------------------------------------------------
local screens: { [string]: ScreenGui } = {}
local shopContent: Frame
local bagContent: Frame
local indexContent: Frame
local shopCW, bagCW, indexCW = 0, 0, 0

local function window(name: string, title: string, icon: string): (ScreenGui, Frame, number)
	local gui, _, c, cw = K.shell(playerGui, { name = name, title = title, icon = icon }, name, "custom", title, icon)
	gui.Enabled = false
	Folk.live(gui, {})
	screens[name] = gui
	return gui, c, cw
end

local function setCanvas(c: Frame, y: number)
	c.Size = UDim2.fromOffset(c.Size.X.Offset, y)
	local scroll = c.Parent :: ScrollingFrame
	scroll.CanvasSize = UDim2.fromOffset(0, y + 12)
end

local UPGRADE_COLORS = { book = C.gold, wand = C.purple, incubator = C.blue, warmth = C.red, pedestal = C.green }

local function rebuildShop()
	local data = State.data
	if not data or not shopContent then
		return
	end
	shopContent:ClearAllChildren()
	local y = K.heading(shopContent, "SecMejoras", "MEJORAS", 0, shopCW)
	for _, key in Config.UpgradeOrder do
		local u = Config.Upgrades[key]
		local lvl = data.upgrades[key] or 0
		local maxed = lvl >= u.maxLevel
		local cost = Config.upgradeCost(key, lvl)
		local pal = UPGRADE_COLORS[key] or C.blue
		local h = 104
		K.shadow(shopContent, "Row" .. key, 0, y, shopCW, h, 16, 1)
		local f = K.rect(shopContent, "Row" .. key, 0, y, shopCW, h, 16, 2, pal[3])
		K.ink(f, 4)
		local face = K.rect(f, "Face", 0, 0, shopCW, h - 6, 15, 2)
		K.grad(face, pal[1], pal[2])
		K.studs(face, Vector2.new(48, 48), 0.72, 15)
		K.rays(f, 56, 48, 110, 3, pal[1]:Lerp(WHITE, 0.4))
		K.text(f, "Icon", u.icon, 56, 48, 52, 5)
		K.text(f, "Title", u.name, 112, 30, 30, 5, WHITE, "left")
		K.text(f, "Desc", u.description, 112, 66, 19, 5, WHITE, "left")
		K.text(f, "Level", string.format("Nv %d/%d", lvl, u.maxLevel), shopCW - 250, 30, 22, 5, hex("FFE600"), "right")
		if maxed then
			local done = K.rect(f, "Max", shopCW - 220, 18, 200, 62, 14, 4)
			K.grad(done, C.lime[1], C.lime[2])
			K.ink(done, 4)
			K.text(done, "Label", "¡MÁX!", 100, 30, 30, 5)
		else
			local can = data.coins >= cost
			local b = K.button(f, "Buy", shopCW - 220, 16, 200, 64, 14, if can then C.lime else C.red, 4)
			K.text(b, "Price", "💰 " .. fmt(cost), 100, 29, 28, b.ZIndex + 1)
			pressable(b, function()
				local res = Remotes.func("Buy"):InvokeServer(key)
				if res and not res.ok and res.msg then
					UI.toast(res.msg, hex("FF1F2A"))
				end
			end)
		end
		y += h + 12
	end
	setCanvas(shopContent, y)
end

local function creatureTile(parent: Frame, x: number, y: number, size: number, id: string, shiny: boolean, found: boolean, tag: string?): Frame
	local info = Config.Creatures[id]
	local rarity = Config.Rarities[info.rarity]
	local col = if found then rarity.color else hex("3A3550")
	K.shadow(parent, "Tile" .. id, x, y, size, size + 20, 14, 1)
	local f = K.rect(parent, "Tile" .. id, x, y, size, size + 20, 14, 2, col:Lerp(BLACK, 0.35))
	K.ink(f, 4)
	local face = K.rect(f, "Face", 0, 0, size, size + 14, 13, 2)
	K.grad(face, col:Lerp(BLACK, 0.15), col)
	K.studs(face, Vector2.new(48, 48), 0.72, 13)
	if found then
		K.rays(f, size / 2, size / 2 - 4, size * 1.1, 3, col:Lerp(WHITE, 0.5))
	end
	viewport(f, id, shiny, size - 10, size / 2, size / 2 - 4, not found)
	K.text(f, "Name", if found then (if shiny then "✨" else "") .. info.name else "???", size / 2, size + 2, if #info.name > 14 then 14 else 16, 6)
	K.text(f, "Rarity", rarity.name:upper(), size / 2, 12, 14, 6, if found then WHITE else hex("9A9A9A"))
	if tag then
		K.text(f, "Tag", tag, size - 8, 8, 22, 7, hex("FFE600"), "right", 8)
	end
	return f
end

local function rebuildBag()
	local data = State.data
	if not data or not bagContent then
		return
	end
	bagContent:ClearAllChildren()
	local list = table.clone(data.creatures)
	table.sort(list, function(a, b)
		return Config.creatureIncome(a.id, a.shiny) > Config.creatureIncome(b.id, b.shiny)
	end)
	local y = K.heading(bagContent, "SecBag", string.format("TUS CRIATURAS (%d)", #list), 0, bagCW)
	if #list == 0 then
		K.text(bagContent, "Empty", "Conjura en el PORTAL y abre tus huevos", bagCW / 2, y + 30, 24, 5)
		setCanvas(bagContent, y + 80)
		return
	end
	local per, gap = 5, 12
	local size = math.floor((bagCW - gap * (per - 1)) / per)
	for i = 1, math.min(#list, 60) do
		local c = list[i]
		local x = ((i - 1) % per) * (size + gap)
		local yy = y + math.floor((i - 1) / per) * (size + 64 + gap)
		local onPedestal = i <= (data.pedestals or 0)
		creatureTile(bagContent, x, yy, size, c.id, c.shiny, true, if onPedestal then "⭐" else nil)
		local value = Config.creatureIncome(c.id, c.shiny) * Config.SellSeconds
		local b = K.button(bagContent, "Sell" .. c.uid, x + 6, yy + size + 26, size - 12, 34, 10, C.red, 4)
		K.text(b, "Label", "VENDER 💰" .. fmt(value), (size - 12) / 2, 15, 15, b.ZIndex + 1)
		pressable(b, function()
			Remotes.func("Sell"):InvokeServer(c.uid)
		end)
	end
	local rows = math.ceil(math.min(#list, 60) / per)
	setCanvas(bagContent, y + rows * (size + 64 + gap))
end

local function rebuildIndex()
	local data = State.data
	if not data or not indexContent then
		return
	end
	indexContent:ClearAllChildren()
	local y = 0
	local per, gap = 5, 12
	local size = math.floor((indexCW - gap * (per - 1)) / per)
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
		y = K.heading(indexContent, "SecW" .. wi, string.format("MUNDO %d · %s  (%d/%d)", wi, w.name:upper(), found, #ids), y, indexCW)
		for i, id in ids do
			creatureTile(indexContent, (i - 1) * (size + gap), y, size, id, false, data.discovered[id] == true)
		end
		y += size + 20 + gap + 6
	end
	setCanvas(indexContent, y)
end

local function buildWindows()
	local _, c1, w1 = window("Shop", "Tienda", Folk.ART.shop)
	shopContent, shopCW = c1, w1
	local _, c2, w2 = window("Bag", "Criaturas", Folk.ART.star)
	bagContent, bagCW = c2, w2
	local _, c3, w3 = window("Index", "Índice", Folk.ART.quest)
	indexContent, indexCW = c3, w3

	local hud = Folk.hud(playerGui, {
		name = "Rail",
		buttons = {
			{ label = "Tienda", icon = Folk.ART.shop, color = C.hudShop, opens = "Shop" },
			{ label = "Criaturas", icon = Folk.ART.star, color = C.hudPurple, opens = "Bag" },
			{ label = "Índice", icon = Folk.ART.quest, color = C.hudBlue, opens = "Index" },
		},
	})
	Folk.hudLive(hud, screens)
	-- se reconstruye al abrir, para que muestre lo último
	for name, g in screens do
		g:GetPropertyChangedSignal("Enabled"):Connect(function()
			if g.Enabled then
				if name == "Shop" then
					rebuildShop()
				elseif name == "Bag" then
					rebuildBag()
				else
					rebuildIndex()
				end
			end
		end)
	end
	return hud
end

----------------------------------------------------------------------
-- Guía: pista de qué hacer y una línea hasta el sitio
----------------------------------------------------------------------
local beam: Beam
local att0: Attachment
local att1: Attachment
local targetPart: Part

local function buildGuide()
	targetPart = K.new("Part", { Name = "GuideTarget", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one }, workspace)
	att1 = K.new("Attachment", {}, targetPart)
	beam = K.new("Beam", {
		Attachment1 = att1, FaceCamera = true, Width0 = 1.4, Width1 = 1.4, LightEmission = 1, LightInfluence = 0,
		Color = ColorSequence.new(hex("FFE600")), Transparency = NumberSequence.new(0.25), Segments = 1, Enabled = false,
	}, targetPart)
end

local function guide(text: string, target: Vector3?)
	hintLabel.Text = text
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if target and root then
		if not att0 or att0.Parent ~= root then
			att0 = K.new("Attachment", { Name = "GuideAtt", Position = Vector3.new(0, -2.5, 0) }, root)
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
local function update(dt: number)
	local data = State.data
	local busy = PortalController.isBusy()
	local coins = (player:GetAttribute("Coins") :: number?) or (data and data.coins) or 0
	local mana = (player:GetAttribute("Mana") :: number?) or (data and data.mana) or 0
	local reading = player:GetAttribute("Reading") == true
	coinsLabel.Text = fmt(coins)
	coinsSub.Text = "+" .. fmt((player:GetAttribute("Income") :: number?) or 0) .. "/s · recinto $" .. fmt((player:GetAttribute("Stored") :: number?) or 0)
	manaLabel.Text = fmt(mana)
	manaSub.Text = if reading and data then string.format("+%s/s leyendo", fmt(data.manaRate)) else "Fuerza mágica"

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = if root then root.Position else Vector3.zero
	local nearPortal = (pos - PORTAL_POS).Magnitude < 38
	local flat = Vector3.new(pos.X - BOOK_POS.X, 0, pos.Z - BOOK_POS.Z).Magnitude
	local nearBook = flat < 15

	-- botón de acción
	local mode = ""
	if not busy then
		if reading then
			mode = "channel"
		elseif nearPortal then
			mode = "conjure"
		elseif nearBook then
			mode = "read"
		end
	end
	if mode ~= actionMode then
		actionMode = mode
		if mode ~= "" then
			local m = MODES[mode]
			actionLabel.Text = m.text
			setActionColors(m.pal)
			local pop = actionBtn:FindFirstChild("Pop") :: UIScale
			pop.Scale = 0.6
			TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	actionGui.Enabled = mode ~= ""
	stopBtn.Visible = mode == "channel"
	if mode == "conjure" and data then
		local slots, eggs = data.incubators or 2, #(data.eggs or {})
		actionSub.Text = string.format("Huevos %d/%d · Récord: mundo %d", eggs, slots, math.max(1, data.bestWorld or 0))
	elseif mode == "channel" and data then
		actionSub.Text = string.format("¡Pulsa rápido! +%s por pulsación", fmt(data.manaRate * Config.Book.channelBonus))
	elseif mode == "read" then
		actionSub.Text = "Gana maná (también AFK)"
	end

	-- guía de lo que toca hacer (lo más útil primero)
	if busy then
		hintLabel.Visible = false
		beam.Enabled = false
		return
	end
	hintLabel.Visible = true
	local ready, eggPart = World.readyEggs()
	if not data then
		guide("", nil)
	elseif ready > 0 then
		guide("🥚 ¡Huevo listo! Ábrelo en tu recinto", if eggPart then eggPart.Position + Vector3.new(0, 3, 0) else nil)
	elseif not reading and ((player:GetAttribute("Stored") :: number?) or 0) >= math.max(50, ((player:GetAttribute("Income") :: number?) or 0) * 30) then
		local plot = World.myPlot()
		local pad = plot and plot:FindFirstChild("CollectPad") :: BasePart?
		guide("💰 Pisa la plataforma dorada de tu recinto para cobrar", if pad then pad.Position + Vector3.new(0, 2, 0) else nil)
	elseif reading then
		guide(if mana < 10 and (data.totalConjured or 0) == 0 then "Lee hasta tener 10 de maná y ve al PORTAL" else "", nil)
	elseif (data.totalConjured or 0) == 0 and mana < 10 then
		guide("📖 Ve al GRIMORIO a por maná", BOOK_POS + Vector3.new(0, 3, 6))
	elseif #(data.eggs or {}) < (data.incubators or 2) then
		guide(if (data.totalConjured or 0) < 3 then "🔮 Ve al PORTAL y conjura un huevo" else "", if (data.totalConjured or 0) < 3 then PORTAL_POS - Vector3.new(0, 12, 0) else nil)
	else
		guide("Incubadoras llenas: espera o lee para ganar fuerza", nil)
	end
	local _ = dt
end

function UI.init()
	toastGui = K.new("ScreenGui", { Name = "Toasts", ResetOnSpawn = false, DisplayOrder = 60 }, playerGui)
	buildTop()
	buildAction()
	buildWindows()
	buildGuide()
	buildHotbar()
	rebuildHotbar()
	Remotes.event("Collected").OnClientEvent:Connect(function(amount: number)
		UI.toast("+$" .. fmt(amount) .. " cobrados", hex("FFE14A"))
		local s = Instance.new("Sound")
		s.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		s.PlaybackSpeed = 1.6
		s.Volume = 0.5
		s.Parent = game:GetService("SoundService")
		s:Play()
		task.delay(2, function()
			s:Destroy()
		end)
	end)
	PortalController.setToast(UI.toast)
	World.setToast(UI.toast)
	State.Changed:Connect(function()
		rebuildHotbar()
		if screens.Shop and screens.Shop.Enabled then
			rebuildShop()
		end
		if screens.Bag and screens.Bag.Enabled then
			rebuildBag()
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return UI
