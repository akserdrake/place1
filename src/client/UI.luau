--!strict
-- Interfaz: HUD (dinero, racha, oxígeno) + 3 botones (Criaturas, Nido, Ruleta) + Tienda.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local State = require(script.Parent.State)
local Reveal = require(script.Parent.Reveal)
local FlightController = require(script.Parent.FlightController)

local UI = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(18, 24, 40)
local PANEL = Color3.fromRGB(28, 36, 58)
local ACCENT = Color3.fromRGB(80, 200, 255)

local gui: ScreenGui
local panels: { [string]: Frame } = {}
local openPanel: string? = nil
local refreshers: { [string]: () -> () } = {}

----------------------------------------------------------------------
-- Utilidades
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

local function corner(parent: Instance, r: number?)
	new("UICorner", { CornerRadius = UDim.new(0, r or 12) }, parent)
end

local function stroke(parent: Instance, color: Color3?, thickness: number?)
	return new("UIStroke", { Color = color or Color3.new(0, 0, 0), Thickness = thickness or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent)
end

local function label(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3?, props: { [string]: any }?): TextLabel
	local l = new("TextLabel", {
		Size = size,
		Position = pos,
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
	}, parent)
	if props then
		for k, v in props do
			(l :: any)[k] = v
		end
	end
	return l
end

local function button(parent: Instance, text: string, size: UDim2, pos: UDim2, color: Color3): TextButton
	local b = new("TextButton", {
		Size = size,
		Position = pos,
		BackgroundColor3 = color,
		Text = text,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
		AutoButtonColor = true,
	}, parent)
	corner(b, 12)
	local s = new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2, Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	local _ = s
	new("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	}, b)
	return b
end

local function pop(obj: GuiObject)
	local s = obj:FindFirstChild("Pop") :: UIScale?
	if not s then
		s = new("UIScale", { Name = "Pop" }, obj)
	end
	(s :: UIScale).Scale = 1.15
	TweenService:Create(s :: UIScale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local toastLabel: TextLabel
local toastToken = 0
local function toast(text: string, color: Color3?)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or Color3.new(1, 1, 1)
	toastLabel.Visible = true
	pop(toastLabel)
	task.delay(2.6, function()
		if toastToken == token then
			toastLabel.Visible = false
		end
	end)
end
UI.toast = toast

local function staticViewport(id: string, shiny: boolean, parent: Instance, size: UDim2, pos: UDim2): ViewportFrame
	local vf = new("ViewportFrame", {
		Size = size,
		Position = pos,
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightDirection = Vector3.new(-1, -1, -1),
	}, parent)
	local model = CreatureModel.build(id, shiny, 1)
	-- Quitar partículas en miniaturas
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d:Destroy()
		end
	end
	model:PivotTo(CFrame.Angles(0, math.rad(-35), 0))
	model.Parent = vf
	local cam = new("Camera", { FieldOfView = 40 }, vf)
	vf.CurrentCamera = cam
	local _, ext = model:GetBoundingBox()
	cam.CFrame = CFrame.lookAt(Vector3.new(0, ext.Y * 0.3, -(ext.Magnitude * 1.4 + 1)), Vector3.zero)
	return vf
end

local function formatTime(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function rarityOf(id: string)
	return Config.Rarities[Config.Creatures[id].rarity]
end

-- Criaturas ordenadas por ingresos (las primeras N están en el santuario)
local function sortedCreatures(): { any }
	local data = State.data
	if not data then
		return {}
	end
	local list = table.clone(data.creatures)
	table.sort(list, function(a, b)
		local ia, ib = Config.creatureIncome(a.id, a.shiny), Config.creatureIncome(b.id, b.shiny)
		if ia == ib then
			return a.uid > b.uid
		end
		return ia > ib
	end)
	return list
end

----------------------------------------------------------------------
-- Paneles
----------------------------------------------------------------------
local function closePanels()
	for _, p in panels do
		p.Visible = false
	end
	openPanel = nil
end

local function togglePanel(name: string)
	if openPanel == name then
		closePanels()
		return
	end
	closePanels()
	openPanel = name
	local p = panels[name]
	p.Visible = true
	pop(p)
	if refreshers[name] then
		refreshers[name]()
	end
end
UI.togglePanel = togglePanel

local function makePanel(name: string, title: string, color: Color3): Frame
	local p = new("Frame", {
		Name = name,
		Size = UDim2.fromScale(0.92, 0.68),
		Position = UDim2.fromScale(0.5, 0.46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PANEL,
		Visible = false,
		ZIndex = 5,
	}, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(640, 520) }, p)
	corner(p, 20)
	stroke(p, color, 4)
	label(p, title, UDim2.new(1, -120, 0, 44), UDim2.fromOffset(20, 10), color, { TextXAlignment = Enum.TextXAlignment.Left })
	local close = button(p, "X", UDim2.fromOffset(44, 44), UDim2.new(1, -56, 0, 10), Color3.fromRGB(220, 60, 70))
	close.MouseButton1Click:Connect(closePanels)
	local content = new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, -30, 1, -74),
		Position = UDim2.fromOffset(15, 62),
		BackgroundTransparency = 1,
	}, p)
	local _ = content
	panels[name] = p
	return p
end

----------------------------------------------------------------------
-- Panel: Criaturas
----------------------------------------------------------------------
local creaturesKey = ""
local function buildCreaturesPanel()
	local p = makePanel("Criaturas", "🐟 Mis criaturas", Color3.fromRGB(120, 220, 255))
	local content = p:FindFirstChild("Content") :: Frame
	local info = label(content, "", UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 0), Color3.fromRGB(200, 210, 230), { TextXAlignment = Enum.TextXAlignment.Left })
	local scroll = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -34),
		Position = UDim2.fromOffset(0, 32),
		BackgroundTransparency = 1,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, content)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(132, 178), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

	refreshers.Criaturas = function()
		local data = State.data
		if not data then
			return
		end
		local discovered = 0
		local total = 0
		for id, c in Config.Creatures do
			total += 1
			if data.discovered[id] then
				discovered += 1
			end
		end
		info.Text = string.format("Santuario: %d huecos · Descubiertas: %d/%d · Vende con doble toque", data.slots, discovered, total)

		local list = sortedCreatures()
		local keyParts = {}
		for _, c in list do
			table.insert(keyParts, c.uid)
		end
		local key = table.concat(keyParts, ",") .. "|" .. data.slots
		if key == creaturesKey then
			return
		end
		creaturesKey = key

		for _, ch in scroll:GetChildren() do
			if ch:IsA("Frame") then
				ch:Destroy()
			end
		end
		if #list == 0 then
			local empty = new("Frame", { BackgroundTransparency = 1 }, scroll)
			label(empty, "¡Salta al abismo para atrapar criaturas!", UDim2.fromScale(1, 1), UDim2.new(), nil)
			return
		end
		for i, c in list do
			local rarity = rarityOf(c.id)
			local inSanctuary = i <= data.slots
			local card = new("Frame", { BackgroundColor3 = DARK, LayoutOrder = i }, scroll)
			corner(card, 14)
			stroke(card, rarity.color, if inSanctuary then 3 else 1.5)
			staticViewport(c.id, c.shiny, card, UDim2.new(1, 0, 0, 80), UDim2.fromOffset(0, 2))
			label(card, (if c.shiny then "✨" else "") .. Config.Creatures[c.id].name, UDim2.new(1, -8, 0, 20), UDim2.fromOffset(4, 82))
			label(card, rarity.name .. (if inSanctuary then " · 🏠" else ""), UDim2.new(1, -8, 0, 16), UDim2.fromOffset(4, 103), rarity.color)
			label(card, "+" .. Config.formatNumber(Config.creatureIncome(c.id, c.shiny)) .. "/s", UDim2.new(1, -8, 0, 16), UDim2.fromOffset(4, 120), Color3.fromRGB(160, 255, 160))
			local value = Config.creatureIncome(c.id, c.shiny) * Config.SellSeconds
			local sell = button(card, "Vender " .. Config.formatNumber(value), UDim2.new(1, -12, 0, 30), UDim2.fromOffset(6, 142), Color3.fromRGB(90, 90, 120))
			local armed = false
			sell.MouseButton1Click:Connect(function()
				if not armed then
					armed = true
					sell.Text = "¿Seguro?"
					sell.BackgroundColor3 = Color3.fromRGB(220, 80, 60)
					task.delay(2, function()
						if sell.Parent and armed then
							armed = false
							sell.Text = "Vender " .. Config.formatNumber(value)
							sell.BackgroundColor3 = Color3.fromRGB(90, 90, 120)
						end
					end)
					return
				end
				armed = false
				local r = Remotes.func("Sell"):InvokeServer(c.uid)
				if r and r.ok then
					toast("+" .. Config.formatNumber(r.value) .. " 💰", Color3.fromRGB(255, 230, 100))
				elseif r and r.msg then
					toast(r.msg, Color3.fromRGB(255, 120, 120))
				end
			end)
		end
	end
