--!strict
-- El viaje al conjurar en el portal comunitario:
--   1. La cámara se lanza contra el portal y aparece en el MUNDO 1 (los mundos existen de verdad:
--      PortalWorlds los construye una vez, lejos del mapa).
--   2. La energía del hechizo (un orbe) vuela por el cañón de cada mundo y cruza sus portales.
--      El servidor ya decidió hasta qué mundo llega; el portal siguiente intenta abrirse y la
--      rechaza: el orbe sale despedido y cae al suelo.
--   3. INVOCACIÓN: donde cae se dibuja un círculo mágico, se alzan pilares de luz, la energía se
--      concentra, un rayo baja del cielo y el huevo surge de la nada. Cuanto más rara es la
--      criatura de dentro (y menos probable la tirada), más espectacular (sin decir cuál es).
-- Clic / toque / E: salta el vuelo; en la invocación, salta al final.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local WandModel = require(ReplicatedStorage.Shared.WandModel)
local State = require(script.Parent.State)
local PW = require(script.Parent.PortalWorlds)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)

local PortalController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local WHITE = Color3.new(1, 1, 1)
local NWORLDS = #Config.Worlds

local busy = false
local active = false -- hay una cinemática en marcha (acepta "saltar")
local skip = false
local gui: ScreenGui
local onToast: ((string, Color3?, string?) -> ())? = nil

-- Interfaz del viaje
local flash: Frame
local vignette: Frame
local speedLines: Frame
local raysFrame: Frame
local banner: Frame
local bannerName: TextLabel
local bannerDist: TextLabel
local worldTitle: TextLabel
local subTitle: TextLabel
local chanceLabel: TextLabel
local oddsLabel: TextLabel
local tapLabel: TextLabel
local progress: Frame
local dots: { Frame } = {}

local HINTS = {
	"Algo pequeño se mueve dentro…",
	"Algo RARO late dentro…",
	"¡Una energía ÉPICA sale del huevo!",
	"¡¡UN PODER LEGENDARIO!!",
	"¡¡¿¿QUÉ ES ESTO??!! ¡MÍTICO!",
	"¿¿¿ ??? ???",
}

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

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = new("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
	if shape then
		p.Shape = shape
	end
	return p
end

local function sound(pitch: number, volume: number?)
	Sounds.play("click", (volume or 0.5) * 0.8, pitch)
end

-- espera que se corta si el jugador pulsa "saltar"
local function swait(t: number)
	local t0 = os.clock()
	while os.clock() - t0 < t and not skip do
		task.wait()
	end
end

local function tierOf(result: { [string]: any }): number
	local order = 1
	if result.rarity and Config.Rarities[result.rarity] then
		order = Config.Rarities[result.rarity].order
	end
	local odds = result.odds or 1
	local oddsTier = if odds < 1 / 10000 then 6 elseif odds < 1 / 1000 then 5 elseif odds < 1 / 150 then 4 elseif odds < 1 / 25 then 3 elseif odds < 1 / 5 then 2 else 1
	local tier = math.max(order, oddsTier)
	if result.shiny then
		tier += 1
	end
	return math.clamp(tier, 1, 7)
end

local function oddsText(odds: number): string
	if odds >= 0.5 then
		return string.format("Probabilidad: %d %%", math.floor(odds * 100 + 0.5))
	end
	return "Probabilidad: 1 entre " .. Config.formatNumber(math.max(1, math.floor(1 / odds + 0.5)))
end

local function lightning(parent: Instance, from: Vector3, to: Vector3, color: Color3)
	local pts = { from }
	for k = 1, 5 do
		table.insert(pts, from:Lerp(to, k / 6) + Vector3.new(math.random(-3, 3), math.random(-3, 3), math.random(-3, 3)))
	end
	table.insert(pts, to)
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local seg = part(parent, Vector3.new(0.45, 0.45, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color:Lerp(WHITE, 0.4), Enum.Material.Neon)
		tween(seg, 0.3, { Transparency = 1 })
		task.delay(0.35, function()
			seg:Destroy()
		end)
	end
end

----------------------------------------------------------------------
-- Overlay
----------------------------------------------------------------------
local function label(props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		TextScaled = true,
		FontFace = FONT,
		TextColor3 = WHITE,
		Text = "",
		Visible = false,
		ZIndex = 40,
	}, gui)
	for k, v in props do
		(l :: any)[k] = v
	end
	new("UIStroke", { Thickness = 4, Color = Color3.new(0, 0, 0), LineJoinMode = Enum.LineJoinMode.Round }, l)
	return l
end

local function pop(l: GuiObject, from: number)
	local s = l:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, l)
	;(s :: UIScale).Scale = from
	tween(s :: UIScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function buildOverlay()
	flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50 }, gui)

	-- Viñeta: bordes oscuros por los cuatro lados
	vignette = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 5 }, gui)
	for _, rot in { 0, 90 } do
		local v = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 5 }, vignette)
		new("UIGradient", {
			Rotation = rot,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.78, 1), NumberSequenceKeypoint.new(1, 0.15) }),
		}, v)
	end

	-- Líneas de velocidad alrededor del centro
	speedLines = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 6 }, gui)
	for k = 1, 28 do
		local holder = new("Frame", { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Rotation = k / 28 * 360 }, speedLines)
		new("Frame", {
			Name = "Line",
			Size = UDim2.fromOffset(4, 240),
			Position = UDim2.fromOffset(0, -580),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, holder)
	end

	-- Rayos de pantalla detrás del huevo
	raysFrame = new("Frame", { Size = UDim2.fromOffset(1400, 1400), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = 4 }, gui)
	for k = 1, 16 do
		local holder = new("Frame", { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Rotation = k / 16 * 360 }, raysFrame)
		local ray = new("Frame", {
			Name = "Ray",
			Size = UDim2.fromOffset(90, 700),
			Position = UDim2.fromOffset(0, -350),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = WHITE,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, holder)
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }, ray)
	end

	-- Cartel superior: mundo actual + distancia
	banner = new("Frame", {
		Size = UDim2.fromOffset(520, 92),
		Position = UDim2.new(0.5, 0, 0, 14),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 40,
	}, gui)
	local strip = new("Frame", { Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 50), BackgroundColor3 = Color3.fromRGB(20, 14, 40), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 40 }, banner)
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.8, 0), NumberSequenceKeypoint.new(1, 1) }) }, strip)
	bannerName = new("TextLabel", { Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0, 0.1), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = WHITE, Text = "", ZIndex = 41 }, strip)
	new("UIStroke", { Thickness = 3 }, bannerName)
	bannerDist = new("TextLabel", { Size = UDim2.new(1, 0, 0, 48), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = Color3.fromRGB(255, 230, 120), Text = "", ZIndex = 41 }, banner)
	new("UIStroke", { Thickness = 4 }, bannerDist)

	worldTitle = label({ Size = UDim2.new(0.9, 0, 0, 72), Position = UDim2.fromScale(0.5, 0.2) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 72) }, worldTitle)
	subTitle = label({ Size = UDim2.new(0.8, 0, 0, 42), Position = UDim2.fromScale(0.5, 0.29), TextColor3 = Color3.fromRGB(255, 220, 60) })
	new("UISizeConstraint", { MaxSize = Vector2.new(800, 42) }, subTitle)
	chanceLabel = label({ Size = UDim2.new(0.85, 0, 0, 36), Position = UDim2.fromScale(0.5, 0.78) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 36) }, chanceLabel)
	-- la probabilidad: el titular grande de arriba
	oddsLabel = label({ Size = UDim2.new(0.8, 0, 0, 62), Position = UDim2.fromScale(0.5, 0.09), TextColor3 = Color3.fromHex("ffe14a") })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 62) }, oddsLabel)
	tapLabel = label({ Size = UDim2.new(0.5, 0, 0, 22), Position = UDim2.fromScale(0.5, 0.93), TextColor3 = Color3.fromRGB(230, 230, 240) })
	new("UISizeConstraint", { MaxSize = Vector2.new(400, 22) }, tapLabel)

	-- Barra de mundos
	progress = new("Frame", { Size = UDim2.fromOffset(NWORLDS * 40, 34), Position = UDim2.new(0.5, 0, 0, 112), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Visible = false, ZIndex = 40 }, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 6) }, progress)
	for i in Config.Worlds do
		local d = new("Frame", { Size = UDim2.fromOffset(32, 32), BackgroundColor3 = Color3.fromRGB(40, 40, 60), LayoutOrder = i, ZIndex = 40 }, progress)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		new("UIStroke", { Thickness = 3, Color = Color3.new(0, 0, 0) }, d)
		new("TextLabel", { Name = "Num", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = tostring(i), TextScaled = true, FontFace = FONT, TextColor3 = WHITE, ZIndex = 41 }, d)
		dots[i] = d
	end
