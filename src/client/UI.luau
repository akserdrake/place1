--!strict
-- Interfaz: HUD (dinero, racha, maná, récord) + 3 botones (Criaturas, Ruleta, Tienda).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local State = require(script.Parent.State)
local Reveal = require(script.Parent.Reveal)
local PortalController = require(script.Parent.PortalController)

local UI = {}

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne
local DARK = Color3.fromRGB(18, 24, 40)
local PANEL = Color3.fromRGB(28, 36, 58)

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
	local p = makePanel("Criaturas", "🐾 Mis criaturas", Color3.fromRGB(120, 220, 255))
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
		info.Text = string.format("Pedestales: %d · Descubiertas: %d/%d · Vende con doble toque", data.slots, discovered, total)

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
			label(empty, "¡Pulsa CONJURAR para conseguir criaturas!", UDim2.fromScale(1, 1), UDim2.new(), nil)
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

	-- Maná (se carga también estando AFK) + suerte + récord
	local energy = new("Frame", {
		Size = UDim2.fromOffset(170, 96),
		Position = UDim2.fromOffset(12, 130),
		BackgroundColor3 = DARK,
		BackgroundTransparency = 0.2,
	}, gui)
	corner(energy, 14)
	stroke(energy, Color3.fromRGB(180, 110, 255), 2)
	local energyText = label(energy, "🔮 0/20", UDim2.new(1, -16, 0, 28), UDim2.fromOffset(8, 4), Color3.fromRGB(220, 180, 255))
	local eBg = new("Frame", { Size = UDim2.new(1, -16, 0, 8), Position = UDim2.fromOffset(8, 36), BackgroundColor3 = Color3.fromRGB(30, 10, 50), BorderSizePixel = 0 }, energy)
	corner(eBg, 4)
	local eFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(180, 110, 255), BorderSizePixel = 0 }, eBg)
	corner(eFill, 4)
	local luckText = label(energy, "", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 48), Color3.fromRGB(150, 255, 150), { TextXAlignment = Enum.TextXAlignment.Left })
	local recordText = label(energy, "", UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 70), Color3.fromRGB(255, 220, 90), { TextXAlignment = Enum.TextXAlignment.Left })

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
			bar.Size = UDim2.fromScale(math.clamp(left / Config.Streak.timeout, 0, 1), 1)
		else
			streak.Visible = false
		end
		fire.Visible = lvl >= #Config.Streak.multipliers - 1
		-- Maná, suerte y récord
		local e = (player:GetAttribute("Mana") :: number?) or (data and data.mana) or 0
		local emax = (player:GetAttribute("ManaMax") :: number?) or (data and data.manaMax) or 20
		energyText.Text = string.format("🔮 Maná %d/%d", e, emax)
		eFill.Size = UDim2.fromScale((player:GetAttribute("ManaProgress") :: number?) or 0, 1)
		local luck = (data and data.luck or 1) * Config.streakMultiplier(lvl)
		luckText.Text = string.format("🍀 Suerte ×%.2f", luck)
		local best = data and data.bestWorld or 0
		recordText.Text = if best > 0 then string.format("🏁 Récord: mundo %d", best) else "🏁 Récord: -"

		-- Durante el viaje por los portales se esconde el HUD
		local hide = PortalController.isBusy()
		money.Visible = not hide
		energy.Visible = not hide
		if hide then
			streak.Visible = false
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
		{ "Criaturas", "🐾\nCriaturas", Color3.fromRGB(40, 140, 220) },
		{ "Ruleta", "🎡\nRuleta", Color3.fromRGB(220, 70, 170) },
		{ "Tienda", "🛒\nTienda", Color3.fromRGB(240, 150, 30) },
	}
	-- Los botones aparecen tras la primera criatura: al principio solo hay que conjurar
	RunService.Heartbeat:Connect(function()
		local data = State.data
		bar.Visible = data ~= nil and (data.totalCaught or 0) > 0 and not PortalController.isBusy()
	end)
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
	buildRoulettePanel()
	buildShopPanel()

	State.Changed:Connect(function()
		if openPanel and refreshers[openPanel] then
			refreshers[openPanel]()
		end
	end)

	PortalController.setToast(toast)
end

return UI
