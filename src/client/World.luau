--!strict
-- Lo que pasa en el mundo, en el cliente:
--   · Aura de mago alrededor de quien lee el Grimorio (anillos de luz suaves, no cubos).
--   · Huevos en el suelo de tu recinto: cuenta atrás y "Abrir huevo" cuando están listos.
--   · Las criaturas del prado pasean (caminan, se paran, miran) con su animación.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local ModelAnimator = require(ReplicatedStorage.Shared.ModelAnimator)
local ReadingRig = require(ReplicatedStorage.Shared.ReadingRig)
local Hatch = require(script.Parent.Hatch)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)

local World = {}

local player = Players.LocalPlayer
local AURA = Color3.fromHex("ff9a1f")
local AURA_HOT = Color3.fromHex("ffe600")
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local MEADOW = { -26, 26, -6, 30 } -- zona del prado en coordenadas locales del recinto

local onToast: ((string, Color3?, string?) -> ())? = nil
local onOpen: ((string, string?) -> ())? = nil
function World.setOpenHandler(fn: (string, string?) -> ())
	onOpen = fn
end
function World.setToast(fn: (string, Color3?, string?) -> ())
	onToast = fn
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

----------------------------------------------------------------------
-- Aura de mago: anillos hechos con haces de luz (Beams) curvados, partículas y luz
----------------------------------------------------------------------
type Aura = { folder: Folder, anchor: Part, rings: { { holder: Attachment, speed: number, base: CFrame } }, pulse: number, light: PointLight, sparks: ParticleEmitter }
local auras: { [Player]: Aura } = {}

-- Un anillo = 8 arcos de Beam entre 8 attachments (curvas bezier ~ círculo perfecto)
local function beamRing(anchor: BasePart, radius: number, width: number, color: Color3)
	local n = 8
	local k = 4 / 3 * math.tan(math.pi / (2 * n)) * radius
	local atts = {}
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		-- eje X del attachment = tangente del círculo
		local pos = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		local att = new("Attachment", { CFrame = CFrame.fromMatrix(pos, tangent, Vector3.yAxis) }, anchor)
		att:SetAttribute("Base", att.CFrame)
		table.insert(atts, att)
	end
	for i = 1, n do
		local a0, a1 = atts[i], atts[(i % n) + 1]
		new("Beam", {
			Attachment0 = a0, Attachment1 = a1,
			CurveSize0 = k, CurveSize1 = -k,
			Width0 = width, Width1 = width,
			Segments = 12,
			FaceCamera = true,
			LightEmission = 1,
			LightInfluence = 0,
			Color = ColorSequence.new(color),
			Transparency = NumberSequence.new(0.15),
			Texture = "rbxasset://textures/particles/sparkles_main.dds",
			TextureMode = Enum.TextureMode.Wrap,
			TextureLength = 2,
			TextureSpeed = 1.5,
		}, a0)
	end
end

local function buildAura(p: Player): Aura
	local folder = new("Folder", { Name = "Aura_" .. p.Name }, workspace)
	local anchor = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.one * 0.2,
	}, folder)
	local rings = {}
	local specs = {
		{ r = 6.5, w = 0.5, c = AURA, speed = 0.7, base = CFrame.new(0, -2.8, 0) },
		{ r = 4.6, w = 0.35, c = AURA_HOT, speed = -1.1, base = CFrame.new(0, -2.75, 0) },
		{ r = 2.3, w = 0.3, c = AURA_HOT, speed = 2, base = CFrame.new(0, 0.3, -2.4) * CFrame.Angles(math.rad(90), 0, 0) },
		{ r = 3.2, w = 0.25, c = AURA, speed = 1.3, base = CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(70), 0, math.rad(20)) },
	}
	for i, sp in specs do
		local sub = new("Part", {
			Name = "R" .. i, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			Transparency = 1, Size = Vector3.one * 0.2,
		}, folder)
		beamRing(sub, sp.r, sp.w, sp.c)
		table.insert(rings, { holder = sub :: any, speed = sp.speed, base = sp.base })
	end
	local sparks = new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Rate = 22, Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(180, 40), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(AURA_HOT, AURA), Acceleration = Vector3.new(0, 7, 0),
		Shape = Enum.ParticleEmitterShape.Disc, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
	}, anchor)
	local l = new("PointLight", { Color = AURA, Range = 18, Brightness = 2 }, anchor)
	return { folder = folder, anchor = anchor, rings = rings, pulse = 0, light = l, sparks = sparks }