end

local function resetDots(best: number)
	for i, d in dots do
		d.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		local num = d:FindFirstChild("Num") :: TextLabel
		num.Text = tostring(i)
		d.Size = UDim2.fromOffset(32, 32)
	end
end

local function lightDot(i: number)
	local d = dots[i]
	if d then
		d.BackgroundColor3 = Config.Worlds[i].color
		d.Size = UDim2.fromOffset(46, 46)
		tween(d, 0.35, { Size = UDim2.fromOffset(32, 32) }, Enum.EasingStyle.Back)
	end
end

local function doFlash(t: number, color: Color3?)
	flash.BackgroundColor3 = color or WHITE
	flash.BackgroundTransparency = 0
	tween(flash, t, { BackgroundTransparency = 1 })
end

----------------------------------------------------------------------
-- Luz, niebla, HUD
----------------------------------------------------------------------
local saved: { [string]: any } = {}

local function tintCC(): ColorCorrectionEffect
	local cc = Lighting:FindFirstChild("PortalTint") :: ColorCorrectionEffect?
	if not cc then
		cc = new("ColorCorrectionEffect", { Name = "PortalTint" }, Lighting)
	end
	return cc :: ColorCorrectionEffect
end

local function setWorldLook(i: number, instant: boolean?)
	local t = PW.Themes[i]
	local w = Config.Worlds[i]
	local d = if instant then 0 else 0.4
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local function set(obj: Instance, props: { [string]: any })
		if instant then
			for k, v in props do
				(obj :: any)[k] = v
			end
		else
			tween(obj, d, props)
		end
	end
	if atm then
		set(atm, { Color = t.fog, Decay = t.fog:Lerp(Color3.new(0, 0, 0), 0.4), Density = 0.1, Haze = 0, Glare = 0, Offset = 0 })
	end
	set(tintCC(), { TintColor = WHITE:Lerp(w.color, 0.12), Saturation = 0.25, Contrast = 0.08 })
	set(Lighting, { Ambient = t.ambient, OutdoorAmbient = t.ambient })
	Lighting.ClockTime = t.clock
end

local function saveLook()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	saved = { ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient, clock = Lighting.ClockTime }
	if atm then
		saved.atm = { Color = atm.Color, Decay = atm.Decay, Density = atm.Density, Haze = atm.Haze, Offset = atm.Offset, Glare = atm.Glare }
	end
end

local function restoreLook()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm and saved.atm then
		for k, v in saved.atm do
			(atm :: any)[k] = v
		end
	end
	if saved.ambient then
		Lighting.Ambient = saved.ambient
		Lighting.OutdoorAmbient = saved.outdoor
		Lighting.ClockTime = saved.clock
	end
	local cc = tintCC()
	cc.TintColor = WHITE
	cc.Saturation = 0
	cc.Contrast = 0
	cc.Brightness = 0
end

local hiddenGuis: { ScreenGui } = {}
local function hideHUD()
	hiddenGuis = {}
	for _, g in player:WaitForChild("PlayerGui"):GetChildren() do
		if g:IsA("ScreenGui") and g ~= gui and g.Name ~= "Reveal" and g.Enabled then
			g.Enabled = false
			table.insert(hiddenGuis, g)
		end
	end
end

local function showHUD()
	for _, g in hiddenGuis do
		g.Enabled = true
	end
	hiddenGuis = {}
end

----------------------------------------------------------------------
-- Cámara: posición base + temblor + giro
----------------------------------------------------------------------
local camBase = CFrame.new()
local shakeAmp = 0
local roll = 0
local camConn: RBXScriptConnection? = nil

local function startCamera()
	camBase = camera.CFrame
	camConn = RunService.RenderStepped:Connect(function(dt)
		shakeAmp = math.max(0, shakeAmp - dt * 2.5)
		local t = os.clock()
		camera.CFrame = camBase * CFrame.new(math.sin(t * 61) * shakeAmp, math.cos(t * 53) * shakeAmp, 0) * CFrame.Angles(0, 0, roll)
	end)
end

local function stopCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	shakeAmp = 0
	roll = 0
end

local function moveCamera(to: CFrame, t: number, style: Enum.EasingStyle?)
	local value = new("CFrameValue", { Value = camBase })
	local conn = value.Changed:Connect(function(v)
		camBase = v
	end)
	local tw = tween(value, t, { Value = to }, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	tw.Completed:Wait()
	conn:Disconnect()
	value:Destroy()
end

----------------------------------------------------------------------
-- El orbe (la energía del hechizo)
----------------------------------------------------------------------
local function makeOrb(parent: Instance, color: Color3): (Part, ParticleEmitter)
	local orb = part(parent, Vector3.one * 3.2, CFrame.new(), color:Lerp(WHITE, 0.5), Enum.Material.Neon, Enum.PartType.Ball)
	orb.Name = "Orb"
	local shell = part(orb, Vector3.one * 5.5, CFrame.new(), color, Enum.Material.ForceField, Enum.PartType.Ball)
	new("WeldConstraint", { Part0 = orb, Part1 = shell }, orb)
	shell.Anchored = false
	new("PointLight", { Color = color, Range = 26, Brightness = 3 }, orb)
	local a0 = new("Attachment", { Position = Vector3.new(0, 1.2, 0) }, orb)
	local a1 = new("Attachment", { Position = Vector3.new(0, -1.2, 0) }, orb)
	new("Trail", {
		Attachment0 = a0,
		Attachment1 = a1,
		Lifetime = 0.35,
		LightEmission = 1,
		Color = ColorSequence.new(WHITE, color),
		Transparency = NumberSequence.new(0, 1),
		WidthScale = NumberSequence.new(1, 0),
		FaceCamera = true,
	}, orb)
	local em = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 60,
		Lifetime = NumberRange.new(0.3, 0.6),
		Speed = NumberRange.new(2, 6),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new(1.2, 0),
		LightEmission = 1,
		Color = ColorSequence.new(color),
	}, orb)
	return orb, em
end

-- Partículas del mundo flotando delante de la cámara (luciérnagas, ascuas, burbujas…)
local function makeMotes(parent: Instance): (BasePart, ParticleEmitter)
	local holder = part(parent, Vector3.new(60, 30, 60), CFrame.new(), WHITE)
	holder.Transparency = 1
	local em = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 40,
		Lifetime = NumberRange.new(1.5, 2.5),
		Speed = NumberRange.new(1, 3),
		SpreadAngle = Vector2.new(180, 180),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Box,
	}, holder)
	return holder, em
end

----------------------------------------------------------------------
-- 1-2. Entrada y vuelo por los mundos
----------------------------------------------------------------------
type Flight = { land: Vector3, orb: Part, temp: Folder }