end

----------------------------------------------------------------------
-- Panel: Nido
----------------------------------------------------------------------
local function buildNestPanel()
	local p = makePanel("Nido", "🥚 Nido", Color3.fromRGB(255, 200, 90))
	local content = p:FindFirstChild("Content") :: Frame

	-- Modo selección
	local pick = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, content)
	local slots = {}
	for i = 1, 2 do
		local s = new("Frame", {
			Size = UDim2.new(0.4, -10, 0, 120),
			Position = UDim2.new(if i == 1 then 0 else 0.6, if i == 1 then 0 else 10, 0, 0),
			BackgroundColor3 = DARK,
		}, pick)
		corner(s, 16)
		stroke(s, Color3.fromRGB(255, 200, 90), 2)
		slots[i] = s
	end
	label(pick, "+", UDim2.new(0.2, 0, 0, 60), UDim2.new(0.4, 0, 0, 30), Color3.fromRGB(255, 200, 90))
	local breedBtn = button(pick, "🥚 CRIAR", UDim2.new(0.5, 0, 0, 44), UDim2.new(0.25, 0, 0, 128), Color3.fromRGB(255, 160, 40))
	label(pick, "Toca dos criaturas. Algunas parejas dan criaturas SECRETAS…", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 178), Color3.fromRGB(200, 210, 230))
	local list = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, -206),
		Position = UDim2.fromOffset(0, 204),
		BackgroundTransparency = 1,
		ScrollBarThickness = 8,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, pick)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(140, 40), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

	-- Modo incubando
	local incubate = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, content)
	local egg = new("Frame", {
		Size = UDim2.fromOffset(130, 170),
		Position = UDim2.new(0.5, 0, 0, 20),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(250, 240, 220),
	}, incubate)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, egg)
	local timer = label(incubate, "", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 200), Color3.new(1, 1, 1))
	local hatchBtn = button(incubate, "¡ABRIR HUEVO!", UDim2.new(0.6, 0, 0, 54), UDim2.new(0.2, 0, 0, 250), Color3.fromRGB(255, 160, 40))

	local selected: { number } = {}

	local function renderSlots()
		local data = State.data
		for i = 1, 2 do
			local s = slots[i]
			for _, ch in s:GetChildren() do
				if ch:IsA("ViewportFrame") or ch:IsA("TextLabel") then
					ch:Destroy()
				end
			end
			local uid = selected[i]
			local found = nil
			if uid and data then
				for _, c in data.creatures do
					if c.uid == uid then
						found = c
					end
				end
			end
			if found then
				staticViewport(found.id, found.shiny, s, UDim2.new(1, 0, 1, -24), UDim2.new())
				label(s, Config.Creatures[found.id].name, UDim2.new(1, -8, 0, 22), UDim2.new(0, 4, 1, -24), rarityOf(found.id).color)
			else
				label(s, "Elige criatura", UDim2.new(1, -10, 0, 30), UDim2.new(0, 5, 0.5, -15), Color3.fromRGB(150, 160, 180))
			end
		end
	end

	local listKey = ""
	local function renderList()
		local data = State.data
		if not data then
			return
		end
		local creatures = sortedCreatures()
		local parts = {}
		for _, c in creatures do
			table.insert(parts, c.uid)
		end
		local key = table.concat(parts, ",")
		if key == listKey then
			return
		end
		listKey = key
		for _, ch in list:GetChildren() do
			if ch:IsA("TextButton") then
				ch:Destroy()
			end
		end
		for i, c in creatures do
			local rarity = rarityOf(c.id)
			local b = button(list, (if c.shiny then "✨" else "") .. Config.Creatures[c.id].name, UDim2.new(), UDim2.new(), DARK)
			b.LayoutOrder = i
			b.TextColor3 = rarity.color
			b.MouseButton1Click:Connect(function()
				if selected[1] == c.uid or selected[2] == c.uid then
					return
				end
				if not selected[1] then
					selected[1] = c.uid
				elseif not selected[2] then
					selected[2] = c.uid
				else
					selected[1] = selected[2]
					selected[2] = c.uid
				end
				renderSlots()
			end)
		end
	end

	for i = 1, 2 do
		local s = slots[i]
		local clickArea = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 3 }, s)
		clickArea.MouseButton1Click:Connect(function()
			selected[i] = nil
			renderSlots()
		end)
	end

	breedBtn.MouseButton1Click:Connect(function()
		if not selected[1] or not selected[2] then
			toast("Elige dos criaturas", Color3.fromRGB(255, 200, 120))
			return
		end
		local r = Remotes.func("NestStart"):InvokeServer(selected[1], selected[2])
		if r and r.ok then
			selected = {}
			toast("🥚 ¡Huevo en el nido!", Color3.fromRGB(255, 220, 120))
		elseif r then
			toast(r.msg, Color3.fromRGB(255, 120, 120))
		end
	end)

	hatchBtn.MouseButton1Click:Connect(function()
		local r = Remotes.func("NestHatch"):InvokeServer()
		if r and r.ok then
			closePanels()
			Reveal.egg(r.id, r.shiny)
		elseif r then
			toast(r.msg, Color3.fromRGB(255, 120, 120))
		end
	end)

	refreshers.Nido = function()
		local data = State.data
		if not data then
			return
		end
		local incubating = data.nest.readyAt ~= nil
		pick.Visible = not incubating
		incubate.Visible = incubating
		if not incubating then
			renderSlots()
			renderList()
		end
	end

	-- Contador del huevo
	RunService.Heartbeat:Connect(function()
		local data = State.data
		if not p.Visible or not data or not data.nest.readyAt then
			return
		end
		local left = data.nest.readyAt - State.serverNow()
		if left > 0 then
			timer.Text = "Eclosiona en " .. formatTime(left)
			hatchBtn.Visible = false
			egg.Rotation = math.sin(os.clock() * 3) * 4
		else
			timer.Text = "¡Está listo!"
			hatchBtn.Visible = true
			egg.Rotation = math.sin(os.clock() * 18) * 10
		end
	end)
