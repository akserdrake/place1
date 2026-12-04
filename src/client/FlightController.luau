--!strict
-- Lanzamiento y vuelo en el cliente: carga del cañón (mantener pulsado), dirección
-- lateral, anillos de impulso, nubes rebote, obstáculos, capturas y atmósfera.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local FlightController = {}

local player = Players.LocalPlayer
local L = Config.Launch
local FONT = Enum.Font.FredokaOne
local NORMAL_GRAVITY = 196.2

local flying = false
local combo = 0
local fallingSince: number? = nil
local hazardCooldown = 0
local usedRings: { [number]: boolean } = {}
local requested: { [Model]: boolean } = {}
local basePivots: { [Model]: CFrame } = {}

local gui: ScreenGui
local launchFrame: Frame
local chargeFill: Frame
local holdButton: TextButton
local energyButton: TextButton
local feedback: TextLabel
local charging = false
local chargeStart = 0
local useEnergy = false
local cc: ColorCorrectionEffect

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function rootPart(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoid(): Humanoid?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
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

local function sound(pitch: number, volume: number?)
	local s = new("Sound", { SoundId = "rbxasset://sounds/electronicpingshort.wav", PlaybackSpeed = pitch, Volume = volume or 0.5 }, SoundService)
	s:Play()
	task.delay(3, function()
		s:Destroy()
	end)
end

local feedbackToken = 0
local function say(text: string, color: Color3, size: number?)
	feedbackToken += 1
	local token = feedbackToken
	feedback.Text = text
	feedback.TextColor3 = color
	feedback.Visible = true
	feedback.TextTransparency = 0
	local scale = feedback:FindFirstChildOfClass("UIScale") :: UIScale
	scale.Scale = (size or 1) * 1.5
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = size or 1 }):Play()
	task.delay(1.1, function()
		if feedbackToken == token then
			TweenService:Create(feedback, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		end
	end)
end

local function fovKick(to: number, back: number)
	local cam = workspace.CurrentCamera
	TweenService:Create(cam, TweenInfo.new(0.15), { FieldOfView = to }):Play()
	task.delay(0.2, function()
		TweenService:Create(cam, TweenInfo.new(back), { FieldOfView = 70 }):Play()
	end)
end

local function shake(intensity: number, duration: number)
	local start = os.clock()
	local name = "LaunchShake" .. tostring(start)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 1, function()
		local k = 1 - (os.clock() - start) / duration
		if k <= 0 then
			RunService:UnbindFromRenderStep(name)
			return
		end
		local cam = workspace.CurrentCamera
		local i = intensity * k
		cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * i, (math.random() - 0.5) * i, 0)
	end)
end

local function heightOf(pos: Vector3): number
	return pos.Y - L.padPosition.Y
end

local function onPad(): boolean
	local root = rootPart()
	if not root or flying then
		return false
	end
	local o = root.Position - L.padPosition
	return Vector2.new(o.X, o.Z).Magnitude < L.padRadius + 2 and o.Y < 8
end

----------------------------------------------------------------------
-- Vuelo
----------------------------------------------------------------------
local function stopFlight()
	flying = false
	fallingSince = nil
	workspace.Gravity = NORMAL_GRAVITY
end

local function startFlight(vy: number, boosted: boolean, perfect: boolean)
	local root = rootPart()
	local hum = humanoid()
	if not root or not hum then
		return
	end
	flying = true
	combo = 0
	usedRings = {}
	fallingSince = nil
	workspace.Gravity = L.gravity
	hum:ChangeState(Enum.HumanoidStateType.Freefall)
	root.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
	task.defer(function()
		root.AssemblyLinearVelocity = Vector3.new(0, vy, 0)
	end)

	shake(if boosted then 2 else 1.2, 0.6)
	fovKick(if boosted then 100 else 90, 1.2)
	sound(0.6, 0.8)
	if perfect then
		say("¡PERFECTO!", Color3.fromRGB(255, 230, 80), 1.2)
	elseif boosted then
		say("⚡ ¡POTENCIADO!", Color3.fromRGB(120, 220, 255), 1.1)
	end
