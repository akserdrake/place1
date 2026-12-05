--!strict
-- Efectos compartidos de las cinemáticas: nada de cubos, todo luz suave.
--   · Anillos y líneas con Beams (curvas, brillo, textura que se mueve).
--   · Estallidos de partículas, ondas esféricas, relámpagos con Beams.
--   · Cámara con temblor, sonido.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sounds = require(script.Parent.Sounds)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local Fx = {}

local WHITE = Color3.new(1, 1, 1)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
Fx.SPARK = SPARK
Fx.SMOKE = SMOKE

function Fx.new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end
local new = Fx.new

function Fx.tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local tween = Fx.tween

-- sonido genérico corto (clic con tono); los momentos importantes usan Sounds con nombre
function Fx.sound(pitch: number, volume: number?)
	Sounds.play("click", (volume or 0.5) * 0.8, pitch)
end

-- Ancla invisible (para Beams, partículas, luces)
function Fx.anchor(parent: Instance, cf: CFrame, size: Vector3?): Part
	return new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Transparency = 1, Size = size or Vector3.one * 0.2, CFrame = cf,
	}, parent)
end

function Fx.ball(parent: Instance, pos: Vector3, d: number, color: Color3, mat: Enum.Material?, transp: number?): Part
	return new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = CFrame.new(pos), Color = color,
		Material = mat or Enum.Material.Neon, Transparency = transp or 0,
	}, parent)
end

-- Anillo de luz: 8 arcos Beam curvados (círculo perfecto). Devuelve el ancla para girarlo/moverlo.
function Fx.ring(parent: Instance, cf: CFrame, radius: number, width: number, color: Color3, opts: { [string]: any }?): Part
	local o = opts or {}
	local anchor = Fx.anchor(parent, cf)
	local n = 8
	local k = 4 / 3 * math.tan(math.pi / (2 * n)) * radius
	local atts = {}
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local pos = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		table.insert(atts, new("Attachment", { CFrame = CFrame.fromMatrix(pos, tangent, Vector3.yAxis) }, anchor))
	end
	for i = 1, n do
		new("Beam", {
			Attachment0 = atts[i], Attachment1 = atts[(i % n) + 1],
			CurveSize0 = k, CurveSize1 = -k,
			Width0 = width, Width1 = width, Segments = 14,
			FaceCamera = o.flat ~= true, LightEmission = 1, LightInfluence = 0,
			Color = ColorSequence.new(color), Transparency = NumberSequence.new(o.transparency or 0.05),
			Texture = o.texture or SPARK, TextureMode = Enum.TextureMode.Wrap,
			TextureLength = o.texLength or 2.5, TextureSpeed = o.texSpeed or 1.5,
			Brightness = o.brightness or 1,
		}, atts[i])
	end
	anchor:SetAttribute("Radius", radius)
	return anchor
end

-- Cambia el radio de un anillo creado con Fx.ring
function Fx.setRingRadius(anchor: BasePart, radius: number)
	local n = 8
	local k = 4 / 3 * math.tan(math.pi / (2 * n)) * radius
	local i = 0
	for _, att in anchor:GetChildren() do
		if att:IsA("Attachment") then
			local a = i / n * math.pi * 2
			att.CFrame = CFrame.fromMatrix(Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius), Vector3.new(-math.sin(a), 0, math.cos(a)), Vector3.yAxis)
			for _, b in att:GetChildren() do
				if b:IsA("Beam") then
					b.CurveSize0 = k
					b.CurveSize1 = -k
				end
			end
			i += 1
		end
	end
end

function Fx.setRingColor(anchor: BasePart, color: Color3, transparency: number?)
	for _, b in anchor:GetDescendants() do
		if b:IsA("Beam") then
			b.Color = ColorSequence.new(color)
			if transparency then
				b.Transparency = NumberSequence.new(transparency)
			end
		end
	end
end

-- Línea de luz recta entre dos puntos
function Fx.line(parent: Instance, a: Vector3, b: Vector3, width: number, color: Color3, opts: { [string]: any }?): (Part, Beam)
	local o = opts or {}
	local anchor = Fx.anchor(parent, CFrame.new(a))
	local a0 = new("Attachment", {}, anchor)
	local a1 = new("Attachment", { Position = b - a }, anchor)
	local beam = new("Beam", {
		Attachment0 = a0, Attachment1 = a1, Width0 = width, Width1 = o.width1 or width,
		FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 2,
		Color = ColorSequence.new(color), Transparency = NumberSequence.new(o.transparency or 0),
		Texture = o.texture or SPARK, TextureMode = Enum.TextureMode.Wrap, TextureLength = 3, TextureSpeed = o.texSpeed or 2,
		Brightness = o.brightness or 1,
	}, anchor)
	return anchor, beam
end

-- Relámpago quebrado hecho de Beams; se apaga solo
function Fx.lightning(parent: Instance, from: Vector3, to: Vector3, color: Color3, width: number?)
	local pts = { from }
	for k = 1, 6 do
		table.insert(pts, from:Lerp(to, k / 7) + Vector3.new(math.random(-30, 30) / 10, math.random(-30, 30) / 10, math.random(-30, 30) / 10))
	end
	table.insert(pts, to)
	local anchor = Fx.anchor(parent, CFrame.new())
	local atts = {}
	for _, p in pts do
		table.insert(atts, new("Attachment", { Position = p }, anchor))
	end
	local beams = {}
	for i = 1, #atts - 1 do
		table.insert(beams, new("Beam", {
			Attachment0 = atts[i], Attachment1 = atts[i + 1], Width0 = width or 0.8, Width1 = (width or 0.8) * 0.7,
			FaceCamera = true, LightEmission = 1, LightInfluence = 0, Segments = 1, Brightness = 4,
			Color = ColorSequence.new(WHITE:Lerp(color, 0.4)), Transparency = NumberSequence.new(0),
		}, anchor))
	end
	new("PointLight", { Color = color, Range = 40, Brightness = 6 }, new("Attachment", { Position = to }, anchor))
	task.spawn(function()
		for t = 0, 1, 0.1 do
			for _, b in beams do
				b.Transparency = NumberSequence.new(t)
			end
			task.wait(0.03)
		end
		anchor:Destroy()
	end)
