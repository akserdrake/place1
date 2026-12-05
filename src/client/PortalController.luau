--!strict
-- El viaje por los portales (cinemática local) al conjurar en el portal comunitario.
-- El servidor decide hasta qué mundo llegas (según tu maná y tu suerte); aquí solo se enseña:
-- la cámara entra en el portal y se lanza por un túnel de anillos, rompe un portal por mundo
-- y, en el que no se abre, aparece el HUEVO. El final es más espectacular cuanto más rara es
-- la criatura que lleva dentro y cuanto menos probable era la tirada (sin decir cuál es).

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local State = require(script.Parent.State)

local PortalController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local ORIGIN = Vector3.new(0, 3000, 0) -- el túnel está lejos del mapa
local ZONE = 90 -- largo de cada mundo
local PORTAL_R = 12
local TUNNEL_R = 26
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local busy = false
local gui: ScreenGui
local onToast: ((string, Color3?) -> ())? = nil

-- Elementos de la interfaz del viaje
local flash: Frame
local vignette: ImageLabel
local speedLines: Frame
local worldTitle: TextLabel
local subTitle: TextLabel
local chanceLabel: TextLabel
local oddsLabel: TextLabel
local progress: Frame
local raysFrame: Frame
local dots: { Frame } = {}

-- Textos de pista según la rareza (no dicen qué criatura es)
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

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return new("Part", {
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
end

local function sound(pitch: number, volume: number?)
	local s = new("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", PlaybackSpeed = pitch, Volume = volume or 0.5 }, SoundService)
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

local function portalZ(i: number): number
	return -(i - 1) * ZONE
end

local function portalCF(i: number): CFrame
	return CFrame.new(ORIGIN + Vector3.new(0, 0, portalZ(i)))
end

-- Nivel de espectáculo del final (1-7): rareza de la criatura, probabilidad total y brillante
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

----------------------------------------------------------------------
-- Construcción del túnel (se crea en cada tirada y se borra al acabar)
----------------------------------------------------------------------
type Portal = { ring: { BasePart }, membrane: BasePart, cf: CFrame }

local function buildPortal(parent: Instance, cf: CFrame, color: Color3): Portal
	local ring = {}
	local n = 28
	for k = 1, n do
		local a = k / n * math.pi * 2
		local p = part(parent, Vector3.new(3, 3.4, 2.6), cf * CFrame.new(math.cos(a) * PORTAL_R, math.sin(a) * PORTAL_R, 0) * CFrame.Angles(0, 0, a), color, Enum.Material.Neon)
		table.insert(ring, p)
	end
	-- Aro exterior oscuro para que el neón destaque
	for k = 1, n do
		local a = (k + 0.5) / n * math.pi * 2
		part(parent, Vector3.new(2.4, 3, 2), cf * CFrame.new(math.cos(a) * (PORTAL_R + 2.6), math.sin(a) * (PORTAL_R + 2.6), 0) * CFrame.Angles(0, 0, a), color:Lerp(Color3.new(0, 0, 0), 0.6))
	end
	local membrane = part(parent, Vector3.new(0.4, PORTAL_R * 2, PORTAL_R * 2), cf * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.Neon)
	membrane.Shape = Enum.PartType.Cylinder
	membrane.Transparency = 0.35
	new("PointLight", { Color = color, Range = 40, Brightness = 3 }, membrane)
	return { ring = ring, membrane = membrane, cf = cf }
end

local function buildZone(parent: Instance, i: number)
	local w = Config.Worlds[i]
	local zStart = portalZ(i)
	-- Anillos del túnel: segmentos de neón girados un poco en cada anillo (efecto espiral)
	local rings = 7
	for r = 1, rings do
		local z = zStart - r * (ZONE / (rings + 1))
		local cf = CFrame.new(ORIGIN + Vector3.new(0, 0, z)) * CFrame.Angles(0, 0, r * 0.35)
		local segs = 14
		for k = 1, segs do
			if k % 2 == 0 then
				local a = k / segs * math.pi * 2
				local c = if r % 2 == 0 then w.color else w.color:Lerp(Color3.new(1, 1, 1), 0.35)
				local p = part(parent, Vector3.new(1.4, 9, 1.4), cf * CFrame.new(math.cos(a) * TUNNEL_R, math.sin(a) * TUNNEL_R, 0) * CFrame.Angles(0, 0, a), c, Enum.Material.Neon)
				p.Transparency = 0.1
			end
		end
	end
	-- Fondo del túnel: tubo oscuro del color del cielo de ese mundo
	local segs = 12
	for k = 1, segs do
		local a = k / segs * math.pi * 2
		part(parent, Vector3.new(15, 2, ZONE), CFrame.new(ORIGIN + Vector3.new(0, 0, zStart - ZONE / 2)) * CFrame.Angles(0, 0, a) * CFrame.new(0, TUNNEL_R + 4, 0), w.sky:Lerp(Color3.new(0, 0, 0), 0.55))
	end
	-- Cristales flotando
	local rng = Random.new(i * 77)
	for _ = 1, 16 do
		local a = rng:NextNumber(0, math.pi * 2)
		local rad = rng:NextNumber(PORTAL_R + 4, TUNNEL_R - 3)
		local pos = Vector3.new(math.cos(a) * rad, math.sin(a) * rad, zStart - rng:NextNumber(6, ZONE - 6))
		local s = rng:NextNumber(1.2, 3.4)
		local p = part(parent, Vector3.new(s, s * 1.8, s), CFrame.new(ORIGIN + pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), w.color, Enum.Material.Glass)
		p.Transparency = 0.2
	end
	-- Isla donde aparece el huevo
	local mid = CFrame.new(ORIGIN + Vector3.new(0, 0, zStart - ZONE / 2))
	local island = part(parent, Vector3.new(4, 20, 20), mid * CFrame.new(0, -12, -8) * CFrame.Angles(0, 0, math.rad(90)), w.color:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon)
	island.Shape = Enum.PartType.Cylinder
	island.Name = "Island" .. i
	local rock = part(parent, Vector3.new(10, 24, 24), mid * CFrame.new(0, -19, -8) * CFrame.Angles(0, 0, math.rad(90)), w.sky:Lerp(Color3.new(0, 0, 0), 0.4))
	rock.Shape = Enum.PartType.Cylinder
	new("PointLight", { Color = w.color, Range = 60, Brightness = 2 }, island)
end

-- Estrellas que pasan a toda velocidad (emisor delante de la cámara)
local function buildStars(parent: Instance): (BasePart, ParticleEmitter)
	local holder = part(parent, Vector3.new(30, 30, 1), camera.CFrame, Color3.new(1, 1, 1))
	holder.Transparency = 1
	local emitter = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 140,
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(160, 220),
		EmissionDirection = Enum.NormalId.Back,
		SpreadAngle = Vector2.new(25, 25),
		Size = NumberSequence.new(0.6),
		Squash = NumberSequence.new(-3),
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		LightEmission = 1,
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(1, 0.3) }),
		Color = ColorSequence.new(Color3.new(1, 1, 1)),
	}, holder)
	return holder, emitter
