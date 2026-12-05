--!strict
-- Animaciones de revelación por rareza. Pensadas para verse bien en vídeo vertical:
-- todo lo importante ocurre en el centro de la pantalla.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local EggModel = require(ReplicatedStorage.Shared.EggModel)

local Reveal = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local queue: { () -> () } = {}
local running = false
local currentPopup: Frame? = nil

local FONT = Enum.Font.FredokaOne

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function tween(obj: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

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

local function corner(parent: Instance, radius: number?)
	new("UICorner", { CornerRadius = if radius then UDim.new(0, radius) else UDim.new(1, 0) }, parent)
end

local function sound(pitch: number, volume: number?)
	local s = new("Sound", {
		SoundId = "rbxasset://sounds/electronicpingshort.wav",
		PlaybackSpeed = pitch,
		Volume = volume or 0.6,
	}, SoundService)
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(4, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function rarityOf(id: string)
	return Config.Rarities[Config.Creatures[id].rarity]
end

-- Visor 3D que gira con la criatura
local function viewport(id: string, shiny: boolean, parent: Instance, size: UDim2, pos: UDim2): (ViewportFrame, () -> ())
	local vf = new("ViewportFrame", {
		Size = size,
		Position = pos,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(200, 200, 210),
		LightColor = Color3.new(1, 1, 1),
		LightDirection = Vector3.new(-1, -1, -1),
	}, parent)
	local model = CreatureModel.build(id, shiny, 1)
	model.Parent = vf
	local cam = new("Camera", { FieldOfView = 40 }, vf)
	vf.CurrentCamera = cam
	local _, ext = model:GetBoundingBox()
	local dist = ext.Magnitude * 1.5 + 2
	local conn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		model:PivotTo(CFrame.Angles(0, t * 1.4, 0) * CFrame.new(0, math.sin(t * 2) * 0.15, 0))
		cam.CFrame = CFrame.lookAt(Vector3.new(0, ext.Y * 0.6, -dist), Vector3.new(0, ext.Y * 0.45, 0))
	end)
	return vf, function()
		conn:Disconnect()
	end
end

-- Temblor de cámara
local function shake(intensity: number, duration: number)
	local start = os.clock()
	local name = "RevealShake" .. tostring(start)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		local k = 1 - (os.clock() - start) / duration
		if k <= 0 then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local i = intensity * k
		cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * i, (math.random() - 0.5) * i, 0) * CFrame.Angles(0, 0, (math.random() - 0.5) * i * 0.02)
	end)
end

local function fovPunch(to: number, duration: number)
	local cam = workspace.CurrentCamera
	local base = 70
	tween(cam, duration * 0.3, { FieldOfView = to }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	task.delay(duration, function()
		tween(cam, 0.6, { FieldOfView = base })
	end)
end

-- Rayos giratorios detrás de la criatura
local function rays(parent: Instance, color: Color3, count: number): Frame
	local holder = new("Frame", {
		Size = UDim2.fromOffset(900, 900),
		Position = UDim2.fromScale(0.5, 0.45),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
	}, parent)
	for i = 1, count do
		local ray = new("Frame", {
			Size = UDim2.new(0, 46, 0.5, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			Rotation = (i / count) * 360,
		}, holder)
		new("UIGradient", {
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.2) }),
			Rotation = 90,
		}, ray)
		-- Rotar respecto al centro del contenedor
		ray.Position = UDim2.fromScale(0.5, 0.5)
	end
	-- Los rayos giran alrededor de su base: usamos un truco con un pivot por rayo
	for _, ray in holder:GetChildren() do
		if ray:IsA("Frame") then
			local r = ray.Rotation
			local rad = math.rad(r)
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.new(0.5, math.sin(rad) * 225, 0.5, -math.cos(rad) * 225)
		end
	end
	return holder
end