end

local function updateAuras(dt: number)
	for _, p in Players:GetPlayers() do
		local reading = p:GetAttribute("Reading") == true
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local aura = auras[p]
		if reading and root then
			if not aura then
				aura = buildAura(p)
				auras[p] = aura
			end
			local a = aura :: Aura
			a.pulse = math.max(0, a.pulse - dt * 2.5)
			local mult = (p:GetAttribute("ManaMult") :: number?) or 1
			local heat = math.clamp((mult - 1) / 10, 0, 1)
			local base = CFrame.new(root.Position) * CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
			local t = os.clock()
			local sc = 1 + a.pulse * 0.35 + heat * 0.25
			for i, ring in a.rings do
				local part = ring.holder :: any
				part.CFrame = base * ring.base * CFrame.Angles(0, t * ring.speed * (1 + heat * 2), 0)
				-- crecer con el pulso: mover los attachments
				for _, att in part:GetChildren() do
					if att:IsA("Attachment") and att:GetAttribute("Base") then
						local b = att:GetAttribute("Base") :: CFrame
						att.CFrame = CFrame.fromMatrix(b.Position * sc, b.XVector, b.YVector)
						for _, bm in att:GetChildren() do
							if bm:IsA("Beam") then
								bm.Color = ColorSequence.new(AURA:Lerp(AURA_HOT, math.max(a.pulse, heat)))
								local k = 4 / 3 * math.tan(math.pi / 16) * b.Position.Magnitude * sc
								bm.CurveSize0 = k
								bm.CurveSize1 = -k
							end
						end
					end
				end
				local _ = i
			end
			a.anchor.CFrame = base * CFrame.new(0, -2.6, 0)
			a.sparks.Rate = 22 + heat * 80
			a.light.Brightness = 2 + a.pulse * 4 + heat * 3
		elseif aura then
			aura.folder:Destroy()
			auras[p] = nil
		end
	end
end

function World.pulseAura()
	local a = auras[player]
	if a then
		a.pulse = 1
	end
end

----------------------------------------------------------------------
-- Rincón de lectura (en tu recinto): "Sentarse a leer"
----------------------------------------------------------------------
function World.startReading()
	local res = Remotes.func("Read"):InvokeServer(true)
	if res and not res.ok and res.msg and onToast then
		onToast(res.msg)
	end
end

function World.stopReading()
	Remotes.func("Read"):InvokeServer(false)
end

-- Asiento de tu rincón (para la guía y el botón de acción)
function World.mySeat(): BasePart?
	local idx = player:GetAttribute("PlotIndex")
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	local plot = plots and idx and plots:FindFirstChild("Plot" .. tostring(idx))
	local nook = plot and plot:FindFirstChild("ReadingNook")
	return nook and nook:FindFirstChild("Seat") :: BasePart?
end

local seatPrompt: ProximityPrompt? = nil
local function updateNook()
	local seat = World.mySeat()
	if not seat then
		return
	end
	if not seatPrompt or seatPrompt.Parent ~= seat then
		if seatPrompt then
			seatPrompt:Destroy()
		end
		seatPrompt = new("ProximityPrompt", {
			ActionText = "Sentarse a leer",
			ObjectText = "Rincón de lectura",
			KeyboardKeyCode = Enum.KeyCode.E,
			HoldDuration = 0,
			MaxActivationDistance = 12,
			RequiresLineOfSight = false,
		}, seat)
		;(seatPrompt :: ProximityPrompt).Triggered:Connect(World.startReading)
	end
	;(seatPrompt :: ProximityPrompt).Enabled = player:GetAttribute("Reading") ~= true
end