end

-- Explosión de fragmentos al romper un portal
local function shatter(parent: Instance, portal: Portal, color: Color3)
	for _, p in portal.ring do
		local dir = (p.Position - portal.cf.Position).Unit
		local to = p.CFrame + dir * math.random(18, 34) + Vector3.new(0, 0, math.random(4, 14))
		tween(p, 0.6, { CFrame = to * CFrame.Angles(math.random() * 4, math.random() * 4, 0), Transparency = 1, Size = p.Size * 0.4 }, Enum.EasingStyle.Quart)
	end
	tween(portal.membrane, 0.25, { Transparency = 1, Size = Vector3.new(0.4, PORTAL_R * 3.2, PORTAL_R * 3.2) })
	-- Onda expansiva
	local wave = part(parent, Vector3.new(0.6, 4, 4), portal.cf * CFrame.Angles(0, math.rad(90), 0), color:Lerp(Color3.new(1, 1, 1), 0.4), Enum.Material.Neon)
	wave.Shape = Enum.PartType.Cylinder
	wave.Transparency = 0.2
	tween(wave, 0.5, { Size = Vector3.new(0.3, 80, 80), Transparency = 1 }, Enum.EasingStyle.Quart)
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
		TextColor3 = Color3.new(1, 1, 1),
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