end

local function endFlightLocal()
	if not flying then
		return
	end
	stopFlight()
	Remotes.event("EndFlight"):FireServer()
end

local function flightStep(dt: number)
	if not flying then
		return
	end
	local root = rootPart()
	local hum = humanoid()
	if not root or not hum then
		stopFlight()
		return
	end
	local pos = root.Position
	local v = root.AssemblyLinearVelocity
	local vy = v.Y
	local h = heightOf(pos)

	-- Dirección lateral
	local move = hum.MoveDirection
	local horiz = Vector3.new(v.X, 0, v.Z):Lerp(Vector3.new(move.X, 0, move.Z) * L.steerSpeed, math.min(dt * 6, 1))
	local flat = Vector3.new(pos.X - L.padPosition.X, 0, pos.Z - L.padPosition.Z)
	if flat.Magnitude > L.columnRadius then
		horiz += -flat.Unit * 30
	end

	local now = os.clock()
	local sky = workspace:FindFirstChild("Sky")

	-- Anillos
	if sky then
		for _, ring in (sky :: any).Rings:GetChildren() do
			local id = ring:GetAttribute("RingId")
			if id and not usedRings[id] then
				local rp = ring.Position
				local radius = (ring:GetAttribute("Radius") :: number?) or 10
				if math.abs(pos.Y - rp.Y) < 5 and Vector2.new(pos.X - rp.X, pos.Z - rp.Z).Magnitude < radius + 1 then
					usedRings[id] = true
					combo += 1
					Remotes.event("Ring"):FireServer(id)
					if ring:GetAttribute("Golden") then
						local li = (Config.layerForHeight(h) or 1) + 1
						local target = if Config.Layers[li] then Config.Layers[li].bottom + 80 else h + 300
						vy = math.max(vy, math.sqrt(2 * L.gravity * math.max(target - h, 50)))
						say("✨ ¡ANILLO DORADO!", Color3.fromRGB(255, 215, 60), 1.3)
						shake(1.5, 0.5)
						fovKick(105, 1.5)
						sound(1.4, 0.8)
					else
						vy = math.max(vy, 0) + L.ringBoost + combo * L.comboBoost
						say("COMBO ×" .. combo, Color3.fromRGB(120, 240, 255), 0.8 + math.min(combo, 10) * 0.05)
						fovKick(82, 0.6)
						sound(1 + math.min(combo, 12) * 0.08, 0.5)
					end
					ring.LocalTransparencyModifier = 0.8
					fallingSince = nil
				end
			end
		end

		-- Nubes rebote
		if vy < 0 then
			for _, cloud in (sky :: any).Clouds:GetChildren() do
				local cp = cloud.Position
				local dy = pos.Y - (cp.Y + 2)
				if dy > -1 and dy < 4 and math.abs(pos.X - cp.X) < 12 and math.abs(pos.Z - cp.Z) < 12 then
					vy = L.cloudBounce
					fallingSince = nil
					say("¡REBOTE!", Color3.new(1, 1, 1), 0.9)
					sound(1.2, 0.4)
					break
				end
			end
		end

		-- Obstáculos
		if now > hazardCooldown then
			for _, hz in (sky :: any).Hazards:GetChildren() do
				if (hz.Position - pos).Magnitude < 6.5 then
					hazardCooldown = now + 1
					vy = math.min(vy, L.hazardSlow)
					combo = 0
					say("¡AY! Combo perdido", Color3.fromRGB(255, 90, 90), 1)
					shake(2, 0.4)
					sound(0.5, 0.7)
					break
				end
			end
		end
	end

	root.AssemblyLinearVelocity = Vector3.new(horiz.X, vy, horiz.Z)

	-- Si caes mucho rato sin rebotar, termina el vuelo
	if vy < -2 then
		fallingSince = fallingSince or now
		if now - (fallingSince :: number) > L.fallGrace then
			endFlightLocal()
		end
	else
		fallingSince = nil
	end