local function ring(parent: Instance, color: Color3, delay: number)
	task.delay(delay, function()
		local r = new("Frame", {
			Size = UDim2.fromOffset(60, 60),
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, parent)
		corner(r)
		local stroke = new("UIStroke", { Color = color, Thickness = 10, Transparency = 0 }, r)
		tween(r, 0.9, { Size = UDim2.fromOffset(700, 700) }, Enum.EasingStyle.Quart)
		tween(stroke, 0.9, { Transparency = 1, Thickness = 2 })
		task.delay(1, function()
			r:Destroy()
		end)
	end)
end

local function confetti(parent: Instance, colors: { Color3 }, count: number)
	for _ = 1, count do
		local c = new("Frame", {
			Size = UDim2.fromOffset(math.random(8, 16), math.random(14, 24)),
			Position = UDim2.new(math.random(), 0, -0.05, 0),
			BackgroundColor3 = colors[math.random(1, #colors)],
			BorderSizePixel = 0,
			Rotation = math.random(0, 360),
		}, parent)
		local fall = 1.6 + math.random() * 1.4
		tween(c, fall, {
			Position = UDim2.new(c.Position.X.Scale + (math.random() - 0.5) * 0.3, 0, 1.1, 0),
			Rotation = c.Rotation + math.random(-540, 540),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		task.delay(fall, function()
			c:Destroy()
		end)
	end
end

local function bounceText(label: TextLabel)
	local scale = new("UIScale", { Scale = 0 }, label)
	tween(scale, 0.45, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	return scale
end

----------------------------------------------------------------------
-- Popup pequeño (Común y Rara): no bloquea
----------------------------------------------------------------------
local function popup(id: string, shiny: boolean, source: string?)
	local rarity = rarityOf(id)
	local data = Config.Creatures[id]
	if currentPopup then
		currentPopup:Destroy()
	end
	local frame = new("Frame", {
		Size = UDim2.fromOffset(260, 92),
		Position = UDim2.fromScale(0.5, 0.2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(15, 20, 35),
		BackgroundTransparency = 0.15,
	}, gui)
	currentPopup = frame
	corner(frame, 18)
	new("UIStroke", { Color = rarity.color, Thickness = 3 }, frame)
	local _, stop = viewport(id, shiny, frame, UDim2.fromOffset(84, 84), UDim2.fromOffset(46, 46))
	new("TextLabel", {
		Size = UDim2.new(1, -100, 0, 34),
		Position = UDim2.fromOffset(92, 12),
		BackgroundTransparency = 1,
		Text = (if shiny then "✨ " else "") .. data.name,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
	}, frame)
	new("TextLabel", {
		Size = UDim2.new(1, -100, 0, 26),
		Position = UDim2.fromOffset(92, 50),
		BackgroundTransparency = 1,
		Text = rarity.name .. (if source == "bell" then "  🔔" else ""),
		TextColor3 = rarity.color,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = FONT,
	}, frame)
	local scale = new("UIScale", { Scale = 0.2 }, frame)
	tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	if rarity.order >= 2 then
		ring(gui, rarity.color, 0)
		sound(1.3, 0.5)
	else
		sound(1.6, 0.35)
	end
	task.delay(1.6, function()
		if frame.Parent then
			tween(scale, 0.2, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			task.delay(0.22, function()
				stop()
				frame:Destroy()
			end)
		end
	end)
end

----------------------------------------------------------------------
-- Revelación grande (Épica en adelante): bloquea y va en cola
----------------------------------------------------------------------
local function oddsText(odds: number?): string
	if not odds then
		return ""
	end
	if odds >= 0.5 then
		return string.format("Probabilidad: %d %%", math.floor(odds * 100 + 0.5))
	end
	return "Probabilidad: 1 entre " .. Config.formatNumber(math.max(1, math.floor(1 / odds + 0.5)))
end

-- Nivel de espectáculo: la rareza, subida si la tirada era muy improbable o brillante
local function levelOf(id: string, shiny: boolean, odds: number?): number
	local order = rarityOf(id).order
	local o = odds or 1
	local oddsTier = if o < 1 / 10000 then 6 elseif o < 1 / 1000 then 5 elseif o < 1 / 150 then 4 elseif o < 1 / 25 then 3 else 1
	local lvl = math.max(order, oddsTier)
	if shiny then
		lvl += 1
	end
	return math.clamp(lvl, 1, 6)
end

local function big(id: string, shiny: boolean, odds: number?)
	local rarity = rarityOf(id)
	local data = Config.Creatures[id]
	local order = levelOf(id, shiny, odds)
	local isSecret = order >= 6
	local isMythic = order >= 5

	local layer = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, gui)
	local dim = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, layer)

	-- Fase previa: oscuridad total para míticas/secretas
	if isMythic then
		tween(dim, 0.4, { BackgroundTransparency = 0 })
		sound(0.5, 0.9)
		shake(0.6, 1.2)
		task.wait(0.9)
		local flash = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.6),
			BorderSizePixel = 0,
		}, layer)
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		task.delay(0.7, function()
			flash:Destroy()
		end)
		tween(dim, 0.5, { BackgroundTransparency = 0.15 })
	else
		tween(dim, 0.3, { BackgroundTransparency = if order >= 4 then 0.25 else 0.45 })
	end

	local rayHolder = rays(layer, rarity.color, if order >= 4 then 16 else 10)
	local rayConn = RunService.RenderStepped:Connect(function(dt)
		rayHolder.Rotation += dt * (if isMythic then 40 else 20)
	end)

	for i = 0, (if isMythic then 4 else 2) do
		ring(layer, rarity.color, i * 0.25)
	end

	local vf, stop = viewport(id, shiny, layer, UDim2.fromOffset(300, 300), UDim2.fromScale(0.5, 0.45))
	local vscale = new("UIScale", { Scale = 0 }, vf)
	tween(vscale, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)

	local title = new("TextLabel", {
		Size = UDim2.fromOffset(700, 80),
		Position = UDim2.fromScale(0.5, 0.23),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "¡" .. string.upper(rarity.name) .. "!",
		TextColor3 = rarity.color,
		TextScaled = true,
		Font = FONT,
	}, layer)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 4 }, title)
	bounceText(title)

	local nameLabel = new("TextLabel", {
		Size = UDim2.fromOffset(700, 60),
		Position = UDim2.fromScale(0.5, 0.7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = data.name,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
	}, layer)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 3 }, nameLabel)

	local incomeLabel = new("TextLabel", {
		Size = UDim2.fromOffset(500, 34),
		Position = UDim2.fromScale(0.5, 0.77),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "+" .. Config.formatNumber(Config.creatureIncome(id, shiny)) .. " 💰/s" .. (if shiny then "   ✨ BRILLANTE ×" .. Config.ShinyMultiplier else ""),
		TextColor3 = if shiny then Color3.fromRGB(255, 230, 100) else Color3.fromRGB(180, 255, 180),
		TextScaled = true,
		Font = FONT,
	}, layer)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, incomeLabel)

	if odds then
		local oddsLabel = new("TextLabel", {
			Size = UDim2.fromOffset(500, 30),
			Position = UDim2.fromScale(0.5, 0.83),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = oddsText(odds),
			TextColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.4),
			TextScaled = true,
			Font = FONT,
		}, layer)
		new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, oddsLabel)
		oddsLabel.Name = "Odds"
		oddsLabel.Visible = false
	end
	incomeLabel.Visible = false

	-- La criatura empieza como SILUETA negra y el nombre como huecos: "Z _ R _ _"
	vf.ImageColor3 = Color3.new(0, 0, 0)
	local letters = {}
	for _, cp in utf8.codes(data.name) do
		table.insert(letters, utf8.char(cp))
	end
	local shown = {}
	local function render()
		local out = {}
		for k, ch in letters do
			if ch == " " then
				table.insert(out, "  ")
			elseif shown[k] then
				table.insert(out, ch)
			else
				table.insert(out, "_")
			end
		end
		nameLabel.Text = table.concat(out, " ")
	end
	render()

	-- Brillo en los bordes del color de la rareza
	local edges = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, layer)
	for _, rot in { 0, 90 } do
		local e = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rarity.color, BorderSizePixel = 0 }, edges)
		new("UIGradient", {
			Rotation = rot,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.14, 1), NumberSequenceKeypoint.new(0.86, 1), NumberSequenceKeypoint.new(1, 0.45) }),
		}, e)
	end
	edges.Visible = false

	local tapLabel = new("TextLabel", {
		Size = UDim2.fromOffset(400, 24),
		Position = UDim2.fromScale(0.5, 0.92),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "Toca para continuar",
		TextColor3 = Color3.fromRGB(230, 230, 240),
		TextScaled = true,
		Font = FONT,
		Visible = false,
	}, layer)
	new("UIStroke", { Color = Color3.new(0, 0, 0), Thickness = 2 }, tapLabel)

	sound(if isMythic then 0.8 else 1, 0.8)
	fovPunch(if isMythic then 55 else 62, if isMythic then 3 else 1.6)
	if order >= 4 then
		shake(if isMythic then 1.4 else 0.8, 1)
		confetti(layer, { rarity.color, Color3.new(1, 1, 1), Color3.fromRGB(255, 230, 100) }, if isMythic then 70 else 40)
	end

	-- Secreta: el título y la pantalla se vuelven locos antes del ahorcado
	if isSecret then
		local glyphs = "#@%&?!$*"
		local t0 = os.clock()
		while os.clock() - t0 < 1.3 do
			local s = ""
			for _ = 1, #data.name do
				local k = math.random(1, #glyphs)
				s ..= glyphs:sub(k, k)
			end
			nameLabel.Text = s
			title.Text = if math.random() < 0.5 then "¿¿¿ ??? ???" else "¡¡?????!!"
			title.TextColor3 = Color3.fromHSV(math.random(), 0.8, 1)
			layer.Position = UDim2.fromOffset(math.random(-8, 8), math.random(-8, 8))
			task.wait(0.05)
		end
		layer.Position = UDim2.fromOffset(0, 0)
		title.Text = "¡" .. string.upper(rarity.name) .. "!"
		render()
		local hueConn = RunService.RenderStepped:Connect(function()
			title.TextColor3 = Color3.fromHSV((os.clock() * 0.5) % 1, 0.7, 1)
		end)
		task.delay(3, function()
			hueConn:Disconnect()
		end)
	end

	-- Ahorcado: las letras aparecen en orden aleatorio, cada vez más lento
	local order2 = {}
	for k, ch in letters do
		if ch ~= " " then
			table.insert(order2, k)
		end
	end
	for k = #order2, 2, -1 do
		local j = math.random(1, k)
		order2[k], order2[j] = order2[j], order2[k]
	end
	local total = 0.9 + order * 0.25
	for k, idx in order2 do
		if k == #order2 then
			task.wait(0.35 + order * 0.08) -- la última letra se hace esperar
		else
			task.wait(total / #order2)
		end
		shown[idx] = true
		render()
		sound(1 + k * 0.06, 0.35)
		local sc = nameLabel:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, nameLabel)
		;(sc :: UIScale).Scale = 1.15
		tween(sc :: UIScale, 0.15, { Scale = 1 })
	end
	-- ¡Revelado! la silueta toma color, nombre en el color de la rareza
	local flashF = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0 }, layer)
	tween(flashF, 0.5, { BackgroundTransparency = 1 })
	task.delay(0.55, function()
		flashF:Destroy()
	end)
	nameLabel.Text = data.name
	nameLabel.TextColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.25)
	bounceText(nameLabel)
	tween(vf, 0.4, { ImageColor3 = Color3.new(1, 1, 1) })
	edges.Visible = true
	incomeLabel.Visible = true
	bounceText(incomeLabel)
	local oddsL = layer:FindFirstChild("Odds") :: TextLabel?
	if oddsL then
		oddsL.Visible = true
		bounceText(oddsL)
	end
	sound(1.4, 0.8)
	shake(0.3 + order * 0.1, 0.4)
	ring(layer, rarity.color, 0)

	local hold = if isSecret then 3.4 elseif isMythic then 3.4 elseif order >= 4 then 3 else 2.4
	local clicked = false
	local inputConn = game:GetService("UserInputService").InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space then
			clicked = true
		end
	end)
	task.wait(0.8)
	tapLabel.Visible = true
	local h0 = os.clock()
	while os.clock() - h0 < hold and not clicked do
		task.wait()
	end
	inputConn:Disconnect()

	tween(vscale, 0.3, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tween(dim, 0.4, { BackgroundTransparency = 1 })
	for _, d in layer:GetDescendants() do
		if d:IsA("TextLabel") then
			tween(d, 0.3, { TextTransparency = 1 })
		elseif d:IsA("UIStroke") then
			tween(d, 0.3, { Transparency = 1 })
		elseif d:IsA("Frame") and d ~= dim then
			tween(d, 0.3, { BackgroundTransparency = 1 })
		end
	end
	task.wait(0.45)
	rayConn:Disconnect()
	stop()
	layer:Destroy()
end

local function pump()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while #queue > 0 do
			local job = table.remove(queue, 1) :: () -> ()
			local ok, err = pcall(job)
			if not ok then
				warn("[Reveal]", err)
			end
		end
		running = false
	end)