-- Piezas que se mueven en los arcos de lectura (medallón, engranajes, gemas...)
local archT = 0
local function animateArches(dt: number)
	archT += dt
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if not plots then
		return
	end
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, plot in plots:GetChildren() do
		local nook = plot:FindFirstChild("ReadingNook")
		local arch = nook and nook:FindFirstChild("Arch")
		if arch and (nook:GetPivot().Position - eye).Magnitude < 220 then
			for _, mv in arch:GetChildren() do
				if mv:IsA("Model") and mv.PrimaryPart then
					local hinge = mv:GetAttribute("BaseCF") :: CFrame?
					if not hinge then
						hinge = mv.PrimaryPart.CFrame
						mv:SetAttribute("BaseCF", hinge)
					end
					mv:PivotTo((hinge :: CFrame) * ReadingRig.offset(mv:GetAttribute("Piece") :: string, archT))
				end
			end
		end
	end
end

----------------------------------------------------------------------
-- Huevos de tu recinto (en el suelo)
----------------------------------------------------------------------
local hatching = false

local function myPlot(): Model?
	local idx = player:GetAttribute("PlotIndex")
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	return plots and idx and plots:FindFirstChild("Plot" .. tostring(idx)) :: Model?
end

function World.myPlot(): Model?
	return myPlot()
end

local function hatch(egg: Model)
	local uid = egg:GetAttribute("EggUid")
	if hatching or not uid then
		return
	end
	hatching = true
	local cf = egg:GetPivot()
	local plot = myPlot()
	local inside = if plot and plot.PrimaryPart then (plot.PrimaryPart :: BasePart).Position else nil
	local res = Remotes.func("Hatch"):InvokeServer(uid)
	if res and res.ok then
		Hatch.play(cf, res, inside)
		if res.stored == false and onToast then
			onToast("Inventario lleno: vendida automáticamente")
		end
	elseif res and res.msg and onToast then
		onToast(res.msg)
	end
	hatching = false
end
World.hatch = hatch

type EggUI = { bb: BillboardGui, label: TextLabel, prompt: ProximityPrompt, ring: Part? }
local eggUI: { [Model]: EggUI } = {}

local function ensureEggUI(egg: Model): EggUI
	local ui = eggUI[egg]
	if ui then
		return ui
	end
	local root = egg.PrimaryPart :: BasePart
	local h = (egg:GetAttribute("Height") :: number?) or 6
	local bb = new("BillboardGui", {
		Size = UDim2.fromOffset(170, 74),
		StudsOffsetWorldSpace = Vector3.new(0, h + 2.5, 0),
		AlwaysOnTop = true,
		MaxDistance = 90,
		LightInfluence = 0,
	}, root)
	-- multiplicadores del huevo (tamaño, mutación, brillante): se ven desde que lo consigues
	local tag = Config.variantTag(egg:GetAttribute("Size") :: string?, egg:GetAttribute("Mut") :: string?, egg:GetAttribute("Shiny") == true, nil)
	local mut = Config.mutation(egg:GetAttribute("Mut") :: string?)
	local total = Config.totalMult(egg:GetAttribute("Size") :: string?, egg:GetAttribute("Mut") :: string?, nil, egg:GetAttribute("Shiny") == true)
	local tagL = new("TextLabel", {
		Size = UDim2.fromScale(1, 0.42), BackgroundTransparency = 1, TextScaled = true,
		FontFace = FONT, TextColor3 = mut.color or Color3.fromHex("ffe14a"),
		Text = if tag ~= "" then tag .. "  (x" .. Config.formatNumber(total) .. ")" else "",
	}, bb)
	new("UIStroke", { Thickness = 2.5 }, tagL)
	local label = new("TextLabel", {
		Size = UDim2.fromScale(1, 0.56), Position = UDim2.fromScale(0, 0.44), BackgroundTransparency = 1, TextScaled = true,
		FontFace = FONT, TextColor3 = Color3.new(1, 1, 1), Text = "",
	}, bb)
	new("UIStroke", { Thickness = 3 }, label)
	local prompt = new("ProximityPrompt", {
		ActionText = "Abrir huevo",
		ObjectText = "¡Listo!",
		KeyboardKeyCode = Enum.KeyCode.E,
		HoldDuration = 0.25,
		MaxActivationDistance = 12,
		RequiresLineOfSight = false,
		Enabled = false,
		Style = Enum.ProximityPromptStyle.Default,
	}, root)
	prompt.Triggered:Connect(function()
		hatch(egg)
	end)
	ui = { bb = bb, label = label, prompt = prompt }
	eggUI[egg] = ui :: EggUI
	return ui :: EggUI
end