local function enterPortal()
	local portal = workspace:FindFirstChild("Map") and (workspace :: any).Map:FindFirstChild("Portal")
	local home = portal and (portal :: Model).PrimaryPart
	Sounds.play("whoosh", 0.9)
	Sounds.duck(0.25, 0.6)
	if home then
		local p = (home :: BasePart).Position
		local side = if camera.CFrame.Position.Z >= p.Z then 1 else -1
		moveCamera(CFrame.lookAt(p + Vector3.new(0, 3, 30 * side), p), 0.35, Enum.EasingStyle.Quad)
		tween(camera, 0.45, { FieldOfView = 100 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		moveCamera(CFrame.lookAt(p + Vector3.new(0, 0, 1 * side), p - Vector3.new(0, 0, 10 * side)), 0.45, Enum.EasingStyle.Quad)
	end
end

local function gatePulse(temp: Instance, i: number, strong: boolean)
	local g = PW.gate(i)
	if not g then
		return
	end
	-- onda expansiva y destello del portal (efecto temporal: el portal sigue ahí)
	Fx.groundWave(temp, g.cf.Position, g.color, if strong then 60 else 36, 0.6)
	local r = Fx.ring(temp, g.cf * CFrame.Angles(math.rad(90), 0, 0), PW.GATE_R, 2.4, g.color:Lerp(WHITE, 0.4))
	local v = new("NumberValue", { Value = PW.GATE_R })
	v.Changed:Connect(function(x)
		Fx.setRingRadius(r, x)
		Fx.setRingColor(r, g.color:Lerp(WHITE, 0.4), math.clamp((x - PW.GATE_R) / 30, 0, 1))
	end)
	tween(v, 0.6, { Value = PW.GATE_R + 30 }, Enum.EasingStyle.Quart)
	task.delay(0.65, function()
		r:Destroy()
		v:Destroy()
	end)
	g.membrane.Transparency = 0
	tween(g.membrane, 0.5, { Transparency = 0.45 })
end

-- El borde del portal se va encendiendo: si da la vuelta entera (100 %) se abre.
-- Cuanto más probable es pasar, más rápido se llena; el portal que no se abre se queda corto.
local function fillGate(i: number, chance: number, passes: boolean): boolean
	local g = PW.gate(i)
	if not g then
		return passes
	end
	local n = #g.ring
	for _, p in g.ring do
		p.Color = Color3.fromRGB(55, 55, 70)
	end
	g.membrane.Transparency = 0.8
	local target = if passes then 1 else math.clamp(chance * (0.75 + math.random() * 0.2), 0.08, 0.93)
	local dur = math.clamp(0.25 + (1 - chance) ^ 1.5 * 2.2, 0.25, 2.4)
	if skip then
		dur = 0.12
	end
	chanceLabel.Text = string.format("%d %%", math.floor(chance * 100 + 0.5))
	chanceLabel.Visible = true
	local _, stopHum = Sounds.loop("energy", 0.35, 0.9 + i * 0.05)
	local lit = 0
	local t0 = os.clock()
	while true do
		local k = math.clamp((os.clock() - t0) / dur, 0, 1)
		-- se frena al final si no va a pasar (suspense)
		local eased = if passes then k else 1 - (1 - k) ^ 2.4
		local f = eased * target
		local want = math.floor(f * n + 0.5)
		while lit < want do
			lit += 1
			local p = g.ring[lit]
			p.Color = WHITE
			tween(p, 0.25, { Color = g.color })
			if lit % 4 == 0 then
				Sounds.play("click", 0.35, 0.9 + lit / n * 1.1)
			end
		end
		chanceLabel.Text = string.format("%d %%", math.floor(f * 100 + 0.5))
		g.membrane.Transparency = 0.8 - f * 0.5
		if k >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	stopHum(0.2)
	if passes then
		Sounds.play("star", 0.7, 1 + i * 0.06)
		return true
	end
	-- se queda corto: parpadea y se apaga
	for k = 1, 3 do
		for j = 1, lit do
			g.ring[j].Color = if k % 2 == 1 then Color3.fromRGB(70, 70, 85) else g.color
		end
		task.wait(0.12)
	end
	for j = 1, lit do
		tween(g.ring[j], 0.8, { Color = Color3.fromRGB(55, 55, 70) })
	end
	return false
end

local function flight(result: { [string]: any }, temp: Folder): Flight
	local depth = result.depth :: number
	local floorY = PW.floorY()
	local flyY = floorY + 10
	-- empezamos YA dentro del mundo 1 (justo al salir del portal de entrada), sin vacío
	local startZ = PW.gateZ(1) - 8
	local ch = (result.chances and result.chances[depth + 1]) or 0
	local landZ
	if depth < NWORLDS then
		landZ = PW.gateZ(depth + 1) + 28 + (1 - ch) * 50
	else
		landZ = PW.gateZ(NWORLDS + 1) + 70
	end

	setWorldLook(1, true)
	local orb, orbEm = makeOrb(temp, Config.Worlds[1].color)
	local motes, motesEm = makeMotes(temp)
	camBase = CFrame.lookAt(Vector3.new(0, flyY + 6, startZ + 26), Vector3.new(0, flyY, startZ - 30))
	camera.FieldOfView = 85
	doFlash(0.2, Config.Worlds[1].color:Lerp(WHITE, 0.5))
	flash.BackgroundTransparency = 0.35
	gatePulse(temp, 1, true)
	Sounds.play("boom", 0.6, 1.2)
	local _, stopWind = Sounds.loop("wind", 0.55)
	banner.Visible = true
	speedLines.Visible = true
	vignette.Visible = true
	tapLabel.Text = "Toca para saltar"
	tapLabel.Visible = true
	progress.Visible = true
	lightDot(1)

	local lineConn = RunService.RenderStepped:Connect(function()
		for _, holder in speedLines:GetChildren() do
			local line = holder:FindFirstChild("Line") :: Frame?
			if line then
				line.BackgroundTransparency = if math.random() < 0.3 then 0.3 else 0.92
			end
		end
	end)

	local z = startZ
	local v = 60
	local world = 0
	local t0 = os.clock()
	local smooth = camBase
	local function setWorld(wi: number)
		if wi == world then
			return
		end
		world = wi
		local w = Config.Worlds[wi]
		setWorldLook(wi, false)
		bannerName.Text = string.format("MUNDO %d · %s", wi, w.name:upper())
		bannerName.TextColor3 = w.color:Lerp(WHITE, 0.4)
		pop(banner, 1.3)
		orb.Color = w.color:Lerp(WHITE, 0.5)
		;(orb:FindFirstChildOfClass("PointLight") :: PointLight).Color = w.color
		orbEm.Color = ColorSequence.new(w.color)
		motesEm.Color = ColorSequence.new(PW.Themes[wi].motes)
	end
	-- vuela hasta zTarget frenando al final (o a toda velocidad si stopAt = false)
	local function flyTo(zTarget: number, brake: boolean)
		while z > zTarget + 0.05 do
			local dt = RunService.RenderStepped:Wait()
			local left = z - zTarget
			local target = if skip then 900 elseif brake and left < 90 then math.max(30, left * 2.2) else 230
			v += (target - v) * math.min(1, dt * 2.5)
			z = math.max(zTarget, z - v * dt)
			local t = os.clock() - t0
			local pos = Vector3.new(math.sin(t * 1.7) * 4, flyY + math.sin(t * 2.6) * 1.5, z)
			orb.CFrame = CFrame.new(pos)
			local want = CFrame.lookAt(pos + Vector3.new(0, 5, 24), pos + Vector3.new(0, 0.5, -40))
			smooth = smooth:Lerp(want, math.min(1, dt * 6))
			camBase = smooth
			camera.FieldOfView = 70 + math.clamp(v / 230, 0, 1) * 30
			roll = math.sin(t * 1.3) * 0.05
			motes.CFrame = CFrame.new(pos + Vector3.new(0, 4, -20))
			local wi = math.clamp(math.floor((PW.gateZ(1) - z) / PW.LENGTH) + 1, 1, NWORLDS)
			setWorld(wi)
			bannerDist.Text = Config.formatNumber(math.max(0, startZ - z)) .. " m"
		end
	end

	-- de portal en portal: el orbe espera delante de cada uno mientras se carga
	local passedAll = true
	for gi = 2, math.min(depth + 1, NWORLDS) do
		flyTo(PW.gateZ(gi) + 16, true)
		local gch = (result.chances and result.chances[gi]) or 0.5
		local passes = gi <= depth
		camBase = camBase:Lerp(CFrame.lookAt(orb.Position + Vector3.new(8, 6, 34), PW.gateZ(gi) * Vector3.zAxis + Vector3.new(0, flyY + 6, 0)), 0.6)
		fillGate(gi, gch, passes)
		if passes then
			gatePulse(temp, gi, true)
			lightDot(gi)
			if not skip then
				doFlash(0.3, Config.Worlds[gi].color:Lerp(WHITE, 0.5))
				shakeAmp = 0.6 + gi * 0.08
			end
			Sounds.play("swish", 0.8, 1 + gi * 0.05)
			v = 120
		else
			passedAll = false
		end
	end
	if passedAll and depth == NWORLDS then
		flyTo(landZ + 1, true)
	end
	lineConn:Disconnect()
	speedLines.Visible = false
	stopWind(0.6)
	skip = false

	-- 2b. el portal que no se abrió escupe la energía: sale despedida y cae
	local orbPos = orb.Position
	if depth < NWORLDS then
		tapLabel.Visible = false
		tween(camera, 0.5, { FieldOfView = 70 })
		sound(0.35, 0.8)
		Sounds.play("boom", 0.5, 0.8)
		shakeAmp = 1
		chanceLabel.Text = string.format("Se cerró · tenías un %d %% · ¡más MANÁ = más fuerza!", math.floor(ch * 100 + 0.5))
		gatePulse(temp, depth + 1, false)
		local from = orbPos
		local to = Vector3.new(math.random(-8, 8), floorY + 1.6, landZ)
		local dur = 0.75
		local s0 = os.clock()
		while true do
			local k = math.min(1, (os.clock() - s0) / dur)
			local p = from:Lerp(to, k) + Vector3.new(0, math.sin(k * math.pi) * 14, 0)
			orb.CFrame = CFrame.new(p)
			camBase = camBase:Lerp(CFrame.lookAt(p + Vector3.new(16, 10, 30), p), 0.12)
			if k >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	else
		-- ¡Último mundo! La energía llega hasta el final y cae
		doFlash(0.8, Color3.fromRGB(255, 230, 160))
		shakeAmp = 1.2
		local to = Vector3.new(0, floorY + 1.6, landZ)
		tween(orb, 0.5, { CFrame = CFrame.new(to) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.5)
	end
	orbEm.Enabled = false
	motesEm.Rate = 15
	return { land = Vector3.new(orb.Position.X, floorY, orb.Position.Z), orb = orb, temp = temp }
end

----------------------------------------------------------------------
-- 3. La invocación del huevo
----------------------------------------------------------------------
local function ringOf(parent: Instance, n: number, r: number, size: Vector3, color: Color3): Model
	local m = new("Model", {}, parent)
	for k = 1, n do
		local a = k / n * math.pi * 2
		local p = part(m, size, CFrame.new(math.cos(a) * r, 0, math.sin(a) * r) * CFrame.Angles(0, -a, 0), color, Enum.Material.Neon)
		p.Transparency = 1
	end
	m.WorldPivot = CFrame.new()
	return m
end

local function summon(fl: Flight, result: { [string]: any })
	local depth = result.depth :: number
	local tier = tierOf(result)
	local rarity = Config.Rarities[result.rarity or "Comun"] or Config.Rarities.Comun
	local rc = rarity.color
	local wc = Config.Worlds[depth].color
	local temp = fl.temp
	local spot = fl.land
	local ground = spot + Vector3.new(0, 0.15, 0)
	skip = false
	vignette.Visible = true
	if result.odds then
		oddsLabel.Text = oddsText(result.odds)
		oddsLabel.TextColor3 = Color3.fromHex("ffe14a")
		oddsLabel.Visible = true
		pop(oddsLabel, 0.3)
	end

	-- Cámara en órbita alrededor del círculo
	local orbit = { a = math.rad(70), r = 30, h = 12, speed = 0.25, look = 3, rGoal = 30, hGoal = 12 }
	local orbitConn = RunService.RenderStepped:Connect(function(dt)
		orbit.a += dt * orbit.speed
		orbit.r += (orbit.rGoal - orbit.r) * math.min(1, dt * 2)
		orbit.h += (orbit.hGoal - orbit.h) * math.min(1, dt * 2)
		camBase = CFrame.lookAt(spot + Vector3.new(math.cos(orbit.a) * orbit.r, orbit.h, math.sin(orbit.a) * orbit.r), spot + Vector3.new(0, orbit.look, 0))
	end)

	-- A) Impacto: onda en el suelo, polvo y destello
	fl.orb:Destroy()
	doFlash(0.4, wc:Lerp(WHITE, 0.5))
	sound(0.4, 0.9)
	shakeAmp = 1.3
	local shock = part(temp, Vector3.new(0.4, 4, 4), CFrame.new(ground) * CFrame.Angles(0, 0, math.rad(90)), wc:Lerp(WHITE, 0.5), Enum.Material.Neon, Enum.PartType.Cylinder)
	shock.Transparency = 0.1
	tween(shock, 0.7, { Size = Vector3.new(0.2, 70, 70), Transparency = 1 }, Enum.EasingStyle.Quart)
	local dustPart = part(temp, Vector3.new(6, 1, 6), CFrame.new(ground), WHITE)
	dustPart.Transparency = 1
	local dust = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Rate = 0,
		Lifetime = NumberRange.new(1, 1.8),
		Speed = NumberRange.new(14, 30),
		SpreadAngle = Vector2.new(75, 75),
		EmissionDirection = Enum.NormalId.Top,
		Drag = 4,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Color = ColorSequence.new(PW.Themes[depth].floorA:Lerp(WHITE, 0.4)),
		Acceleration = Vector3.new(0, -6, 0),
	}, dustPart)
	dust:Emit(45)
	local scorch = part(temp, Vector3.new(0.2, 16, 16), CFrame.new(ground - Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.new(0, 0, 0), nil, Enum.PartType.Cylinder)
	scorch.Transparency = 0.6
	tween(camera, 0.4, { FieldOfView = 70 })
	banner.Visible = false
	chanceLabel.Visible = false
	tapLabel.Text = "Toca para saltar"
	tapLabel.Visible = true
	swait(0.6)

	local _, stopDrone = Sounds.loop("drone", 0.35)
	-- B) Círculo mágico de LUZ: anillos curvos que se encienden y giran, estrella que se dibuja
	local circle = new("Folder", { Name = "Circle" }, temp)
	local gcf = CFrame.new(ground + Vector3.new(0, 0.25, 0))
	local rings = {
		{ a = Fx.ring(circle, gcf, 13.2, 2, wc), speed = 0.4, r = 13.2 },
		{ a = Fx.ring(circle, gcf, 11.6, 0.8, wc:Lerp(WHITE, 0.4)), speed = -0.6, r = 11.6 },
		{ a = Fx.ring(circle, gcf, 8.6, 1.4, wc), speed = -0.9, r = 8.6 },
		{ a = Fx.ring(circle, gcf, 4.2, 1, wc:Lerp(WHITE, 0.3)), speed = 1.4, r = 4.2 },
	}
	for _, rg in rings do
		Fx.setRingRadius(rg.a, 0.1)
	end
	local runePts: { Vector3 } = {}
	local runeBalls: { BasePart } = {}
	for k = 1, 8 do
		local a = k / 8 * math.pi * 2
		local pt = Vector3.new(math.cos(a) * 10.6, 0, math.sin(a) * 10.6)
		table.insert(runePts, pt)
		local ball = Fx.ball(circle, ground + pt + Vector3.new(0, 0.5, 0), 0.1, wc:Lerp(WHITE, 0.4))
		table.insert(runeBalls, ball)
	end
	-- estrella de 8 puntas (dos cuadrados) con líneas de luz que se alargan
	local starLines = {}
	for sq = 0, 1 do
		for k = 0, 3 do
			local a1 = (k / 4 + sq / 8) * math.pi * 2
			local a2 = ((k + 1) / 4 + sq / 8) * math.pi * 2
			local p1 = ground + Vector3.new(math.cos(a1) * 12.6, 0.3, math.sin(a1) * 12.6)
			local p2 = ground + Vector3.new(math.cos(a2) * 12.6, 0.3, math.sin(a2) * 12.6)
			local anchor, bm = Fx.line(circle, p1, p1 + Vector3.new(0.01, 0, 0), 0.9, wc)
			table.insert(starLines, { anchor = anchor, beam = bm, p1 = p1, p2 = p2 })
		end
	end
	local spin = { t = 0, speed = 1 }
	local circleConn = RunService.RenderStepped:Connect(function(dt)
		spin.t += dt * spin.speed
		for _, rg in rings do
			rg.a.CFrame = gcf * CFrame.Angles(0, spin.t * rg.speed, 0)
		end
		for k, b in runeBalls do
			local pt = runePts[k]
			b.CFrame = CFrame.new(ground + (CFrame.Angles(0, spin.t * 0.4, 0) * pt) + Vector3.new(0, 0.6 + math.sin(os.clock() * 3 + k) * 0.25, 0))
		end
	end)
	-- se encienden: los anillos crecen desde el centro con rebote
	local drawT = 0.9
	for k, rg in rings do
		local v = new("NumberValue", { Value = 0.1 })
		v.Changed:Connect(function(x)
			Fx.setRingRadius(rg.a, x)
		end)
		task.delay((k - 1) * 0.15, function()
			tween(v, 0.55, { Value = rg.r }, Enum.EasingStyle.Back)
			sound(0.9 + k * 0.15, 0.35)
		end)
		task.delay(1.5, function()
			v:Destroy()
		end)
	end
	for k, b in runeBalls do
		task.delay(0.35 + k * 0.05, function()
			tween(b, 0.3, { Size = Vector3.one * 1.1 }, Enum.EasingStyle.Back)
		end)
	end
	for k, ln in starLines do
		task.delay(0.3 + k * 0.08 * drawT, function()
			local v = new("NumberValue", { Value = 0 })
			v.Changed:Connect(function(x)
				local a1 = ln.beam.Attachment1 :: Attachment
				a1.Position = (ln.p2 - ln.p1) * math.max(0.01, x)
			end)
			tween(v, 0.3, { Value = 1 })
			task.delay(0.4, function()
				v:Destroy()
			end)
		end)
	end
	Fx.groundWave(temp, ground + Vector3.new(0, 0.3, 0), wc, 20, 0.9)
	orbit.rGoal, orbit.hGoal = 34, 18
	swait(1.2)

	-- C) Pilares de luz y la energía se concentra; el círculo cambia al color de la RAREZA
	local core = part(temp, Vector3.one * 0.5, CFrame.new(ground + Vector3.new(0, 6, 0)), WHITE, Enum.Material.Neon, Enum.PartType.Ball)
	local coreLight = new("PointLight", { Color = rc, Range = 30, Brightness = 2 }, core)
	local coreAtt = new("Attachment", {}, core)
	local pillars: { BasePart } = {}
	local beams: { Beam } = {}
	local pillarH = 8 + tier * 2
	for k, pt in runePts do
		local base = ground + pt
		local pil = part(temp, Vector3.new(0.1, 1.2, 1.2), CFrame.new(base) * CFrame.Angles(0, 0, math.rad(90)), wc:Lerp(WHITE, 0.4), Enum.Material.Neon, Enum.PartType.Cylinder)
		pil.Transparency = 0.15
		table.insert(pillars, pil)
		task.delay(k * 0.06, function()
			tween(pil, 0.45, { Size = Vector3.new(pillarH, 1.2, 1.2), CFrame = CFrame.new(base + Vector3.new(0, pillarH / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)) }, Enum.EasingStyle.Back)
			sound(0.8 + k * 0.07, 0.3)
		end)
		local att = new("Attachment", { Position = Vector3.new(pillarH / 2, 0, 0) }, pil)
		local bm = new("Beam", {
			Attachment0 = att,
			Attachment1 = coreAtt,
			Width0 = 0.9,
			Width1 = 0.3,
			LightEmission = 1,
			FaceCamera = true,
			Color = ColorSequence.new(wc, rc),
			Transparency = NumberSequence.new(1),
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			TextureSpeed = 2,
			TextureLength = 3,
		}, pil)
		table.insert(beams, bm)
	end
	-- partículas que vuelan hacia el centro
	local gather = part(temp, Vector3.one * 34, CFrame.new(ground + Vector3.new(0, 6, 0)), WHITE, nil, Enum.PartType.Ball)
	gather.Transparency = 1
	local gatherEm = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 60 + tier * 25,
		Lifetime = NumberRange.new(0.8, 1),
		Speed = NumberRange.new(16, 22),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		LightEmission = 1,
		Color = ColorSequence.new(wc, rc),
	}, gather)
	swait(0.45)
	for _, bm in beams do
		bm.Transparency = NumberSequence.new(0.1)
	end
	-- el color del círculo pasa al de la rareza: primera pista de lo que viene
	for k, rg in rings do
		task.delay(k * 0.1, function()
			Fx.setRingColor(rg.a, rc:Lerp(WHITE, 0.15 + (k % 2) * 0.3))
		end)
	end
	for _, ln in starLines do
		ln.beam.Color = ColorSequence.new(rc)
	end
	for _, b in runeBalls do
		tween(b, 0.9, { Color = rc:Lerp(WHITE, 0.4) })
	end
	for _, pil in pillars do
		tween(pil, 0.9, { Color = rc:Lerp(WHITE, 0.4) })
	end
	spin.speed = 3
	orbit.speed, orbit.rGoal, orbit.hGoal = 0.6, 24, 9
	local corePulse = RunService.RenderStepped:Connect(function()
		local k = 1 + math.sin(os.clock() * 14) * 0.12
		core.Size = core.Size:Lerp(Vector3.one * (2 + tier * 0.35) * k, 0.08)
	end)
	coreLight.Brightness = 4
	-- Míticas y más: oscuridad y relámpagos sobre el núcleo
	if tier >= 5 then
		tween(tintCC(), 0.5, { Brightness = -0.3, Saturation = -0.4 })
		for k = 1, (if tier >= 6 then 6 else 4) do
			if skip then
				break
			end
			Fx.lightning(temp, ground + Vector3.new(math.random(-30, 30), 40, math.random(-30, 30)), core.Position, rc, 1)
			sound(0.5 + k * 0.06, 0.7)
			shakeAmp = 0.8
			doFlash(0.15, rc)
			task.wait(0.3)
		end
	else
		for k = 1, 4 + tier do
			if skip then
				break
			end
			sound(0.7 + k * 0.08, 0.4)
			shakeAmp = 0.15 + k * 0.04
			task.wait(0.18)
		end
	end
	swait(0.5)

	stopDrone(0.3)
	Sounds.play("boom", 0.9)
	Sounds.play("whoosh", 0.7, 1.3)
	-- D) Rayo del cielo sobre el núcleo
	local beamCol = part(temp, Vector3.new(400, 0.5, 0.5), CFrame.new(ground + Vector3.new(0, 200, 0)) * CFrame.Angles(0, 0, math.rad(90)), rc:Lerp(WHITE, 0.6), Enum.Material.Neon, Enum.PartType.Cylinder)
	beamCol.Transparency = 0.1
	tween(beamCol, 0.25, { Size = Vector3.new(400, 9 + tier, 9 + tier) }, Enum.EasingStyle.Quart)
	tween(tintCC(), 0.3, { Brightness = 0, Saturation = 0.25 })
	doFlash(0.6)
	sound(0.3, 1)
	sound(1.6, 0.6)
	shakeAmp = 1.6
	local blast = part(temp, Vector3.one * 2, CFrame.new(core.Position), rc, Enum.Material.Neon, Enum.PartType.Ball)
	blast.Transparency = 0.2
	tween(blast, 0.8, { Size = Vector3.one * (50 + tier * 10), Transparency = 1 }, Enum.EasingStyle.Quart)
	corePulse:Disconnect()
	gatherEm.Enabled = false
	for _, bm in beams do
		bm.Enabled = false
	end
	for _, pil in pillars do
		tween(pil, 0.4, { Size = Vector3.new(0.1, 1.2, 1.2), Transparency = 1 })
	end
	-- el círculo se expande y se apaga
	spin.speed = 7
	for _, rg in rings do
		local v = new("NumberValue", { Value = rg.r })
		v.Changed:Connect(function(x)
			Fx.setRingRadius(rg.a, x)
			Fx.setRingColor(rg.a, rc, math.clamp((x - rg.r) / 20, 0, 1))
		end)
		tween(v, 1.2, { Value = rg.r + 20 }, Enum.EasingStyle.Quart)
	end
	for _, ln in starLines do
		ln.anchor:Destroy()
	end
	for _, b in runeBalls do
		tween(b, 0.5, { Size = Vector3.one * 0.05, Transparency = 1 })
	end
	tween(core, 0.4, { Size = Vector3.one * 0.1, Transparency = 1 })

	-- E) El huevo surge de la nada: luz blanca que crece, gira y toma su color
	local egg = EggModel.build(depth, 1.6)
	local originals: { [BasePart]: { Color3 | Enum.Material } } = {}
	for _, p in egg:GetDescendants() do
		if p:IsA("BasePart") then
			originals[p] = { p.Color, p.Material } :: any
			p.Color = WHITE
			p.Material = Enum.Material.Neon
		end
	end
	local h = egg:GetAttribute("Height") :: number
	local center = ground + Vector3.new(0, 2.5 + h * 0.5, 0)
	egg:ScaleTo(0.05)
	egg:PivotTo(CFrame.new(ground + Vector3.new(0, 2.5, 0)))
	egg.Parent = temp
	local scaleV = new("NumberValue", { Value = 0.05 })
	tween(scaleV, 0.9, { Value = 1 }, Enum.EasingStyle.Back)
	local burst = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 0,
		Lifetime = NumberRange.new(0.8, 1.4),
		Speed = NumberRange.new(20, 45),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 3,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 0) }),
		LightEmission = 1,
		Color = ColorSequence.new(rc, WHITE),
	}, gather)
	burst:Emit(50 + tier * 20)
	local riseStart = os.clock()
	local eggConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - riseStart
		local sc = math.max(0.05, scaleV.Value)
		egg:ScaleTo(sc)
		local spinRate = 1.2 + 14 * math.exp(-t * 2.2) + tier * 0.2
		local wob = if tier >= 4 then math.sin(os.clock() * 18) * math.rad(math.min(8, t * 5)) else 0
		egg:PivotTo(CFrame.new(ground + Vector3.new(0, 2.5 + math.sin(os.clock() * 2) * 0.5, 0)) * CFrame.Angles(0, os.clock() * spinRate, wob))
	end)
	task.delay(0.6, function()
		for p, o in originals do
			if p.Parent then
				tween(p, 0.7, { Color = o[1] :: Color3 })
			end
		end
		task.delay(0.7, function()
			for p, o in originals do
				if p.Parent then
					p.Material = o[2] :: Enum.Material
				end
			end
		end)
	end)
	tween(beamCol, 1.2, { Size = Vector3.new(400, 0.2, 0.2), Transparency = 1 })
	orbit.speed, orbit.rGoal, orbit.hGoal, orbit.look = 0.18, 15 + h, 4 + h * 0.4, 2.5 + h * 0.5
	tween(camera, 0.3, { FieldOfView = 58 })
	task.delay(0.5, function()
		tween(camera, 1, { FieldOfView = 68 })
	end)

	Sounds.play("chime", 0.8)
	-- F) Variantes: el huevo CRECE (tamaño) y se TIÑE (mutación), con golpes de cámara
	swait(1.45)
	skip = false
	local sizeV = Config.size(result.size)
	local mutV = Config.mutation(result.mut)
	local function bigText(txt: string, color: Color3)
		worldTitle.Text = txt
		worldTitle.TextColor3 = color
		worldTitle.Visible = true
		pop(worldTitle, 2.6)
	end
	if sizeV.mult > 1 then
		local target = math.sqrt(sizeV.scale or 1) * 1.25
		bigText("¡" .. sizeV.name .. "!  x" .. sizeV.mult, Color3.fromHex("ffe14a"))
		tween(scaleV, 0.8, { Value = target }, Enum.EasingStyle.Elastic)
		Sounds.play("boom", 0.7, 1.4)
		shakeAmp = 1.2 + sizeV.mult * 0.03
		doFlash(0.3, Color3.fromHex("fff2a0"))
		Fx.shockwave(temp, center, Color3.fromHex("ffe14a"), 26 * target, 0.7)
		Fx.groundWave(temp, ground + Vector3.new(0, 0.3, 0), Color3.fromHex("ffe14a"), 28, 0.8)
		Fx.burst(temp, center, { Color3.fromHex("ffe14a"), WHITE }, 60, 40)
		sound(0.45, 1)
		sound(1.2, 0.6)
		tween(camera, 0.12, { FieldOfView = 82 })
		task.delay(0.2, function()
			tween(camera, 0.9, { FieldOfView = 68 }, Enum.EasingStyle.Quart)
		end)
		orbit.rGoal *= target
		orbit.hGoal *= target
		orbit.look = 2.5 + h * 0.5 * target
		swait(1.3)
		skip = false
	end
	if mutV.color then
		bigText("¡" .. mutV.name .. "!  x" .. mutV.mult, mutV.color)
		local m2 = EggModel.build(depth, 1.6, result.mut)
		local cols = {}
		for _, p in m2:GetDescendants() do
			if p:IsA("BasePart") then
				table.insert(cols, p.Color)
			end
		end
		m2:Destroy()
		local i = 0
		for _, p in egg:GetDescendants() do
			if p:IsA("BasePart") then
				i += 1
				if cols[i] then
					tween(p, 0.45, { Color = cols[i] })
				end
			end
		end
		doFlash(0.45, mutV.color)
		Sounds.play("star", 0.8)
		shakeAmp = 1.3
		Fx.burst(temp, center, { mutV.color, WHITE }, 90, 45)
		Fx.shockwave(temp, center, mutV.color, 40, 0.8)
		Fx.groundWave(temp, ground + Vector3.new(0, 0.3, 0), mutV.color, 32, 0.9)
		local pe = new("ParticleEmitter", {
			Texture = Fx.SPARK, Rate = 25, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Color = ColorSequence.new(mutV.color),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) }),
		}, gather)
		local _ = pe
		sound(1.6, 0.9)
		swait(1.3)
		skip = false
	end
	if result.shiny then
		bigText("¡BRILLANTE!  x" .. Config.ShinyMultiplier, Color3.fromHex("fff27a"))
		Fx.burst(temp, center, { Color3.fromHex("fff27a"), WHITE }, 70, 35)
		shakeAmp = 0.9
		sound(1.8, 0.8)
		swait(1.1)
		skip = false
	end

	-- Efectos según rareza (como antes, alrededor del huevo invocado)
	local aura = part(temp, Vector3.one * h * 1.6, CFrame.new(center), rc, Enum.Material.ForceField, Enum.PartType.Ball)
	aura.Transparency = 1
	local halos: { BasePart } = {}
	if tier >= 2 then
		-- columna de luz (haz brillante: el huevo se sigue viendo a través)
		local _, col = Fx.line(temp, ground, ground + Vector3.new(0, 220, 0), h * 1.8, rc, { transparency = 0.45, texSpeed = -3, width1 = h * 0.8 })
		col.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) })
		tween(aura, 0.5, { Transparency = 0.25 })
	end
	if tier >= 3 then
		for k = 1, math.min(tier - 1, 4) do
			-- anillo de luz fino (no tapa el huevo)
			local halo = Fx.ring(temp, CFrame.new(center), h * (0.85 + k * 0.22), 0.35, rc:Lerp(WHITE, k * 0.15))
			table.insert(halos, halo)
		end
	end
	local haloConn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for k, halo in halos do
			halo.CFrame = CFrame.new(center) * CFrame.Angles(t * (0.8 + k * 0.4), t * (1.1 - k * 0.3), k)
		end
	end)
	local rayConn: RBXScriptConnection? = nil
	if tier >= 4 then
		for _, holder in raysFrame:GetChildren() do
			local ray = holder:FindFirstChild("Ray") :: Frame?
			if ray then
				ray.BackgroundColor3 = rc
			end
		end
		raysFrame.Visible = true
		raysFrame.Size = UDim2.fromOffset(200, 200)
		tween(raysFrame, 0.6, { Size = UDim2.fromOffset(1400, 1400) }, Enum.EasingStyle.Back)
		rayConn = RunService.RenderStepped:Connect(function(dt)
			raysFrame.Rotation += dt * (12 + tier * 6)
			if tier >= 6 then
				for _, holder in raysFrame:GetChildren() do
					local ray = holder:FindFirstChild("Ray") :: Frame?
					if ray then
						ray.BackgroundColor3 = Color3.fromHSV((os.clock() * 0.4 + holder.Rotation / 360) % 1, 0.7, 1)
					end
				end
			end
		end)
	end

	-- Textos
	local w = Config.Worlds[depth]
	task.wait(0.4)
	progress.Visible = false
	worldTitle.Text = "¡HUEVO DE " .. w.name:upper() .. "!"
	worldTitle.TextColor3 = w.color:Lerp(WHITE, 0.35)
	worldTitle.Visible = true
	pop(worldTitle, 0.2)
	local hint = HINTS[math.clamp(rarity.order, 1, #HINTS)]
	if result.shiny then
		hint = "¡Brilla con fuerza!  ·  " .. hint
	end
	if result.record and depth > 1 then
		hint = "¡NUEVO RÉCORD!  ·  " .. hint
	end
	subTitle.Text = hint
	subTitle.TextColor3 = rc:Lerp(WHITE, 0.2)
	subTitle.Visible = true
	pop(subTitle, 0.2)
	chanceLabel.Text = "Va a tu recinto · eclosiona en " .. Config.formatTime(Config.hatchTime(depth, (State.data and State.data.upgrades.warmth) or 0))
	chanceLabel.Visible = true
	if result.odds then
		oddsLabel.Text = oddsText(result.odds)
		oddsLabel.TextColor3 = if tier >= 4 then rc:Lerp(WHITE, 0.3) else Color3.fromRGB(190, 255, 190)
		oddsLabel.Visible = true
		pop(oddsLabel, 0.2)
	end
	tapLabel.Text = "Toca para continuar"
	skip = false

	local hold = 2.4 + tier * 0.4
	local t0 = os.clock()
	while os.clock() - t0 < hold and not (skip and os.clock() - t0 > 0.8) do
		if tier >= 6 then
			subTitle.TextColor3 = Color3.fromHSV((os.clock() * 0.6) % 1, 0.7, 1)
		end
		if tier >= 5 and math.random() < 0.05 then
			Fx.lightning(temp, center + Vector3.new(math.random(-25, 25), 30, math.random(-25, 25)), center, rc, 1)
			shakeAmp = math.max(shakeAmp, 0.5)
		end
		task.wait()
	end

	orbitConn:Disconnect()
	circleConn:Disconnect()
	eggConn:Disconnect()
	haloConn:Disconnect()
	scaleV:Destroy()
	if rayConn then
		rayConn:Disconnect()
	end
end

----------------------------------------------------------------------
-- Orquestación
----------------------------------------------------------------------
local function cleanup(oldFov: number)
	active = false
	Fx.freeze(false)
	Sounds.duck(1, 1.5)
	skip = false
	stopCamera()
	restoreLook()
	local leftover = workspace:FindFirstChild("PortalJourney")
	if leftover then
		leftover:Destroy()
	end
	for i = 1, NWORLDS do
		local g = PW.gate(i)
		if g then
			g.membrane.Transparency = 0.45
			for _, p in g.ring do
				p.Color = g.color
			end
		end
	end
	for _, el in { worldTitle, subTitle, chanceLabel, oddsLabel, tapLabel, progress, speedLines, vignette, raysFrame, banner } :: { GuiObject } do
		el.Visible = false
	end
	camera.FieldOfView = oldFov
	camera.CameraType = Enum.CameraType.Custom
	showHUD()
end

local function playJourney(result: { [string]: any })
	-- por si los mundos aún se están construyendo
	local t0 = os.clock()
	while not PW.gate(NWORLDS) and os.clock() - t0 < 5 do
		task.wait()
	end
	local temp = new("Folder", { Name = "PortalJourney" }, workspace)
	local data = State.data
	resetDots(if data then data.bestWorld or 0 else 0)
	saveLook()
	hideHUD()
	camera.CameraType = Enum.CameraType.Scriptable
	startCamera()
	active = true
	enterPortal()
	local fl = flight(result, temp)
	summon(fl, result)
	doFlash(0.6)
end

local function run(result: { [string]: any })
	local oldFov = camera.FieldOfView
	local ok, err = pcall(playJourney, result)
	if not ok then
		warn("[Portal] Error en el viaje:", err)
		if onToast then
			onToast("¡Huevo conseguido! Va a tu incubadora", Color3.fromRGB(150, 255, 150))
		end
	end
	cleanup(if oldFov > 1 then oldFov else 70)
end

----------------------------------------------------------------------
-- Lanzar el hechizo: el jugador se planta mirando al portal, la cámara lo centra, saca SU
-- varita (la equipada, de cuadritos), la apunta al portal mientras carga, la levanta por
-- encima de la cabeza y la baja de golpe: la energía sale de la punta y vuela al portal.
-- El brazo se fuerza en Stepped (después de que el Animator escriba las articulaciones) y
-- el script Animate se pausa mientras dura.
----------------------------------------------------------------------
type Cast = {
	wand: Model?,
	tip: BasePart?,
	charge: ParticleEmitter?,
	lift: NumberValue,
	conn: RBXScriptConnection?,
	animate: Instance?,
	root: BasePart,
}
local cast: Cast? = nil

local function armTo(c: Cast, value: number, t: number, style: Enum.EasingStyle?)
	tween(c.lift, t, { Value = value }, style or Enum.EasingStyle.Quad)
end

local function startCast()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local portal = workspace:FindFirstChild("Map") and (workspace :: any).Map:FindFirstChild("Portal")
	local home = portal and (portal :: Model).PrimaryPart
	if not char or not root or not home then
		return
	end
	Fx.freeze(true)
	local P = (home :: BasePart).Position
	root.CFrame = CFrame.lookAt(root.Position, Vector3.new(P.X, root.Position.Y, P.Z))
	-- cámara centrada en el jugador: por encima del hombro, con el portal al fondo
	camera.CameraType = Enum.CameraType.Scriptable
	local camGoal = CFrame.lookAt((root.CFrame * CFrame.new(3.6, 2.6, 8.5)).Position, root.Position + Vector3.new(0, 2.2, 0) + root.CFrame.LookVector * 6)
	tween(camera, 0.5, { CFrame = camGoal }, Enum.EasingStyle.Quart)
	-- sin animaciones de andar/estar quieto mientras lanza
	local animate = char:FindFirstChild("Animate")
	if animate and animate:IsA("LocalScript") then
		animate.Enabled = false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, tr in animator:GetPlayingAnimationTracks() do
			tr:Stop(0.15)
		end
	end
	-- la varita en la mano derecha
	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	local data = State.data
	local idx = (data and data.wand) or 1
	local wcfg = Config.Wands[idx] or Config.Wands[1]
	local wand = WandModel.build(idx, 0.2)
	wand.Name = "CastWand"
	local grip = wand.PrimaryPart :: BasePart
	local tip = wand:FindFirstChild("Tip") :: BasePart
	if hand then
		local isR6 = hand.Name == "Right Arm"
		-- la varita sigue al brazo y apunta hacia delante y arriba
		wand:PivotTo(hand.CFrame * CFrame.new(0, if isR6 then -0.9 else -0.25, 0) * CFrame.Angles(math.rad(-115), 0, 0) * CFrame.new(0, -0.6, 0))
		WandModel.weldAll(wand)
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = grip
		w.Parent = grip
	end
	wand.Parent = char
	-- aparece con un destello
	local folder = new("Folder", { Name = "CastFx" }, workspace)
	Fx.burst(folder, tip.Position, { WHITE, wcfg.color }, 14, 6, 0.5)
	task.delay(1, function()
		folder:Destroy()
	end)
	local charge = new("ParticleEmitter", {
		Texture = Fx.SPARK, Rate = 18, Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180), LightEmission = 0.7, Color = ColorSequence.new(WHITE, wcfg.color),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
	}, tip)
	new("PointLight", { Color = wcfg.color, Range = 8, Brightness = 1.2 }, tip)
	-- brazo derecho: girar el hombro (R15 o R6) cada frame después de las animaciones
	local joint: any = nil
	local upper = char:FindFirstChild("RightUpperArm")
	if upper then
		joint = upper:FindFirstChild("RightShoulder")
	elseif char:FindFirstChild("Torso") then
		joint = (char :: any).Torso:FindFirstChild("Right Shoulder")
	end
	local isR6 = upper == nil
	local lift = new("NumberValue", { Value = 0 })
	local conn = RunService.Stepped:Connect(function()
		if joint and joint.Parent then
			local k = lift.Value
			joint.Transform = if isR6 then CFrame.Angles(0, 0, math.rad(95) * k) else CFrame.Angles(math.rad(95) * k, 0, math.rad(-8) * k)
		end
	end)
	local c: Cast = { wand = wand, tip = tip, charge = charge, lift = lift, conn = conn, animate = animate, root = root }
	cast = c
	-- apunta al portal (brazo recto al frente) mientras carga
	armTo(c, 0.85, 0.35, Enum.EasingStyle.Back)
	Sounds.play("swish", 0.6, 0.9)
end

-- Dispara: brazo arriba (preparación), golpe adelante y la energía vuela de la punta al portal
local function fireCast(color: Color3)
	if not cast or not cast.tip then
		return
	end
	local c = cast :: Cast
	local portal = (workspace :: any).Map:FindFirstChild("Portal")
	local P = (portal :: Model).PrimaryPart.Position
	-- preparación: la varita sube por encima de la cabeza y se carga
	armTo(c, 1.75, 0.28, Enum.EasingStyle.Quad)
	if c.charge then
		c.charge.Rate = 70
	end
	Sounds.play("energy", 0.5, 1.4)
	task.wait(0.34)
	-- golpe adelante
	armTo(c, 0.8, 0.11, Enum.EasingStyle.Quad)
	task.wait(0.1)
	Sounds.play("whoosh", 0.8, 1.2)
	Fx.shake(0.25)
	local from = (c.tip :: BasePart).Position
	local folder = new("Folder", { Name = "CastFx" }, workspace)
	local orb = Fx.ball(folder, from, 1.3, color:Lerp(WHITE, 0.4), Enum.Material.Neon)
	local a0 = new("Attachment", { Position = Vector3.new(0, 0.6, 0) }, orb)
	local a1 = new("Attachment", { Position = Vector3.new(0, -0.6, 0) }, orb)
	new("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.35, LightEmission = 0.8, Color = ColorSequence.new(WHITE, color), Transparency = NumberSequence.new(0, 1), FaceCamera = true }, orb)
	Fx.burst(folder, from, { WHITE, color }, 22, 12, 0.8)
	if c.charge then
		c.charge.Rate = 10
	end
	-- la cámara sigue a la bola hasta que entra en el portal
	local cam0 = camera.CFrame
	local t0 = os.clock()
	local dur = math.clamp((P - from).Magnitude / 110, 0.7, 1.5)
	while true do
		local k = math.min(1, (os.clock() - t0) / dur)
		local e = k * k * (3 - 2 * k)
		local pos = from:Lerp(P, e) + Vector3.new(0, math.sin(k * math.pi) * 5, 0)
		orb.CFrame = CFrame.new(pos)
		local look = cam0.Position:Lerp(pos - (P - from).Unit * 14 + Vector3.new(0, 4, 0), e * 0.6)
		camera.CFrame = CFrame.lookAt(look, pos)
		if k >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	Fx.shockwave(folder, P, color, 30, 0.5)
	Fx.shake(0.4)
	Sounds.play("boom", 0.5, 1.3)
	armTo(c, 0.3, 0.4)
	task.wait(0.25)
	task.delay(0.6, function()
		folder:Destroy()
	end)
end

local function endCast()
	if cast then
		local c = cast :: Cast
		if c.conn then
			c.conn:Disconnect()
		end
		if c.wand then
			c.wand:Destroy()
		end
		local char = player.Character
		for _, name in { "RightUpperArm", "Torso" } do
			local p = char and char:FindFirstChild(name)
			local j = p and (p:FindFirstChild("RightShoulder") or p:FindFirstChild("Right Shoulder"))
			if j and j:IsA("Motor6D") then
				j.Transform = CFrame.identity
			end
		end
		if c.animate and c.animate:IsA("LocalScript") then
			c.animate.Enabled = true
		end
		c.lift:Destroy()
		cast = nil
	end
end

----------------------------------------------------------------------
-- Medidor de fuerza: una barra sube y baja; para justo arriba y la tirada es más fuerte
----------------------------------------------------------------------
local meterActive = false
local meterClicked = false
local meterGui: Frame

local function buildMeter()
	meterGui = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.8, 0.5), Size = UDim2.fromOffset(220, 360), BackgroundTransparency = 1, Visible = false, ZIndex = 60 }, gui)
	local fit = new("UIScale", {}, meterGui)
	local function doFit()
		fit.Scale = math.clamp(camera.ViewportSize.Y / 900, 0.6, 1.1)
	end
	doFit()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
	local bar = new("Frame", { Name = "Bar", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(70, 300), BackgroundColor3 = WHITE, ZIndex = 61 }, meterGui)
	new("UICorner", { CornerRadius = UDim.new(0, 35) }, bar)
	new("UIStroke", { Thickness = 5, Color = Color3.new(0, 0, 0) }, bar)
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("5cff4a")), ColorSequenceKeypoint.new(0.08, Color3.fromHex("8cff5a")),
			ColorSequenceKeypoint.new(0.4, Color3.fromHex("ffe14a")), ColorSequenceKeypoint.new(0.75, Color3.fromHex("ff8a2a")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("ff3a3a")),
		}),
	}, bar)
	-- zona perfecta arriba
	local zone = new("Frame", { Size = UDim2.new(1, 0, 0.06, 0), BackgroundColor3 = WHITE, BackgroundTransparency = 0.55, ZIndex = 62 }, bar)
	new("UICorner", { CornerRadius = UDim.new(0, 35) }, zone)
	local ind = new("Frame", { Name = "Ind", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 1), Size = UDim2.new(1, 26, 0, 14), BackgroundColor3 = WHITE, ZIndex = 63 }, bar)
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, ind)
	new("UIStroke", { Thickness = 3, Color = Color3.new(0, 0, 0) }, ind)
	local val = new("TextLabel", { Name = "Val", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, 14, 1, 0), Size = UDim2.fromOffset(90, 40), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = WHITE, Text = "", ZIndex = 63 }, bar)
	new("UIStroke", { Thickness = 3 }, val)
	local hint = new("TextLabel", { Name = "Hint", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 312), Size = UDim2.fromOffset(340, 40), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = WHITE, Text = "¡Toca para lanzar!", ZIndex = 63 }, meterGui)
	new("UIStroke", { Thickness = 3 }, hint)