local function buildOverlay()
	flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50 }, gui)
	vignette = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "rbxasset://textures/ui/TopBar/WhiteOverlayAsset.png",
		ImageTransparency = 1,
		ZIndex = 5,
	}, gui)
	-- Bordes oscuros con gradiente (viñeta) para la velocidad
	vignette.Image = ""
	vignette.BackgroundTransparency = 1
	local vg = new("Frame", { Name = "V", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 5 }, vignette)
	new("UIGradient", {
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 1), NumberSequenceKeypoint.new(0.75, 1), NumberSequenceKeypoint.new(1, 0) }),
	}, vg)
	vignette.Visible = false

	-- Líneas de velocidad alrededor del centro
	speedLines = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 6 }, gui)
	for k = 1, 28 do
		local a = k / 28 * 360
		local holder = new("Frame", {
			Size = UDim2.fromOffset(0, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Rotation = a,
		}, speedLines)
		new("Frame", {
			Name = "Line",
			Size = UDim2.fromOffset(4, 220),
			Position = UDim2.fromOffset(0, -560),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, holder)
	end

	-- Rayos detrás del huevo al final
	raysFrame = new("Frame", {
		Size = UDim2.fromOffset(1400, 1400),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 4,
	}, gui)
	for k = 1, 16 do
		local holder = new("Frame", { Size = UDim2.fromOffset(0, 0), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, Rotation = k / 16 * 360 }, raysFrame)
		local ray = new("Frame", {
			Name = "Ray",
			Size = UDim2.fromOffset(90, 700),
			Position = UDim2.fromOffset(0, -350),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.55,
			BorderSizePixel = 0,
			ZIndex = 4,
		}, holder)
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.2, 1) }, ray)
	end

	worldTitle = label({ Size = UDim2.new(0.9, 0, 0, 72), Position = UDim2.fromScale(0.5, 0.2) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 72) }, worldTitle)
	subTitle = label({ Size = UDim2.new(0.8, 0, 0, 42), Position = UDim2.fromScale(0.5, 0.29), TextColor3 = Color3.fromRGB(255, 220, 60) })
	new("UISizeConstraint", { MaxSize = Vector2.new(800, 42) }, subTitle)
	chanceLabel = label({ Size = UDim2.new(0.85, 0, 0, 36), Position = UDim2.fromScale(0.5, 0.8) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 36) }, chanceLabel)
	oddsLabel = label({ Size = UDim2.new(0.6, 0, 0, 30), Position = UDim2.fromScale(0.5, 0.87), TextColor3 = Color3.fromRGB(190, 255, 190) })
	new("UISizeConstraint", { MaxSize = Vector2.new(600, 30) }, oddsLabel)

	-- Barra de mundos: un punto por mundo, se iluminan al pasar
	progress = new("Frame", {
		Size = UDim2.fromOffset(#Config.Worlds * 44, 40),
		Position = UDim2.new(0.5, 0, 0, 96),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 40,
	}, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 8) }, progress)
	for i in Config.Worlds do
		local d = new("Frame", { Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromRGB(40, 40, 60), LayoutOrder = i, ZIndex = 40 }, progress)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		new("UIStroke", { Thickness = 3, Color = Color3.new(0, 0, 0) }, d)
		new("TextLabel", {
			Name = "Num",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = tostring(i),
			TextScaled = true,
			FontFace = FONT,
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 41,
		}, d)
		dots[i] = d
	end
end

local function resetDots(best: number)
	for i, d in dots do
		d.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		local num = d:FindFirstChild("Num") :: TextLabel
		num.Text = if i == best then "🏁" else tostring(i)
		d.Size = UDim2.fromOffset(36, 36)
	end
end

local function lightDot(i: number)
	local d = dots[i]
	if not d then
		return
	end
	d.BackgroundColor3 = Config.Worlds[i].color
	d.Size = UDim2.fromOffset(50, 50)
	tween(d, 0.35, { Size = UDim2.fromOffset(36, 36) }, Enum.EasingStyle.Back)
end

local function doFlash(t: number, color: Color3?)
	flash.BackgroundColor3 = color or Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 0
	tween(flash, t, { BackgroundTransparency = 1 })
end