-- Huevos listos de tu recinto (para la guía y el botón de acción)
function World.readyEggs(): (number, Model?)
	local plot = myPlot()
	local folder = plot and plot:FindFirstChild("Eggs")
	if not folder then
		return 0, nil
	end
	local n, first = 0, nil
	local now = workspace:GetServerTimeNow()
	for _, egg in folder:GetChildren() do
		local readyAt = egg:GetAttribute("ReadyAt")
		if readyAt and now >= readyAt then
			n += 1
			first = first or egg
		end
	end
	return n, first
end

-- Huevo listo más cercano a ti (a menos de 14 studs)
function World.nearReadyEgg(): Model?
	local plot = myPlot()
	local folder = plot and plot:FindFirstChild("Eggs")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not folder or not root then
		return nil
	end
	local best, bestD = nil, 14
	local now = workspace:GetServerTimeNow()
	for _, egg in folder:GetChildren() do
		local readyAt = egg:GetAttribute("ReadyAt")
		if readyAt and now >= readyAt and egg:IsA("Model") then
			local d = (egg:GetPivot().Position - root.Position).Magnitude
			if d < bestD then
				best, bestD = egg, d
			end
		end
	end
	return best
end

local function updateEggs()
	for egg, ui in eggUI do
		if not egg.Parent then
			eggUI[egg] = nil
		end
	end
	local plot = myPlot()
	local folder = plot and plot:FindFirstChild("Eggs")
	if not folder then
		return
	end
	local now = workspace:GetServerTimeNow()
	local t = os.clock()
	for _, egg in folder:GetChildren() do
		if egg:IsA("Model") and egg.PrimaryPart then
			local ui = ensureEggUI(egg)
			local readyAt = (egg:GetAttribute("ReadyAt") :: number?) or 0
			local left = readyAt - now
			local base = egg:GetAttribute("BaseCF") :: CFrame?
			if not base then
				base = egg:GetPivot()
				egg:SetAttribute("BaseCF", base)
			end
			if left <= 0 then
				ui.label.Text = "¡LISTO!"
				ui.label.TextColor3 = Color3.fromHex("8cff00")
				ui.prompt.Enabled = true
				-- el huevo listo se mueve: quiere salir
				local k = math.max(0, math.sin(t * 2.2))
				egg:PivotTo((base :: CFrame) * CFrame.Angles(math.sin(t * 15) * 0.1 * k, 0, math.sin(t * 13) * 0.12 * k))
			else
				ui.label.Text = Config.formatTime(left)
				ui.label.TextColor3 = Color3.new(1, 1, 1)
				ui.prompt.Enabled = false
				egg:PivotTo((base :: CFrame) * CFrame.new(0, math.sin(t * 1.5 + readyAt) * 0.08, 0))
			end
		end
	end
end

----------------------------------------------------------------------
-- Criaturas del prado: pasean y se paran (animación Walk / Idle)
----------------------------------------------------------------------
type Walker = { anim: any, state: string, target: Vector3?, wait: number, home: CFrame, hasWalk: boolean, speed: number }
local walkers: { [Model]: Walker } = {}

local function plotOf(model: Instance): Model?
	local p = model.Parent
	while p and not (p:IsA("Model") and p:GetAttribute("Index")) do
		p = p.Parent
	end
	return p :: Model?
end

local function randomMeadowPoint(plot: Model): Vector3
	local floor = plot.PrimaryPart :: BasePart
	local x = MEADOW[1] + math.random() * (MEADOW[2] - MEADOW[1])
	local z = MEADOW[3] + math.random() * (MEADOW[4] - MEADOW[3])
	return (floor.CFrame * CFrame.new(x, 0.5, z)).Position
end