end

-- Muestra la barra hasta que el jugador toca (o pasan 8 s). Devuelve cuándo tocó.
local function runMeter(charge: { [string]: any })
	meterActive = true
	meterClicked = false
	meterGui.Visible = true
	local bar = meterGui:FindFirstChild("Bar") :: Frame
	local ind = bar:FindFirstChild("Ind") :: Frame
	local val = bar:FindFirstChild("Val") :: TextLabel
	local hint = meterGui:FindFirstChild("Hint") :: TextLabel
	hint.Text = "¡Toca para lanzar!"
	local sc = meterGui:FindFirstChildOfClass("UIScale") :: UIScale
	local base = sc.Scale
	sc.Scale = base * 0.5
	tween(sc, 0.25, { Scale = base }, Enum.EasingStyle.Back)
	local t0 = os.clock()
	local value = 0
	while not meterClicked and os.clock() - t0 < 8 do
		local phase = ((workspace:GetServerTimeNow() - charge.t0) / charge.period) % 1
		value = 1 - math.abs(2 * phase - 1)
		ind.Position = UDim2.fromScale(0.5, 1 - value)
		val.Text = "+" .. math.floor((Config.PowerMeter.maxLuck - 1) * value ^ 3 * 100 + 0.5) .. "%"
		val.Position = UDim2.new(1, 14, 1 - value, 0)
		RunService.RenderStepped:Wait()
	end
	meterActive = false
	return value
