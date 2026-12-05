--!strict
-- Lo que pasa en el mundo, en el cliente:
--   · Aura de mago (círculos de runas) alrededor de quien lee el Grimorio.
--   · Prompts del Grimorio y de tus incubadoras, y cuenta atrás de los huevos.
--   · Animación (Idle) de las criaturas voxel de los pedestales.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local ModelAnimator = require(ReplicatedStorage.Shared.ModelAnimator)
local Reveal = require(script.Parent.Reveal)

local World = {}

local player = Players.LocalPlayer
local AURA = Color3.fromHex("ff9a1f")
local AURA_HOT = Color3.fromHex("ffe600")
local MONT = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)

local onToast: ((string, Color3?) -> ())? = nil
function World.setToast(fn: (string, Color3?) -> ())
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

local function glowPart(parent: Instance, size: Vector3, color: Color3): Part
	return new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = color, Size = size,
	}, parent)
end

----------------------------------------------------------------------
-- Aura de mago (tipo mandala de runas): 3 anillos que giran
----------------------------------------------------------------------
type Ring = { parts: { BasePart }, radius: number, speed: number, offset: CFrame, phase: number }
type Aura = { folder: Folder, rings: { Ring }, pulse: number }
local auras: { [Player]: Aura } = {}

local function makeRing(folder: Folder, n: number, radius: number, seg: Vector3, color: Color3, speed: number, offset: CFrame): Ring
	local parts = {}
	for _ = 1, n do
		table.insert(parts, glowPart(folder, seg, color))
	end
	return { parts = parts, radius = radius, speed = speed, offset = offset, phase = 0 }
end

local function buildAura(p: Player): Aura
	local folder = new("Folder", { Name = "Aura_" .. p.Name }, workspace)
	local rings = {
		-- círculo grande en el suelo
		makeRing(folder, 36, 6.5, Vector3.new(1.1, 0.15, 0.35), AURA, 0.6, CFrame.new(0, -2.9, 0)),
		makeRing(folder, 24, 4.6, Vector3.new(0.9, 0.15, 0.3), AURA_HOT, -0.9, CFrame.new(0, -2.85, 0)),
		-- círculo vertical delante de las manos
		makeRing(folder, 20, 2.2, Vector3.new(0.6, 0.12, 0.25), AURA, 1.8, CFrame.new(0, 0.2, -2.4) * CFrame.Angles(math.rad(90), 0, 0)),
	}
	-- chispas
	local holder = glowPart(folder, Vector3.one * 0.2, AURA)
	holder.Transparency = 1
	holder.Name = "Sparks"
	local att = new("Attachment", {}, holder)
	new("ParticleEmitter", {
		Rate = 18, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(2, 4),
		SpreadAngle = Vector2.new(180, 30), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(AURA_HOT, AURA), Acceleration = Vector3.new(0, 6, 0),
	}, att)
	new("PointLight", { Color = AURA, Range = 16, Brightness = 2 }, holder)
	return { folder = folder, rings = rings, pulse = 0 }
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
			a.pulse = math.max(0, a.pulse - dt * 3)
			local base = CFrame.new(root.Position) * CFrame.Angles(0, select(2, root.CFrame:ToEulerAnglesYXZ()), 0)
			for _, ring in a.rings do
				ring.phase += dt * ring.speed
				local n = #ring.parts
				local r = ring.radius * (1 + a.pulse * 0.25)
				for k, part in ring.parts do
					local ang = ring.phase + k / n * math.pi * 2
					part.CFrame = base * ring.offset * CFrame.Angles(0, -ang, 0) * CFrame.new(r, 0, 0) * CFrame.Angles(0, math.pi / 2, 0)
					part.Color = AURA:Lerp(AURA_HOT, a.pulse)
				end
			end
			(a.folder:FindFirstChild("Sparks") :: BasePart).CFrame = base * CFrame.new(0, -2, 0)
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
-- Grimorio
----------------------------------------------------------------------
local bookPrompt: ProximityPrompt? = nil

function World.startReading()
	local res = Remotes.func("Read"):InvokeServer(true)
	if res and not res.ok and res.msg and onToast then
		onToast(res.msg)
	end
end

function World.stopReading()
	Remotes.func("Read"):InvokeServer(false)
end

local function setupBook()
	local map = workspace:WaitForChild("Map")
	local lib = map:WaitForChild("Library")
	local book = lib:WaitForChild("Book") :: Model
	local pages = book:WaitForChild("Pages") :: BasePart
	bookPrompt = new("ProximityPrompt", {
		ActionText = "Leer",
		ObjectText = "Grimorio",
		KeyboardKeyCode = Enum.KeyCode.E,
		HoldDuration = 0,
		MaxActivationDistance = 16,
		RequiresLineOfSight = false,
	}, pages)
	;(bookPrompt :: ProximityPrompt).Triggered:Connect(World.startReading)
	-- el libro flota y gira un poco
	local base = book:GetPivot()
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		book:PivotTo(base * CFrame.new(0, math.sin(t * 1.5) * 0.3, 0) * CFrame.Angles(0, math.sin(t * 0.7) * 0.15, 0))
		if bookPrompt then
			bookPrompt.Enabled = player:GetAttribute("Reading") ~= true
		end
	end)
end

----------------------------------------------------------------------
-- Incubadoras propias: cuenta atrás y abrir huevo
----------------------------------------------------------------------
local hatching = false