local function updateCreatures(dt: number)
	local cam = workspace.CurrentCamera.CFrame.Position
	for model, w in walkers do
		if not model.Parent then
			walkers[model] = nil
			continue
		end
		local plot = plotOf(model)
		local pivot = model:GetPivot()
		local near = (pivot.Position - cam).Magnitude < 170
		if w.state == "idle" then
			w.wait -= dt
			if w.wait <= 0 and plot then
				w.target = randomMeadowPoint(plot)
				w.state = "walk"
				if w.hasWalk then
					w.anim:Play("Walk", true, 0.2)
				end
			end
		elseif w.state == "walk" and w.target then
			local flat = Vector3.new(w.target.X, pivot.Position.Y, w.target.Z)
			local d = flat - pivot.Position
			if d.Magnitude < 0.8 then
				w.state = "idle"
				w.wait = 1.5 + math.random() * 4
				w.anim:Play("Idle", true, 0.25)
			else
				-- girar suave hacia el destino y avanzar (los modelos miran hacia -Z)
				local want = CFrame.lookAt(pivot.Position, flat)
				local rot = pivot.Rotation:Lerp(want.Rotation, math.min(1, dt * 4))
				local step = math.min(d.Magnitude, w.speed * dt)
				model:PivotTo(CFrame.new(pivot.Position + rot.LookVector * step) * rot)
			end
		end
		if near then
			w.anim:Step(dt)
		end
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or not model:GetAttribute("CreatureId") or not model:GetAttribute("Display") or walkers[model] then
		return
	end
	task.defer(function()
		if not model:WaitForChild("Joints", 6) or not model.Parent then
			return
		end
		local ok, anim = pcall(function()
			local id = model:GetAttribute("CreatureId") :: string
			local a = ModelAnimator.new(model, CreatureModel.data(id), CreatureModel.clips(id))
			a:Play("Idle", true, 0)
			a.Time = math.random() * 3
			return a
		end)
		if ok and model.Parent then
			local clips = CreatureModel.clips(model:GetAttribute("CreatureId") :: string)
			local _, ext = model:GetBoundingBox()
			walkers[model :: Model] = {
				anim = anim, state = "idle", target = nil, wait = math.random() * 3,
				home = model:GetPivot(), hasWalk = clips and clips.Walk ~= nil,
				speed = 3 + math.min(ext.Y, 12) * 0.25,
			}
		end
	end)
end

----------------------------------------------------------------------
-- Portal del mapa: anillos de luz girando, remolino de partículas, haces de luz y
-- piedras flotantes orbitando (solo en el cliente, no cuesta nada al servidor)
----------------------------------------------------------------------
local function setupPortalFx()
	local map = workspace:WaitForChild("Map")
	local portal = map:WaitForChild("Portal") :: Model
	local membrane = portal:WaitForChild("Membrane") :: BasePart
	local c = membrane.Position
	local folder = new("Folder", { Name = "PortalFx" }, workspace)
	local magic, cyan, gold = Color3.fromHex("d000ff"), Color3.fromHex("00e5ff"), Color3.fromHex("ffc800")
	-- anillos en el plano del portal (XY)
	local rings = {}
	local R = Config.Layout.portalRadius
	for k, spec in { { R - 2, 1.4, magic, 0.5 }, { R * 0.7, 0.8, cyan, -0.8 }, { R * 0.45, 1, magic, 1.2 }, { R * 0.22, 0.7, Color3.new(1, 1, 1), -1.8 } } do
		local r = Fx.ring(folder, CFrame.new(c + Vector3.new(0, 0, 1.6)) * CFrame.Angles(math.rad(90), 0, 0), spec[1], spec[2], spec[3], { texSpeed = 2 + k })
		table.insert(rings, { a = r, speed = spec[4], base = spec[1] })
	end
	-- remolino: partículas que caen hacia el centro del portal
	local swirlA = Fx.anchor(folder, CFrame.new(c) * CFrame.Angles(math.rad(90), 0, 0), Vector3.new(24, 0.2, 24))
	new("ParticleEmitter", {
		Texture = Fx.SPARK, Rate = 50, Lifetime = NumberRange.new(0.9, 1.3), Speed = NumberRange.new(8, 12),
		Shape = Enum.ParticleEmitterShape.Disc, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0.1) }),
		Color = ColorSequence.new(cyan, magic), RotSpeed = NumberRange.new(-120, 120),
	}, swirlA)
	-- piedras flotantes que orbitan alrededor del arco
	local stones = {}
	for k = 1, 10 do
		local st = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
			Size = Vector3.new(1.6, 1.6, 1.6) * (0.7 + (k % 3) * 0.3), Color = if k % 3 == 0 then gold elseif k % 2 == 0 then magic else cyan,
			Material = Enum.Material.Neon,
		}, folder)
		table.insert(stones, { p = st, a = k / 10 * math.pi * 2, r = R + 7.5 + (k % 2) * 2, sp = 0.35 + (k % 4) * 0.05 })
	end
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		local cam = workspace.CurrentCamera.CFrame.Position
		if (cam - c).Magnitude > 260 then
			return
		end
		local pulse = 1 + math.sin(t * 2.4) * 0.04
		for _, rg in rings do
			rg.a.CFrame = CFrame.new(c + Vector3.new(0, 0, 1.6)) * CFrame.Angles(0, 0, t * rg.speed) * CFrame.Angles(math.rad(90), 0, 0)
			Fx.setRingRadius(rg.a, rg.base * pulse)
		end
		for _, s in stones do
			local a = s.a + t * s.sp
			s.p.CFrame = CFrame.new(c + Vector3.new(math.cos(a) * s.r, math.sin(a) * s.r * 0.85 + 2, math.sin(t + s.a) * 3)) * CFrame.Angles(t, t * 0.7, 0)
		end
	end)