end

local function meterResult(result: { [string]: any })
	local hint = meterGui:FindFirstChild("Hint") :: TextLabel
	local p = result.power or 0
	if result.perfect then
		hint.Text = "¡PERFECTO! +" .. math.floor((Config.PowerMeter.maxLuck - 1) * 100) .. "% suerte"
		hint.TextColor3 = Color3.fromHex("8cff5a")
		Sounds.play("excellent", 0.8)
		Fx.shakePlayer(0.6, 0.4)
	else
		hint.Text = "+" .. math.floor((Config.PowerMeter.maxLuck - 1) * p ^ 3 * 100 + 0.5) .. "% suerte"
		hint.TextColor3 = WHITE
		Sounds.play("swish", 0.6)
	end
	pop(hint, 1.6)
	task.wait(0.55)
	meterGui.Visible = false
	hint.TextColor3 = WHITE
end

local function conjure()
	if meterActive then
		meterClicked = true
		return
	end
	if busy then
		return
	end
	busy = true
	startCast()
	local charge = Remotes.func("Charge"):InvokeServer()
	if charge then
		runMeter(charge)
	end
	local result = Remotes.func("Conjure"):InvokeServer()
	if result and result.ok then
		task.spawn(meterResult, result)
		fireCast(Config.Worlds[1].color)
		run(result)
		endCast()
	else
		meterGui.Visible = false
		endCast()
		camera.CameraType = Enum.CameraType.Custom
		Fx.freeze(false)
		if result and result.msg and onToast then
			onToast(result.msg, Color3.fromRGB(150, 200, 255))
		end
	end
	busy = false