local function myPlot(): Model?
	local idx = player:GetAttribute("PlotIndex")
	local map = workspace:FindFirstChild("Map")
	return map and idx and (map :: any).Plots:FindFirstChild("Plot" .. tostring(idx))
end

function World.myPlot(): Model?
	return myPlot()
end

local function hatch(inc: Model)
	local uid = inc:GetAttribute("EggUid")
	if hatching or not uid then
		return
	end
	hatching = true
	local res = Remotes.func("Hatch"):InvokeServer(uid)
	if res and res.ok then
		Reveal.egg(res.id, res.shiny, res.world, res.odds)
		if res.stored == false and onToast then
			onToast("Inventario lleno: vendida automáticamente")
		end
	elseif res and res.msg and onToast then
		onToast(res.msg)
	end
	hatching = false
end

-- Billboard y prompt de cada incubadora de tu recinto
local incUI: { [Model]: { bb: BillboardGui, label: TextLabel, prompt: ProximityPrompt } } = {}

local function ensureIncUI(inc: Model)
	if incUI[inc] then
		return incUI[inc]
	end
	local pad = inc.PrimaryPart :: BasePart
	local bb = new("BillboardGui", {
		Size = UDim2.fromOffset(160, 44),
		StudsOffsetWorldSpace = Vector3.new(0, 9, 0),
		AlwaysOnTop = true,
		MaxDistance = 80,
		LightInfluence = 0,
	}, pad)
	local label = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextScaled = true,
		FontFace = MONT, TextColor3 = Color3.new(1, 1, 1), Text = "",
	}, bb)
	new("UIStroke", { Thickness = 3.7, LineJoinMode = Enum.LineJoinMode.Bevel }, label)
	local prompt = new("ProximityPrompt", {
		ActionText = "Abrir huevo",
		ObjectText = "Incubadora",
		KeyboardKeyCode = Enum.KeyCode.E,
		HoldDuration = 0.4,
		MaxActivationDistance = 10,
		RequiresLineOfSight = false,
		Enabled = false,
	}, pad)
	prompt.Triggered:Connect(function()
		hatch(inc)
	end)
	incUI[inc] = { bb = bb, label = label, prompt = prompt }
	return incUI[inc]
end

-- Devuelve el huevo listo más cercano (para la guía) y cuántos hay
function World.readyEggs(): (number, BasePart?)
	local plot = myPlot()
	if not plot then
		return 0, nil
	end
	local n, first = 0, nil
	local now = workspace:GetServerTimeNow()
	for _, inc in (plot :: any).Incubators:GetChildren() do
		local readyAt = inc:GetAttribute("ReadyAt")
		if readyAt and now >= readyAt then
			n += 1
			first = first or inc.PrimaryPart
		end
	end
	return n, first
end

local function updateIncubators()
	local plot = myPlot()
	if not plot then
		return
	end
	local now = workspace:GetServerTimeNow()
	for _, inc in (plot :: any).Incubators:GetChildren() do
		local ui = ensureIncUI(inc)
		local readyAt = inc:GetAttribute("ReadyAt") :: number?
		if readyAt then
			local left = readyAt - now
			local egg = inc:FindFirstChild("Egg") :: Model?
			if left <= 0 then
				ui.label.Text = "¡LISTO!"
				ui.label.TextColor3 = Color3.fromHex("8cff00")
				ui.prompt.Enabled = true
				-- el huevo listo se mueve: quiere salir
				if egg and egg.PrimaryPart then
					local base = egg:GetAttribute("BaseCF") :: CFrame?
					if not base then
						base = egg:GetPivot()
						egg:SetAttribute("BaseCF", base)
					end
					local t = os.clock()
					egg:PivotTo((base :: CFrame) * CFrame.Angles(0, 0, math.sin(t * 14) * 0.12 * math.max(0, math.sin(t * 2))))
				end
			else
				ui.label.Text = "🥚 " .. Config.formatTime(left)
				ui.label.TextColor3 = Color3.new(1, 1, 1)
				ui.prompt.Enabled = false
			end
			ui.bb.Enabled = true
		else
			ui.bb.Enabled = false
			ui.prompt.Enabled = false
		end
	end
end

----------------------------------------------------------------------
-- Criaturas de los pedestales: animación Idle (solo las cercanas)
----------------------------------------------------------------------
local animators: { [Model]: any } = {}

local function updateCreatures(dt: number)
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	local cam = workspace.CurrentCamera.CFrame.Position
	for model, anim in animators do
		if not model.Parent then
			animators[model] = nil
		elseif (model:GetPivot().Position - cam).Magnitude < 160 then
			anim:Step(dt)
		end
	end
end

local function track(model: Instance)
	if not model:IsA("Model") or not model:GetAttribute("CreatureId") or animators[model] then
		return
	end
	task.defer(function()
		local ok, anim = pcall(function()
			local id = model:GetAttribute("CreatureId") :: string
			local a = ModelAnimator.new(model, CreatureModel.data(id), CreatureModel.clips(id))
			a:Play("Idle", true, 0)
			a.Time = math.random() * 3
			return a
		end)
		if ok then
			animators[model :: Model] = anim
		end
	end)
end

function World.init()
	task.spawn(setupBook)
	local map = workspace:WaitForChild("Map")
	local plots = map:WaitForChild("Plots")
	for _, d in plots:GetDescendants() do
		track(d)
	end
	plots.DescendantAdded:Connect(track)
	RunService.RenderStepped:Connect(function(dt)
		updateAuras(dt)
		updateIncubators()
		updateCreatures(dt)
	end)
end

return World