end

-- Libros de hechizos del pasadizo: suben, bajan y giran un poco
local floating: { [Model]: CFrame } = {}
local function animateFloating()
	local t = os.clock()
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, m in CollectionService:GetTagged("Floating") do
		if m:IsA("Model") and m.PrimaryPart and (m.PrimaryPart.Position - eye).Magnitude < 200 then
			local base = floating[m]
			if not base then
				base = m:GetPivot()
				floating[m] = base
			end
			local phase = base.Position.Z * 0.13
			m:PivotTo(CFrame.new(0, math.sin(t * 1.4 + phase) * 1.1, 0) * (base :: CFrame) * CFrame.Angles(0, math.sin(t * 0.6 + phase) * 0.25, 0))
		end
	end
end

----------------------------------------------------------------------
-- Tiendas del pasillo y carteles de mejora de TU recinto (avisos para abrir su ventana)
----------------------------------------------------------------------
local function makePrompt(parent: Instance, action: string, object: string, fn: () -> (), dist: number?): ProximityPrompt
	local p = new("ProximityPrompt", {
		ActionText = action, ObjectText = object, KeyboardKeyCode = Enum.KeyCode.E, HoldDuration = 0,
		MaxActivationDistance = dist or 12, RequiresLineOfSight = false,
	}, parent)
	p.Triggered:Connect(fn)
	return p
end

local function setupStalls()
	local map = workspace:WaitForChild("Map")
	-- con streaming las tiendas llegan cuando te acercas: se preparan al aparecer
	local function add(st: Instance)
		local kind = st:GetAttribute("Stall")
		if not kind then
			return
		end
		task.spawn(function()
			local counter = st:WaitForChild("Counter", 60) :: BasePart?
			if counter and not counter:FindFirstChildOfClass("ProximityPrompt") then
				local action = if kind == "Sell" then "Vender" elseif kind == "Wand" then "Ver varitas" else "Girar"
				local object = if kind == "Sell" then "Tienda" elseif kind == "Wand" then "Varitas" else "Ruleta"
				makePrompt(counter, action, object, function()
					if onOpen then
						onOpen(if kind == "Sell" then "Sell" elseif kind == "Wand" then "Wands" else "Wheel")
					end
				end)
			end
		end)
	end
	map.ChildAdded:Connect(add)
	for _, st in map:GetChildren() do
		add(st)
	end
end

local signPrompts: { [Instance]: boolean } = {}
local function updateSigns()
	local plot = myPlot()
	if not plot then
		return
	end
	for _, m in plot:GetChildren() do
		if m:IsA("Model") and m:GetAttribute("Upgrade") then
			local board = m:FindFirstChild("Board")
			if board and not signPrompts[board] then
				signPrompts[board] = true
				local key = m:GetAttribute("Upgrade") :: string
				local names = { book = "Lectura", incubator = "Huevos", warmth = "Calor", pedestal = "Prado" }
				makePrompt(board, "Mejorar", names[key] or key, function()
					if onOpen then
						onOpen("Upgrade", key)
					end
				end, 6)
			end
		end
	end
	for b in signPrompts do
		if not b.Parent then
			signPrompts[b] = nil
		end
	end
end