end

PortalController.conjure = conjure

function PortalController.isBusy(): boolean
	return busy
end

function PortalController.setToast(fn: (string, Color3?, string?) -> ())
	onToast = fn
end

-- Solo en Studio: ver un viaje sin pedir nada al servidor (para probar todos los niveles)
function PortalController.preview(depth: number, rarity: string, odds: number, shiny: boolean, chance: number?, size: string?, mut: string?)
	if busy then
		return
	end
	busy = true
	local chances = {}
	for i = 2, NWORLDS do
		chances[i] = chance or 0.5
	end
	run({ ok = true, depth = depth, record = false, chances = chances, rarity = rarity, odds = odds, shiny = shiny, size = size, mut = mut })
	busy = false
end

function PortalController.init()
	gui = new("ScreenGui", {
		Name = "Portal",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 12,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	buildOverlay()
	buildMeter()
	UserInputService.InputBegan:Connect(function(input)
		local t0 = input.UserInputType
		if meterActive and (t0 == Enum.UserInputType.MouseButton1 or t0 == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space) then
			meterClicked = true
			return
		end
		if not active then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space then
			skip = true
		end
	end)
	task.spawn(PW.build)
	if RunService:IsStudio() then
		local bf = new("BindableFunction", { Name = "DevPreview" }, gui)
		bf.OnInvoke = function(depth, rarity, odds, shiny, chance, size, mut)
			task.delay(1, PortalController.preview, depth, rarity, odds, shiny, chance, size, mut)
			return true
		end
	end
end

return PortalController