end

----------------------------------------------------------------------
-- Panel: Ruleta
----------------------------------------------------------------------
local function buildRoulettePanel()
	local p = makePanel("Ruleta", "🎡 Ruleta", Color3.fromRGB(255, 110, 200))
	local content = p:FindFirstChild("Content") :: Frame
	local R = Config.Roulette
	local n = #R.segments
	local step = 360 / n

	local wheel = new("Frame", {
		Size = UDim2.fromOffset(300, 300),
		Position = UDim2.new(0.5, 0, 0, 28),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = DARK,
	}, content)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, wheel)
	stroke(wheel, Color3.fromRGB(255, 110, 200), 4)
	new("UISizeConstraint", { MaxSize = Vector2.new(300, 300) }, wheel)

	for i, seg in R.segments do
		local color = if seg.kind == "coins" then Color3.fromRGB(255, 200, 60) else Config.Rarities[seg.value :: string].color
		local angle = (i - 1) * step
		local rad = math.rad(angle)
		local spoke = new("Frame", {
			Size = UDim2.fromOffset(92, 128),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.sin(rad) * 82, 0.5, -math.cos(rad) * 82),
			Rotation = angle,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.1,
		}, wheel)
		corner(spoke, 30)
		if seg.kind == "rarity" and seg.value == "Mitica" then
			stroke(spoke, Color3.new(1, 1, 1), 3)
		end
		label(spoke, seg.label, UDim2.new(1, -8, 0, 30), UDim2.fromOffset(4, 6), Color3.new(1, 1, 1), {
			TextStrokeTransparency = 0.2,
		})
	end
	local hub = new("Frame", {
		Size = UDim2.fromOffset(60, 60),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(255, 110, 200),
		ZIndex = 3,
	}, wheel)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, hub)

	label(content, "▼", UDim2.fromOffset(50, 40), UDim2.new(0.5, -25, 0, -8), Color3.new(1, 1, 1), { ZIndex = 4 })

	local info = label(content, "", UDim2.new(1, 0, 0, 24), UDim2.new(0, 0, 0, 336), Color3.fromRGB(220, 220, 240))
	local spinBtn = button(content, "¡GIRAR!", UDim2.new(0.5, 0, 0, 50), UDim2.new(0.25, 0, 0, 366), Color3.fromRGB(255, 80, 180))

	local spinning = false
	spinBtn.MouseButton1Click:Connect(function()
		if spinning then
			return
		end
		local data = State.data
		if not data or data.spins <= 0 then
			toast("Aún no tienes tiradas", Color3.fromRGB(255, 150, 150))
			return
		end
		spinning = true
		local r = Remotes.func("Spin"):InvokeServer()
		if not r or not r.ok then
			spinning = false
			if r then
				toast(r.msg, Color3.fromRGB(255, 150, 150))
			end
			return
		end
		-- Calcular giro con "casi" junto al Mítico
		local mythicIndex = 0
		for i, seg in R.segments do
			if seg.value == "Mitica" then
				mythicIndex = i
			end
		end
		local nearMiss = 0
		if r.index == mythicIndex - 1 then
			nearMiss = -(step / 2 - 3)
		elseif r.index == mythicIndex + 1 then
			nearMiss = step / 2 - 3
		else
			nearMiss = (math.random() - 0.5) * step * 0.6
		end
		local current = wheel.Rotation
		local target = current - (current % 360) - 360 * 6 - (r.index - 1) * step + nearMiss
		local tw = TweenService:Create(wheel, TweenInfo.new(5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = target })
		tw:Play()
		-- Tic-tac mientras gira
		local lastTick = math.floor(current / step)
		local conn = RunService.RenderStepped:Connect(function()
			local t = math.floor(wheel.Rotation / step)
			if t ~= lastTick then
				lastTick = t
				pop(hub)
			end
		end)
		tw.Completed:Wait()
		conn:Disconnect()
		task.wait(0.3)
		spinning = false
		if r.coins then
			toast("🎉 +" .. Config.formatNumber(r.coins) .. " 💰", Color3.fromRGB(255, 230, 100))
		elseif r.id then
			closePanels()
			Reveal.show(r.id, r.shiny, "roulette")
		end
	end)

	RunService.Heartbeat:Connect(function()
		if not p.Visible then
			return
		end
		local data = State.data
		if not data then
			return
		end
		local spins = player:GetAttribute("Spins") or data.spins
		local charge = player:GetAttribute("RouletteCharge") or data.rouletteCharge
		local fast = player:GetAttribute("RouletteFast")
		if spins >= R.maxSpins then
			info.Text = string.format("Tiradas: %d (máximo)", spins)
		else
			local left = (R.chargeTime - charge) / (if fast then R.activeMultiplier else 1)
			info.Text = string.format("Tiradas: %d · Próxima en %s%s", spins, formatTime(left), if fast then " (×2 jugando)" else "")
		end
		spinBtn.BackgroundColor3 = if spins > 0 then Color3.fromRGB(255, 80, 180) else Color3.fromRGB(90, 90, 110)
	end)