local function pop(l: TextLabel, from: number)
	local s = l:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, l)
	;(s :: UIScale).Scale = from
	tween(s :: UIScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function showWorld(i: number)
	local w = Config.Worlds[i]
	worldTitle.Text = string.format("MUNDO %d · %s", i, w.name:upper())
	worldTitle.TextColor3 = w.color:Lerp(Color3.new(1, 1, 1), 0.35)
	worldTitle.Visible = true
	pop(worldTitle, 1.6)
end

local function tint(color: Color3?)
	local cc = Lighting:FindFirstChild("PortalTint") :: ColorCorrectionEffect?
	if not cc then
		cc = new("ColorCorrectionEffect", { Name = "PortalTint" }, Lighting)
	end
	if color then
		tween(cc :: ColorCorrectionEffect, 0.3, { TintColor = Color3.new(1, 1, 1):Lerp(color, 0.25), Saturation = 0.3, Contrast = 0.1 })
	else
		tween(cc :: ColorCorrectionEffect, 0.4, { TintColor = Color3.new(1, 1, 1), Saturation = 0, Contrast = 0 })
	end
end

----------------------------------------------------------------------
-- Cámara: posición base + temblor + giro, aplicados cada frame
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
		local off = CFrame.new(math.sin(t * 61) * shakeAmp, math.cos(t * 53) * shakeAmp, 0)
		camera.CFrame = camBase * off * CFrame.Angles(0, 0, roll)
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

local function rollTo(target: number, t: number)
	local v = new("NumberValue", { Value = roll })
	local c = v.Changed:Connect(function(x)
		roll = x
	end)
	local tw = tween(v, t, { Value = target }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	tw.Completed:Once(function()
		c:Disconnect()
		v:Destroy()
	end)
end

----------------------------------------------------------------------
-- El final según el nivel de espectáculo
----------------------------------------------------------------------
local function lightning(parent: Instance, from: Vector3, to: Vector3, color: Color3)
	local pts = { from }
	local n = 6
	for k = 1, n - 1 do
		local p = from:Lerp(to, k / n) + Vector3.new(math.random(-3, 3), math.random(-3, 3), math.random(-3, 3))
		table.insert(pts, p)
	end
	table.insert(pts, to)
	for k = 1, #pts - 1 do
		local a, b = pts[k], pts[k + 1]
		local seg = part(parent, Vector3.new(0.35, 0.35, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, Enum.Material.Neon)
		tween(seg, 0.25, { Transparency = 1 })
		task.delay(0.3, function()
			seg:Destroy()
		end)
	end
end

local function finale(folder: Instance, result: { [string]: any }, depth: number)
	local tier = tierOf(result)
	local rarity = Config.Rarities[result.rarity or "Comun"] or Config.Rarities.Comun
	local color = rarity.color
	local w = Config.Worlds[depth]
	local island = folder:FindFirstChild("Island" .. depth) :: BasePart?
	local spot = if island then island.Position + Vector3.new(0, 2, 0) else camBase.Position + camBase.LookVector * 20
	local model = EggModel.build(depth, 1.6)
	model:PivotTo(CFrame.new(spot - Vector3.new(0, 10, 0)))
	model.Parent = folder
	local h = model:GetAttribute("Height") :: number
	local center = spot + Vector3.new(0, h * 0.5, 0)

	-- Aura del color de la rareza alrededor del huevo
	local aura = part(folder, Vector3.one * h * 1.5, CFrame.new(center), color, Enum.Material.ForceField)
	aura.Shape = Enum.PartType.Ball
	aura.Transparency = 1
	new("PointLight", { Color = color, Range = 30, Brightness = 0 }, aura)

	-- Tensión previa: cuanto más raro, más larga y oscura
	local camEnd = CFrame.lookAt(center + Vector3.new(0, h * 0.4 + 2, 18 + h), center)
	camBase = CFrame.lookAt(center + Vector3.new(0, h + 10, 40 + h), center)
	if tier >= 5 then
		tween(Lighting:FindFirstChild("PortalTint") :: any, 0.4, { Brightness = -0.35, Saturation = -0.6 })
		chanceLabel.Text = "…"
		chanceLabel.Visible = true
		for k = 1, (if tier >= 6 then 6 else 4) do
			lightning(folder, center + Vector3.new(math.random(-30, 30), 30, math.random(-20, 0)), center, color)
			sound(0.5 + k * 0.06, 0.7)
			shakeAmp = 0.8
			doFlash(0.15, color)
			task.wait(0.28)
		end
		tint(w.color)
	elseif tier >= 3 then
		for k = 1, tier - 1 do
			sound(0.7 + k * 0.1, 0.5)
			task.wait(0.22)
		end
	end
	moveCamera(camEnd, if tier >= 4 then 0.9 else 0.5, Enum.EasingStyle.Quart)

	-- El huevo sube girando
	local riseStart = os.clock()
	local spinConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - riseStart
		local up = math.min(1, t / 0.6)
		local y = -10 * (1 - up) ^ 3 + math.sin(os.clock() * 2) * 0.4
		local wob = if tier >= 4 then math.sin(os.clock() * 18) * math.rad(math.min(10, t * 6)) else 0
		model:PivotTo(CFrame.new(spot + Vector3.new(0, y, 0)) * CFrame.Angles(0, t * (1.4 + tier * 0.3), wob))
		aura.CFrame = CFrame.new(center + Vector3.new(0, y, 0))
	end)
	doFlash(0.5, color:Lerp(Color3.new(1, 1, 1), 0.5))
	sound(1 + tier * 0.08, 0.7)
	shakeAmp = 0.15 * tier

	-- Pilar de luz (rara en adelante)
	if tier >= 2 then
		local pillar = part(folder, Vector3.new(200, h * 1.2, h * 1.2), CFrame.new(spot + Vector3.new(0, 100, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.Neon)
		pillar.Shape = Enum.PartType.Cylinder
		pillar.Transparency = 1
		tween(pillar, 0.4, { Transparency = 0.55 })
		tween(aura, 0.4, { Transparency = 0.2 })
		tween(aura:FindFirstChildOfClass("PointLight") :: any, 0.4, { Brightness = 4 })
	end
	-- Anillos girando alrededor (épica en adelante)
	local halos: { BasePart } = {}
	if tier >= 3 then
		for k = 1, math.min(tier - 1, 4) do
			local halo = part(folder, Vector3.new(0.4, h * (1.6 + k * 0.4), h * (1.6 + k * 0.4)), CFrame.new(center), color:Lerp(Color3.new(1, 1, 1), k * 0.12), Enum.Material.Neon)
			halo.Shape = Enum.PartType.Cylinder
			halo.Transparency = 0.6
			table.insert(halos, halo)
		end
	end
	local haloConn = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for k, halo in halos do
			halo.CFrame = CFrame.new(center) * CFrame.Angles(t * (0.8 + k * 0.4), t * (1.1 - k * 0.3), k)
		end
	end)
	-- Onda expansiva + rayos de pantalla (legendaria en adelante)
	local rayConn: RBXScriptConnection? = nil
	if tier >= 4 then
		local wave = part(folder, Vector3.one * 2, CFrame.new(center), color, Enum.Material.Neon)
		wave.Shape = Enum.PartType.Ball
		wave.Transparency = 0.3
		tween(wave, 0.8, { Size = Vector3.one * 90, Transparency = 1 }, Enum.EasingStyle.Quart)
		for _, holder in raysFrame:GetChildren() do
			local ray = holder:FindFirstChild("Ray") :: Frame?
			if ray then
				ray.BackgroundColor3 = color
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
		shakeAmp = 1.2
	end

	-- Textos
	worldTitle.Text = "¡HUEVO DEL " .. w.name:upper() .. "!"
	worldTitle.TextColor3 = w.color:Lerp(Color3.new(1, 1, 1), 0.35)
	worldTitle.Visible = true
	pop(worldTitle, 0.2)
	local hint = HINTS[math.clamp(rarity.order, 1, #HINTS)]
	if result.shiny then
		hint = "✨ ¡Brilla con fuerza! ✨  " .. hint
	end
	subTitle.Text = hint
	subTitle.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.2)
	subTitle.Visible = true
	pop(subTitle, 0.2)
	chanceLabel.Text = "Va a tu incubadora · eclosiona en " .. Config.formatTime(Config.hatchTime(depth, (State.data and State.data.upgrades.warmth) or 0))
	chanceLabel.Visible = true
	if result.odds then
		oddsLabel.Text = oddsText(result.odds)
		oddsLabel.TextColor3 = if tier >= 4 then color:Lerp(Color3.new(1, 1, 1), 0.3) else Color3.fromRGB(190, 255, 190)
		oddsLabel.Visible = true
		pop(oddsLabel, 0.2)
	end

	-- Secreta / brillante máximo: el texto cambia de color sin parar y caen rayos
	local hold = 1.9 + tier * 0.35
	local t0 = os.clock()
	while os.clock() - t0 < hold do
		if tier >= 6 then
			subTitle.TextColor3 = Color3.fromHSV((os.clock() * 0.6) % 1, 0.7, 1)
		end
		if tier >= 5 and math.random() < 0.06 then
			lightning(folder, center + Vector3.new(math.random(-25, 25), 28, math.random(-15, 5)), center, color)
			shakeAmp = math.max(shakeAmp, 0.5)
		end
		task.wait()
	end

	spinConn:Disconnect()
	haloConn:Disconnect()
	if rayConn then
		rayConn:Disconnect()
	end
end

----------------------------------------------------------------------
-- La cinemática
----------------------------------------------------------------------
local function cleanup(oldFov: number)
	stopCamera()
	tint(nil)
	local cc = Lighting:FindFirstChild("PortalTint") :: ColorCorrectionEffect?
	if cc then
		cc.Brightness = 0
	end
	local leftover = workspace:FindFirstChild("PortalJourney")
	if leftover then
		leftover:Destroy()
	end
	for _, el in { worldTitle, subTitle, chanceLabel, oddsLabel, progress, speedLines, vignette, raysFrame } :: { GuiObject } do
		el.Visible = false
	end
	camera.FieldOfView = oldFov
	camera.CameraType = Enum.CameraType.Custom
end

local function playJourney(result: { [string]: any })
	local depth = result.depth :: number
	local folder = new("Folder", { Name = "PortalJourney" }, workspace)
	local portals: { Portal } = {}
	local last = math.min(depth + 1, #Config.Worlds)
	for i = 1, last do
		portals[i] = buildPortal(folder, portalCF(i), Config.Worlds[i].color)
		if i <= depth then
			buildZone(folder, i)
		end
	end

	local data = State.data
	resetDots(if data then data.bestWorld or 0 else 0)
	progress.Visible = true

	-- 1) La cámara se lanza contra el portal comunitario
	camera.CameraType = Enum.CameraType.Scriptable
	startCamera()
	local portal = workspace:FindFirstChild("Map") and (workspace :: any).Map:FindFirstChild("Portal")
	local home = portal and (portal :: Model).PrimaryPart
	if home then
		local p = (home :: BasePart).Position
		local side = if camera.CFrame.Position.Z >= p.Z then 1 else -1
		moveCamera(CFrame.lookAt(p + Vector3.new(0, 2, 26 * side), p), 0.35, Enum.EasingStyle.Quad)
		sound(0.6, 0.6)
		tween(camera, 0.45, { FieldOfView = 100 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		moveCamera(CFrame.lookAt(p + Vector3.new(0, 0, 1 * side), p - Vector3.new(0, 0, 10 * side)), 0.45, Enum.EasingStyle.Quad)
	end
	doFlash(0.6, Config.Worlds[1].color:Lerp(Color3.new(1, 1, 1), 0.6))
	tint(Config.Worlds[1].color)

	-- 2) Túnel: la velocidad sube en cada mundo
	camBase = CFrame.lookAt(ORIGIN + Vector3.new(0, 0, 30), ORIGIN)
	camera.FieldOfView = 85
	local stars, emitter = buildStars(folder)
	local starConn = RunService.RenderStepped:Connect(function()
		stars.CFrame = camera.CFrame * CFrame.new(0, 0, -70)
	end)
	speedLines.Visible = true
	vignette.Visible = true
	local lineConn = RunService.RenderStepped:Connect(function()
		for _, holder in speedLines:GetChildren() do
			local line = holder:FindFirstChild("Line") :: Frame?
			if line then
				line.BackgroundTransparency = if math.random() < 0.35 then 0.25 else 0.9
			end
		end
	end)

	for i = 1, depth do
		local wc = Config.Worlds[i].color
		emitter.Color = ColorSequence.new(Color3.new(1, 1, 1), wc)
		emitter.Rate = 120 + i * 40
		local speed = math.max(0.22, 0.42 - i * 0.03)
		moveCamera(portalCF(i) * CFrame.new(0, 0, 4), speed, Enum.EasingStyle.Quad)
		shatter(folder, portals[i], wc)
		doFlash(0.3, wc:Lerp(Color3.new(1, 1, 1), 0.5))
		sound(0.9 + i * 0.12, 0.6)
		shakeAmp = 0.5 + i * 0.1
		rollTo(if i % 2 == 0 then -0.25 else 0.25, 0.3)
		tween(camera, 0.3, { FieldOfView = math.min(110, 85 + i * 4) })
		tint(wc)
		lightDot(i)
		showWorld(i)
		if i < depth then
			moveCamera(portalCF(i + 1) * CFrame.new(0, 0, 18), speed + 0.12, Enum.EasingStyle.Linear)
		end
	end
	rollTo(0, 0.4)

	-- 3) El portal siguiente no se abre: cámara lenta, latido y se rompe
	if depth < #Config.Worlds then
		local nextPortal = portals[depth + 1]
		emitter.Rate = 30
		speedLines.Visible = false
		tween(camera, 0.6, { FieldOfView = 70 })
		moveCamera(portalCF(depth + 1) * CFrame.new(0, 0, 24), 0.7, Enum.EasingStyle.Quart)
		local ch = result.chances and result.chances[depth + 1]
		if ch then
			chanceLabel.Text = string.format("¿Se abrirá?  ·  %d %%", math.floor(ch * 100 + 0.5))
			chanceLabel.Visible = true
			pop(chanceLabel, 0.4)
		end
		-- Latidos: el portal parpadea intentando abrirse
		for k = 1, 3 do
			tween(nextPortal.membrane, 0.12, { Transparency = 0.05 })
			sound(0.5, 0.6)
			shakeAmp = 0.35
			task.wait(0.16)
			tween(nextPortal.membrane, 0.2, { Transparency = 0.5 })
			task.wait(0.2 + k * 0.05)
		end
		for _, p in nextPortal.ring do
			tween(p, 0.3, { Color = Color3.fromRGB(70, 70, 80) })
			tween(p, 0.9, { CFrame = p.CFrame - Vector3.new(0, math.random(15, 30), 0), Transparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end
		tween(nextPortal.membrane, 0.45, { Size = Vector3.new(0.4, 0.5, 0.5), Transparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		shakeAmp = 0.9
		sound(0.35, 0.8)
		if ch then
			chanceLabel.Text = string.format("Se cerró · tenías un %d %% · ¡más MANÁ = más fuerza!", math.floor(ch * 100 + 0.5))
		end
		task.wait(0.8)
	else
		-- ¡Último mundo! Explosión dorada
		doFlash(0.8, Color3.fromRGB(255, 230, 120))
		shakeAmp = 1.5
		task.wait(0.4)
	end
	starConn:Disconnect()
	lineConn:Disconnect()
	emitter.Enabled = false
	speedLines.Visible = false
	vignette.Visible = false
	worldTitle.Visible = false
	chanceLabel.Visible = false
	if result.record and depth > 1 then
		subTitle.Text = "🏁 ¡NUEVO RÉCORD!"
		subTitle.TextColor3 = Color3.fromRGB(255, 220, 60)
		subTitle.Visible = true
		pop(subTitle, 0.3)
		task.wait(0.7)
	end
	tween(camera, 0.4, { FieldOfView = 70 })

	-- 4) El huevo de ese mundo aparece en la isla
	finale(folder, result, depth)

	-- 5) Vuelta al portal
	doFlash(0.5)
end

local function conjure()
	if busy then
		return
	end
	busy = true
	local oldFov = camera.FieldOfView
	local result = Remotes.func("Conjure"):InvokeServer()
	if result and result.ok then
		local ok, err = pcall(playJourney, result)
		if not ok then
			warn("[Portal] Error en el viaje:", err)
			if onToast then
				onToast("¡Huevo conseguido! Va a tu incubadora", Color3.fromRGB(150, 255, 150))
			end
		end
		cleanup(oldFov)
	elseif result and result.msg and onToast then
		onToast(result.msg, Color3.fromRGB(150, 200, 255))
	end
	busy = false
end

PortalController.conjure = conjure

function PortalController.isBusy(): boolean
	return busy
end

function PortalController.setToast(fn: (string, Color3?) -> ())
	onToast = fn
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
end

return PortalController