end

-- Estallido de partículas en un punto
function Fx.burst(parent: Instance, pos: Vector3, colors: { Color3 }, count: number, speed: number?, size: number?, texture: string?)
	local a = Fx.anchor(parent, CFrame.new(pos))
	local pe = new("ParticleEmitter", {
		Texture = texture or SPARK, Rate = 0, Lifetime = NumberRange.new(0.6, 1.4),
		Speed = NumberRange.new((speed or 30) * 0.5, speed or 30), SpreadAngle = Vector2.new(180, 180),
		Drag = 3, LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 1.4), NumberSequenceKeypoint.new(1, 0) }),
		Color = if #colors > 1 then ColorSequence.new(colors[1], colors[2]) else ColorSequence.new(colors[1]),
		RotSpeed = NumberRange.new(-200, 200), Rotation = NumberRange.new(0, 360),
	}, a)
	pe:Emit(count)
	task.delay(2, function()
		a:Destroy()
	end)
end

-- Onda esférica que crece y se desvanece
function Fx.shockwave(parent: Instance, pos: Vector3, color: Color3, size: number, t: number?)
	local b = Fx.ball(parent, pos, 1, color, Enum.Material.ForceField, 0)
	tween(b, t or 0.7, { Size = Vector3.one * size, Transparency = 1 }, Enum.EasingStyle.Quart)
	local b2 = Fx.ball(parent, pos, 1, WHITE:Lerp(color, 0.3), Enum.Material.Neon, 0.3)
	tween(b2, (t or 0.7) * 0.6, { Size = Vector3.one * size * 0.5, Transparency = 1 }, Enum.EasingStyle.Quart)
	task.delay((t or 0.7) + 0.1, function()
		b:Destroy()
		b2:Destroy()
	end)
end

-- Onda plana en el suelo (anillo de luz que se expande)
function Fx.groundWave(parent: Instance, pos: Vector3, color: Color3, size: number, t: number?)
	local r = Fx.ring(parent, CFrame.new(pos), 1, 1.6, color, { transparency = 0 })
	local v = new("NumberValue", { Value = 1 })
	v.Changed:Connect(function(x)
		Fx.setRingRadius(r, x)
		Fx.setRingColor(r, color, math.clamp((x - 1) / size, 0, 1))
	end)
	tween(v, t or 0.8, { Value = size }, Enum.EasingStyle.Quart)
	task.delay((t or 0.8) + 0.05, function()
		r:Destroy()
		v:Destroy()
	end)
end

----------------------------------------------------------------------
-- Cámara de cinemática: base + temblor + giro
----------------------------------------------------------------------
local camera = workspace.CurrentCamera
Fx.cam = { base = CFrame.new(), shake = 0, roll = 0, fovKick = 0 }
local camConn: RBXScriptConnection? = nil

function Fx.startCamera()
	camera.CameraType = Enum.CameraType.Scriptable
	Fx.cam.base = camera.CFrame
	Fx.cam.shake = 0
	Fx.cam.roll = 0
	if camConn then
		camConn:Disconnect()
	end
	camConn = RunService.RenderStepped:Connect(function(dt)
		local c = Fx.cam
		c.shake = math.max(0, c.shake - dt * 2.4)
		local t = os.clock()
		local s = c.shake
		camera.CFrame = c.base * CFrame.new(math.noise(t * 22, 0.3) * s * 1.6, math.noise(0.7, t * 22) * s * 1.6, 0) * CFrame.Angles(0, 0, c.roll + math.noise(t * 9, 4.1) * s * 0.03)
	end)
end

function Fx.stopCamera()
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	Fx.cam.shake = 0
	Fx.cam.roll = 0
	camera.CameraType = Enum.CameraType.Custom
end

-- Congela al jugador durante las cinemáticas (no se mueve hasta que acaban)
local controls: any = nil
function Fx.freeze(on: boolean)
	pcall(function()
		if not controls then
			local ps = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerScripts")
			local mod = ps and ps:FindFirstChild("PlayerModule")
			if mod then
				controls = (require(mod :: ModuleScript) :: any):GetControls()
			end
		end
		if controls then
			if on then
				controls:Disable()
			else
				controls:Enable()
			end
		end
	end)
	local char = game:GetService("Players").LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = if on then 0 else Config.WalkSpeed
		hum.JumpPower = if on then 0 else 50
	end
end

function Fx.shake(amount: number)
	Fx.cam.shake = math.max(Fx.cam.shake, amount)
end

-- Temblor sin tomar la cámara (cuando juegas normal): usa el CameraOffset del humanoide
function Fx.shakePlayer(amount: number, duration: number)
	local char = game:GetService("Players").LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local h = hum :: Humanoid
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = 1 - (os.clock() - t0) / duration
		if k <= 0 then
			h.CameraOffset = Vector3.zero
			conn:Disconnect()
			return
		end
		local t = os.clock()
		h.CameraOffset = Vector3.new(math.noise(t * 30, 1) * amount * k, math.noise(2, t * 30) * amount * k, 0)
	end)
end

return Fx