end

----------------------------------------------------------------------
-- Panel: Tienda
----------------------------------------------------------------------
local function buildShopPanel()
	local p = makePanel("Tienda", "🛒 Mejoras", Color3.fromRGB(255, 170, 40))
	local content = p:FindFirstChild("Content") :: Frame
	new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, content)
	local rows = {}
	for i, key in Config.UpgradeOrder do
		local u = Config.Upgrades[key]
		local row = new("Frame", { Size = UDim2.new(1, 0, 0, 86), BackgroundColor3 = DARK, LayoutOrder = i }, content)
		corner(row, 14)
		label(row, u.name, UDim2.new(0.6, 0, 0, 32), UDim2.fromOffset(14, 8), Color3.fromRGB(255, 200, 90), { TextXAlignment = Enum.TextXAlignment.Left })
		label(row, u.description, UDim2.new(0.6, 0, 0, 20), UDim2.fromOffset(14, 42), Color3.fromRGB(200, 210, 230), { TextXAlignment = Enum.TextXAlignment.Left })
		local lvl = label(row, "", UDim2.new(0.6, 0, 0, 16), UDim2.fromOffset(14, 64), Color3.fromRGB(150, 160, 190), { TextXAlignment = Enum.TextXAlignment.Left })
		local buy = button(row, "", UDim2.new(0.35, 0, 0, 56), UDim2.new(0.63, 0, 0, 15), Color3.fromRGB(60, 180, 90))
		buy.MouseButton1Click:Connect(function()
			local r = Remotes.func("Buy"):InvokeServer(key)
			if r and r.ok then
				toast("⬆ " .. u.name .. " mejorado", Color3.fromRGB(150, 255, 150))
				pop(row)
			elseif r then
				toast(r.msg, Color3.fromRGB(255, 120, 120))
			end
		end)
		rows[key] = { lvl = lvl, buy = buy }
	end
	refreshers.Tienda = function()
		local data = State.data
		if not data then
			return
		end
		for key, row in rows do
			local u = Config.Upgrades[key]
			local level = data.upgrades[key]
			row.lvl.Text = string.format("Nivel %d/%d", level, u.maxLevel)
			if level >= u.maxLevel then
				row.buy.Text = "MÁX"
				row.buy.BackgroundColor3 = Color3.fromRGB(90, 90, 110)
			else
				local cost = Config.upgradeCost(key, level)
				row.buy.Text = "💰 " .. Config.formatNumber(cost)
				row.buy.BackgroundColor3 = if data.coins >= cost then Color3.fromRGB(60, 180, 90) else Color3.fromRGB(110, 70, 70)
			end
		end
	end