end

----------------------------------------------------------------------
-- Capturas y animación de criaturas
----------------------------------------------------------------------
local function setHidden(model: Model, hidden: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			(d :: any).Enabled = not hidden
		end
	end
end

local captureAccum = 0
local function captureStep(dt: number)
	captureAccum += dt
	if captureAccum < 0.05 or not flying then
		return
	end
	captureAccum = 0
	local root = rootPart()
	local sky = workspace:FindFirstChild("Sky")
	if not root or not sky then
		return
	end
	local pos = root.Position
	for _, model in (sky :: any).Creatures:GetChildren() do
		if not requested[model] then
			local base = basePivots[model] or model:GetPivot()
			if (base.Position - pos).Magnitude < L.captureRadius then
				requested[model] = true
				setHidden(model, true)
				Remotes.event("Capture"):FireServer(model:GetAttribute("SpawnId"))
				task.delay(1.5, function()
					if model.Parent then
						requested[model] = nil
						setHidden(model, false)
					end
				end)
			end
		end
	end
end

local function track(model: Model): CFrame
	local base = basePivots[model]
	if not base then
		base = model:GetPivot()
		basePivots[model] = base
		model.Destroying:Once(function()
			basePivots[model] = nil
			requested[model] = nil
		end)
	end
	return base
end

local function animateStep()
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local sky = workspace:FindFirstChild("Sky")
	if sky then
		for _, model in (sky :: any).Creatures:GetChildren() do
			local base = track(model)
			if (base.Position - camPos).Magnitude < 260 then
				local seed = ((model:GetAttribute("SpawnId") :: number?) or 0) * 1.7
				model:PivotTo(base * CFrame.new(0, math.sin(t * 1.6 + seed) * 1.2, 0) * CFrame.Angles(0, t * 0.6 + seed, 0))
			end
		end
	end
	local map = workspace:FindFirstChild("Map")
	local plots = map and map:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			local display = plot:FindFirstChild("Display")
			if display then
				for _, model in display:GetChildren() do
					if model:IsA("Model") then
						local base = track(model)
						if (base.Position - camPos).Magnitude < 200 then
							model:PivotTo(base * CFrame.new(0, math.sin(t * 2) * 0.5, 0) * CFrame.Angles(0, t * 0.8, 0))
						end
					end
				end
			end
		end
	end
end

-- Atmósfera: el cielo se oscurece hasta la noche estrellada al subir
local function atmosphereStep()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local h = heightOf(cam.CFrame.Position)
	local li = Config.layerForHeight(h)
	local spaceStart = Config.Layers[4].bottom
	local spaceEnd = Config.Layers[5].bottom + 150
	local k = math.clamp((h - spaceStart) / (spaceEnd - spaceStart), 0, 1)
	Lighting.ClockTime = 14 - k * 13.5
	if li then
		cc.TintColor = Color3.new(1, 1, 1):Lerp(Config.Layers[li].color, 0.12)
	else
		cc.TintColor = Color3.new(1, 1, 1)
	end
end

----------------------------------------------------------------------
-- Interfaz del cañón
----------------------------------------------------------------------
local function chargeValue(): number
	local phase = (os.clock() - chargeStart) / 0.75
	return 1 - math.abs((phase % 2) - 1)
end

local function release()
	if not charging then
		return
	end
	charging = false
	local power = chargeValue()
	local result = Remotes.func("Launch"):InvokeServer(power, useEnergy)
	if result and result.ok then
		if result.boosted then
			useEnergy = false
		end
		startFlight(result.vy, result.boosted, result.perfect)
	elseif result and result.msg then
		say(result.msg, Color3.fromRGB(255, 150, 150), 0.8)
	end
end

local function buildGui()
	gui = new("ScreenGui", { Name = "Flight", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 20 }, player:WaitForChild("PlayerGui"))

	feedback = new("TextLabel", {
		Size = UDim2.fromOffset(600, 70),
		Position = UDim2.fromScale(0.5, 0.3),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = FONT,
		Text = "",
		Visible = false,
	}, gui)
	new("UIStroke", { Thickness = 4 }, feedback)
	new("UIScale", {}, feedback)

	launchFrame = new("Frame", {
		Size = UDim2.fromOffset(360, 150),
		Position = UDim2.new(0.5, 0, 1, -128),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, gui)
	local barBg = new("Frame", {
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundColor3 = Color3.fromRGB(20, 25, 40),
	}, launchFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, barBg)
	new("UIStroke", { Color = Color3.new(1, 1, 1), Thickness = 2 }, barBg)
	-- Zona "perfecto"
	new("Frame", {
		Size = UDim2.new(0.05, 0, 1, 0),
		Position = UDim2.fromScale(0.95, 0),
		BackgroundColor3 = Color3.fromRGB(255, 220, 60),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
	}, barBg)
	chargeFill = new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(255, 120, 40),
		BorderSizePixel = 0,
	}, barBg)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, chargeFill)

	holdButton = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 70),
		Position = UDim2.fromOffset(0, 34),
		BackgroundColor3 = Color3.fromRGB(255, 100, 40),
		Text = "🚀 MANTÉN PARA LANZAR",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
	}, launchFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, holdButton)
	new("UIStroke", { Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, holdButton)

	energyButton = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 112),
		BackgroundColor3 = Color3.fromRGB(40, 60, 100),
		Text = "",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
	}, launchFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, energyButton)

	holdButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if onPad() and not charging then
				charging = true
				chargeStart = os.clock()
			end
		end
	end)
	holdButton.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			release()
		end
	end)
	-- En PC también se puede cargar con la tecla F
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.F and onPad() and not charging then
			charging = true
			chargeStart = os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.F then
			release()
		end
	end)
	energyButton.MouseButton1Click:Connect(function()
		local e = (player:GetAttribute("Energy") :: number?) or 0
		if e >= 1 then
			useEnergy = not useEnergy
		end
	end)

	RunService.RenderStepped:Connect(function()
		local show = onPad()
		launchFrame.Visible = show
		if not show then
			charging = false
			return
		end
		local p = if charging then chargeValue() else 0
		chargeFill.Size = UDim2.fromScale(p, 1)
		chargeFill.BackgroundColor3 = if p >= 0.95 then Color3.fromRGB(255, 230, 60) else Color3.fromRGB(255, 120, 40)
		holdButton.Text = if charging then "¡SUELTA!" else "🚀 MANTÉN PARA LANZAR (F)"
		local e = (player:GetAttribute("Energy") :: number?) or 0
		if e < 1 then
			useEnergy = false
		end
		energyButton.Text = string.format("⚡ Potenciado: %s  (energía %d)", if useEnergy then "SÍ" else "NO", e)
		energyButton.BackgroundColor3 = if useEnergy then Color3.fromRGB(40, 160, 255) elseif e >= 1 then Color3.fromRGB(40, 60, 100) else Color3.fromRGB(50, 50, 60)
	end)
end

function FlightController.isFlying(): boolean
	return flying
end

function FlightController.combo(): number
	return combo
end

function FlightController.height(): number?
	local root = rootPart()
	return root and heightOf(root.Position) or nil
end

function FlightController.init()
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SkyTint"
	cc.Parent = Lighting
	buildGui()

	RunService.Stepped:Connect(function(_, dt)
		flightStep(dt)
	end)
	RunService.Heartbeat:Connect(captureStep)
	RunService.RenderStepped:Connect(animateStep)
	RunService.RenderStepped:Connect(atmosphereStep)

	-- El servidor terminó el vuelo (aterrizaje, tiempo máximo, etc.)
	player:GetAttributeChangedSignal("Flying"):Connect(function()
		if not player:GetAttribute("Flying") and flying then
			stopFlight()
		end
	end)
	player.CharacterAdded:Connect(function()
		stopFlight()
	end)
end

return FlightController