end

----------------------------------------------------------------------
-- API pública
----------------------------------------------------------------------
function Reveal.show(id: string, shiny: boolean, source: string?)
	local order = rarityOf(id).order
	if order <= 2 then
		popup(id, shiny, source)
	else
		table.insert(queue, function()
			big(id, shiny)
		end)
		pump()
	end
end

-- Huevo que tiembla y se agrieta; el color de las grietas anticipa la rareza.
-- onDone se llama cuando termina la animación del huevo.
function Reveal.egg(id: string, shiny: boolean, world: number?, odds: number?)
	table.insert(queue, function()
		local rarity = rarityOf(id)
		local level = levelOf(id, shiny, odds)
		local layer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10 }, gui)
		local dim = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, layer)
		tween(dim, 0.3, { BackgroundTransparency = 0.35 })
		-- Rayos del color de la rareza: anticipan lo que va a salir
		local rayFrame = rays(layer, rarity.color, 12)
		rayFrame.Position = UDim2.fromScale(0.5, 0.48)
		local vf = new("ViewportFrame", {
			Size = UDim2.fromOffset(360, 360),
			Position = UDim2.fromScale(0.5, 0.48),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Ambient = Color3.fromRGB(210, 210, 220),
			LightColor = Color3.new(1, 1, 1),
			LightDirection = Vector3.new(-1, -1, -1),
			ZIndex = 12,
		}, layer)
		local egg = EggModel.build(world or 1, 1)
		egg.Parent = vf
		local cam = new("Camera", { FieldOfView = 40 }, vf)
		vf.CurrentCamera = cam
		local h = egg:GetAttribute("Height") :: number
		cam.CFrame = CFrame.lookAt(Vector3.new(0, h * 0.55, -h * 2.4), Vector3.new(0, h * 0.5, 0))

		local duration = 2.2 + level * 0.35
		local t0 = os.clock()
		local nextCrack = 1
		while os.clock() - t0 < duration do
			local k = (os.clock() - t0) / duration
			local wob = math.sin(os.clock() * (20 + k * 30)) * math.rad(4 + k * 16)
			egg:PivotTo(CFrame.Angles(0, os.clock() * 0.8, 0) * CFrame.Angles(0, 0, wob))
			rayFrame.Size = UDim2.fromOffset(200 + k * 360, 200 + k * 360)
			if k > nextCrack / 7 then
				sound(0.8 + nextCrack * 0.1, 0.4)
				nextCrack += 1
				if level >= 4 then
					shake(0.2 + level * 0.1, 0.25)
				end
			end
			task.wait()
		end
		local flash = new("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = rarity.color:Lerp(Color3.new(1, 1, 1), 0.5),
			BorderSizePixel = 0,
			ZIndex = 20,
		}, layer)
		tween(flash, 0.5, { BackgroundTransparency = 1 })
		vf:Destroy()
		rayFrame:Destroy()
		tween(dim, 0.3, { BackgroundTransparency = 1 })
		task.wait(0.35)
		layer:Destroy()
		big(id, shiny, odds)
	end)
	pump()