end

----------------------------------------------------------------------
-- HUD
----------------------------------------------------------------------
local function buildHud()
	-- Dinero
	local money = new("Frame", {
		Size = UDim2.fromOffset(280, 70),
		Position = UDim2.new(0.5, 0, 0, 8),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, gui)
	corner(money, 18)
	stroke(money, Color3.fromRGB(255, 210, 80), 3)
	local coins = label(money, "💰 0", UDim2.new(1, -20, 0, 40), UDim2.fromOffset(10, 4), Color3.fromRGB(255, 225, 100))
	local income = label(money, "+0/s", UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 44), Color3.fromRGB(170, 255, 170))

	-- Racha
	local streak = new("Frame", {
		Size = UDim2.fromOffset(240, 46),
		Position = UDim2.new(0.5, 0, 0, 84),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(120, 30, 10),
		BackgroundTransparency = 0.15,
		Visible = false,
	}, gui)
	corner(streak, 14)
	stroke(streak, Color3.fromRGB(255, 120, 40), 3)
	local streakText = label(streak, "", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 3), Color3.fromRGB(255, 200, 80))
	local barBg = new("Frame", { Size = UDim2.new(1, -20, 0, 6), Position = UDim2.new(0, 10, 1, -11), BackgroundColor3 = Color3.fromRGB(60, 20, 10), BorderSizePixel = 0 }, streak)
	corner(barBg, 3)
	local bar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 160, 40), BorderSizePixel = 0 }, barBg)
	corner(bar, 3)

	-- Energía (se carga también estando AFK)
	local energy = new("Frame", {
		Size = UDim2.fromOffset(150, 58),
		Position = UDim2.fromOffset(12, 130),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, gui)
	corner(energy, 14)
	stroke(energy, Color3.fromRGB(80, 200, 255), 2)
	local energyText = label(energy, "⚡ 0/3", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 4), Color3.fromRGB(150, 230, 255))
	local eBg = new("Frame", { Size = UDim2.new(1, -16, 0, 8), Position = UDim2.fromOffset(8, 38), BackgroundColor3 = Color3.fromRGB(10, 30, 50), BorderSizePixel = 0 }, energy)
	corner(eBg, 4)
	local eFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(80, 200, 255), BorderSizePixel = 0 }, eBg)
	corner(eFill, 4)

	-- Bordes de fuego con racha máxima
	local fire = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, gui)
	for _, side in { { 0, 0, 1, 0.12, 90 }, { 0, 0.88, 1, 0.12, -90 } } do
		local f = new("Frame", {
			Position = UDim2.fromScale(side[1], side[2]),
			Size = UDim2.fromScale(side[3], side[4]),
			BackgroundColor3 = Color3.fromRGB(255, 90, 20),
			BorderSizePixel = 0,
		}, fire)
		new("UIGradient", {
			Rotation = side[5],
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		}, f)
	end

	-- Vuelo: altura y capa
	local flight = new("Frame", {
		Size = UDim2.fromOffset(340, 74),
		Position = UDim2.new(0.5, 0, 1, -150),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.25,
		Visible = false,
	}, gui)
	corner(flight, 16)
	local heightText = label(flight, "", UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 4), Color3.new(1, 1, 1))
	local hBg = new("Frame", { Size = UDim2.new(1, -20, 0, 20), Position = UDim2.fromOffset(10, 42), BackgroundColor3 = Color3.fromRGB(10, 30, 50), BorderSizePixel = 0 }, flight)
	corner(hBg, 8)
	local skyTop = Config.Layers[#Config.Layers].top
	for _, layer in Config.Layers do
		new("Frame", {
			Size = UDim2.new(0, 2, 1, 0),
			Position = UDim2.fromScale(layer.bottom / skyTop, 0),
			BackgroundColor3 = layer.color,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, hBg)
	end
	local hFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0 }, hBg)
	corner(hFill, 8)
	local recordMark = new("TextLabel", {
		Size = UDim2.fromOffset(20, 20),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundTransparency = 1,
		Text = "🏁",
		TextScaled = true,
		ZIndex = 4,
	}, hBg)

	-- Mensajes
	toastLabel = label(gui, "", UDim2.fromOffset(520, 40), UDim2.new(0.5, -260, 1, -200), Color3.new(1, 1, 1), {
		Visible = false,
		TextStrokeTransparency = 0.2,
		ZIndex = 30,
	})

	local lastCoins = 0
	RunService.Heartbeat:Connect(function()
		local data = State.data
		local c = (player:GetAttribute("Coins") :: number?) or (data and data.coins) or 0
		if c ~= lastCoins then
			coins.Text = "💰 " .. Config.formatNumber(c)
			if c > lastCoins + 1 and lastCoins > 0 and (c - lastCoins) > ((player:GetAttribute("Income") :: number?) or 0) * 1.5 then
				pop(money)
			end
			lastCoins = c
		end
		local inc = (player:GetAttribute("Income") :: number?) or (data and data.income) or 0
		income.Text = "+" .. Config.formatNumber(inc) .. "/s"

		-- Racha
		local lvl = data and data.streak or 0
		if lvl > 0 and data and data.streakExpires then
			streak.Visible = true
			streakText.Text = string.format("🔥 RACHA ×%s", tostring(Config.streakMultiplier(lvl)))
			local left = data.streakExpires - State.serverNow()
			if player:GetAttribute("Flying") then
				left = Config.Streak.timeout
			end
			bar.Size = UDim2.fromScale(math.clamp(left / Config.Streak.timeout, 0, 1), 1)
		else
			streak.Visible = false
		end
		fire.Visible = lvl >= #Config.Streak.multipliers - 1
		-- Energía
		local e = (player:GetAttribute("Energy") :: number?) or (data and data.energy) or 0
		local emax = (player:GetAttribute("EnergyMax") :: number?) or (data and data.energyMax) or 3
		energyText.Text = string.format("⚡ %d/%d", e, emax)
		eFill.Size = UDim2.fromScale((player:GetAttribute("EnergyProgress") :: number?) or 0, 1)

		-- Vuelo
		local h = FlightController.height()
		if FlightController.isFlying() and h then
			flight.Visible = true
			local li = Config.layerForHeight(h)
			local layerName = if li then Config.Layers[li].name elseif h < Config.Layers[1].bottom then "Suelo" else "Más allá"
			local c = FlightController.combo()
			heightText.Text = string.format("↑ %d m · %s%s", math.max(0, math.floor(h)), layerName, if c > 1 then "  · ×" .. c else "")
			hFill.Size = UDim2.fromScale(math.clamp(h / skyTop, 0, 1), 1)
			hFill.BackgroundColor3 = if li then Config.Layers[li].color else ACCENT
			local best = data and data.bestHeight or 0
			recordMark.Visible = best > 0
			recordMark.Position = UDim2.fromScale(math.clamp(best / skyTop, 0, 1), 0)
		else
			flight.Visible = false
		end
	end)