----------------------------------------------------------------------
-- Colocar un huevo: lo llevas tú; un huevo fantasma sigue al ratón por tu recinto
----------------------------------------------------------------------
local placing: { [string]: any }? = nil

function World.isPlacing(): boolean
	return placing ~= nil
end

function World.cancelPlacing()
	if placing then
		placing.ghost:Destroy()
		placing.conn:Disconnect()
		placing.input:Disconnect()
		placing = nil
	end
end

function World.startPlacing(egg: { [string]: any })
	World.cancelPlacing()
	local plot = myPlot()
	if not plot then
		return
	end
	local EggModel = require(ReplicatedStorage.Shared.EggModel)
	local ghost = EggModel.build(egg.world, 1.2 * math.sqrt(Config.size(egg.size).scale or 1), egg.mut)
	for _, p in ghost:GetDescendants() do
		if p:IsA("BasePart") then
			p.Transparency = math.max(p.Transparency, 0.45)
			p.CanQuery = false
		end
	end
	ghost.Parent = workspace
	local ring = Fx.ring(ghost, CFrame.new(), 3, 0.5, Color3.fromHex("8cff5a"))
	local floor = plot.PrimaryPart :: BasePart
	local UIS = game:GetService("UserInputService")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { plot }
	local target: Vector3? = nil
	local function aim(screen: Vector2?)
		local cam = workspace.CurrentCamera
		local pos = screen or UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(pos.X, pos.Y)
		local hit = workspace:Raycast(ray.Origin, ray.Direction * 400, params)
		if hit then
			local lp = floor.CFrame:PointToObjectSpace(hit.Position)
			local ok = math.abs(lp.X) < floor.Size.X / 2 - 4 and math.abs(lp.Z) < floor.Size.Z / 2 - 4
			target = (floor.CFrame * CFrame.new(lp.X, 0.5, lp.Z)).Position
			ghost:PivotTo(CFrame.new(target :: Vector3))
			ring.CFrame = CFrame.new((target :: Vector3) + Vector3.new(0, 0.3, 0))
			Fx.setRingColor(ring, if ok then Color3.fromHex("8cff5a") else Color3.fromHex("ff4a5a"))
		end
	end
	local conn = RunService.RenderStepped:Connect(function()
		aim(nil)
	end)
	local input = UIS.InputBegan:Connect(function(io, processed)
		if io.KeyCode == Enum.KeyCode.Escape or io.UserInputType == Enum.UserInputType.MouseButton2 then
			World.cancelPlacing()
			return
		end
		if processed then
			return
		end
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			if io.UserInputType == Enum.UserInputType.Touch then
				aim(Vector2.new(io.Position.X, io.Position.Y))
			end
			if target then
				local res = Remotes.func("Place"):InvokeServer("egg", egg.uid, target)
				if res and res.ok then
					Sounds.play("egg", 0.8)
					if onToast then
						onToast("¡Huevo colocado! Empieza a incubarse", nil, "egg")
					end
					World.cancelPlacing()
				elseif res and res.msg and onToast then
					onToast(res.msg, Color3.fromHex("ff4a5a"))
				end
			end
		end
	end)
	placing = { ghost = ghost, conn = conn, input = input }
	if onToast then
		onToast("Toca el suelo de tu recinto para dejar el huevo (Esc para cancelar)")
	end
end

function World.init()
	task.spawn(setupStalls)
	task.spawn(setupPortalFx)
	task.spawn(function()
		local map = workspace:WaitForChild("Map")
		local plots = map:WaitForChild("Plots")
		for _, d in plots:GetDescendants() do
			track(d)
		end
		plots.DescendantAdded:Connect(track)
	end)
	local warned = {}
	local function safe(name: string, fn: (number) -> (), dt: number)
		local ok, err = pcall(fn, dt)
		if not ok and not warned[name] then
			warned[name] = true
			warn("[World] " .. name .. ": " .. tostring(err))
		end
	end
	RunService.RenderStepped:Connect(function(dt)
		safe("auras", updateAuras, dt)
		safe("eggs", updateEggs :: any, dt)
		safe("nook", updateNook :: any, dt)
		safe("signs", updateSigns :: any, dt)
		safe("creatures", updateCreatures, dt)
		safe("arches", animateArches, dt)
		safe("books", animateFloating :: any, dt)
	end)
	print("[World] listo")
end

return World