end

-- Anuncio a todo el servidor
function Reveal.announce(playerName: string, id: string, shiny: boolean, tag: string?)
	local rarity = rarityOf(id)
	local data = Config.Creatures[id]
	local banner = new("Frame", {
		Size = UDim2.fromOffset(560, 56),
		Position = UDim2.new(0.5, 0, 0, -80),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromRGB(15, 10, 25),
		BackgroundTransparency = 0.1,
		ZIndex = 20,
	}, gui)
	corner(banner, 16)
	new("UIStroke", { Color = rarity.color, Thickness = 3 }, banner)
	new("TextLabel", {
		Size = UDim2.new(1, -20, 1, -10),
		Position = UDim2.fromOffset(10, 5),
		BackgroundTransparency = 1,
		RichText = true,
		Text = string.format(
			'🌟 <b>%s</b> ha conseguido <font color="#%s"><b>%s%s</b></font> (%s)',
			playerName,
			rarity.color:ToHex(),
			if shiny then "✨ " else "",
			(if tag and tag ~= "" then tag .. " " else "") .. data.name,
			rarity.name
		),
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
		ZIndex = 21,
	}, banner)
	tween(banner, 0.4, { Position = UDim2.new(0.5, 0, 0, 6) }, Enum.EasingStyle.Back)
	task.delay(4.5, function()
		tween(banner, 0.3, { Position = UDim2.new(0.5, 0, 0, -80) })
		task.delay(0.35, function()
			banner:Destroy()
		end)
	end)
end

function Reveal.isBusy(): boolean
	return running
end

function Reveal.init()
	gui = new("ScreenGui", {
		Name = "Reveal",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 50,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
end

return Reveal