end

local function buildButtons()
	local bar = new("Frame", {
		Size = UDim2.fromOffset(372, 104),
		Position = UDim2.new(0.5, 0, 1, -12),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
	}, gui)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 12),
	}, bar)
	local defs = {
		{ "Criaturas", "🐟\nCriaturas", Color3.fromRGB(40, 140, 220) },
		{ "Nido", "🥚\nNido", Color3.fromRGB(230, 150, 40) },
		{ "Ruleta", "🎡\nRuleta", Color3.fromRGB(220, 70, 170) },
	}
	for _, d in defs do
		local b = button(bar, d[2], UDim2.fromOffset(116, 100), UDim2.new(), d[3])
		b.MouseButton1Click:Connect(function()
			togglePanel(d[1])
		end)
		if d[1] == "Ruleta" then
			local badge = new("TextLabel", {
				Size = UDim2.fromOffset(64, 26),
				Position = UDim2.new(1, -40, 0, -12),
				BackgroundColor3 = Color3.fromRGB(255, 60, 60),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = FONT,
				Text = "",
				ZIndex = 3,
			}, b)
			corner(badge, 13)
			RunService.Heartbeat:Connect(function()
				local spins = (player:GetAttribute("Spins") :: number?) or (State.data and State.data.spins) or 0
				if spins > 0 then
					badge.Text = tostring(spins)
					badge.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
				else
					local charge = (player:GetAttribute("RouletteCharge") :: number?) or 0
					local fast = player:GetAttribute("RouletteFast")
					badge.Text = formatTime((Config.Roulette.chargeTime - charge) / (if fast then 2 else 1))
					badge.BackgroundColor3 = Color3.fromRGB(80, 80, 100)
				end
			end)
		elseif d[1] == "Nido" then
			local badge = new("TextLabel", {
				Size = UDim2.fromOffset(30, 30),
				Position = UDim2.new(1, -20, 0, -12),
				BackgroundColor3 = Color3.fromRGB(80, 220, 80),
				TextColor3 = Color3.new(1, 1, 1),
				TextScaled = true,
				Font = FONT,
				Text = "!",
				Visible = false,
				ZIndex = 3,
			}, b)
			corner(badge, 15)
			RunService.Heartbeat:Connect(function()
				local data = State.data
				badge.Visible = data ~= nil and data.nest.readyAt ~= nil and State.serverNow() >= data.nest.readyAt
			end)
		end
	end
end

function UI.init()
	gui = new("ScreenGui", {
		Name = "Main",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))

	buildHud()
	buildButtons()
	buildCreaturesPanel()
	buildNestPanel()
	buildRoulettePanel()
	buildShopPanel()

	State.Changed:Connect(function()
		if openPanel and refreshers[openPanel] then
			refreshers[openPanel]()
		end
	end)

	Remotes.event("OpenShop").OnClientEvent:Connect(function()
		if openPanel ~= "Tienda" then
			togglePanel("Tienda")
		end
	end)

	Remotes.event("FlightEnded").OnClientEvent:Connect(function(info)
		local text = string.format("%s%d m · %d capturas", if info.record then "🏁 ¡RÉCORD! " else "", info.height, info.catches)
		if info.ringCoins > 0 then
			text ..= string.format(" · +%s 💰", Config.formatNumber(info.ringCoins))
		end
		if info.counted then
			text ..= string.format(" · 🔥 Racha ×%s", tostring(Config.streakMultiplier(info.streak)))
		end
		toast(text, Color3.fromRGB(150, 230, 255))
	end)
end

return UI
