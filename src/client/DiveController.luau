--!strict
-- Caída lenta dentro del abismo, captura por contacto, animación de criaturas
-- y atmósfera que se oscurece con la profundidad.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local DiveController = {}

local player = Players.LocalPlayer
local A = Config.Abyss

local requested: { [Model]: boolean } = {}
local basePivots: { [Model]: CFrame } = {}

local surfaceFog = { FogEnd = Lighting.FogEnd, FogColor = Lighting.FogColor }
local cc: ColorCorrectionEffect

local function rootPart(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function humanoid(): Humanoid?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

local function inShaft(pos: Vector3): boolean
	return math.abs(pos.X) < A.halfWidth and math.abs(pos.Z) < A.halfWidth and pos.Y < -2
end

local function setHidden(model: Model, hidden: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("ParticleEmitter") or d:IsA("PointLight") then
			(d :: any).Enabled = not hidden
		end
	end
end

-- Caída lenta: limita la velocidad vertical dentro del pozo
local function physicsStep()
	local root = rootPart()
	local hum = humanoid()
	if not root or not hum or hum.SeatPart then
		return
	end
	if inShaft(root.Position) then
		local v = root.AssemblyLinearVelocity
		if v.Y < -A.fallSpeed then
			root.AssemblyLinearVelocity = Vector3.new(v.X, -A.fallSpeed, v.Z)
		end
	end
end

local captureAccum = 0
local function captureStep(dt: number)
	captureAccum += dt
	if captureAccum < 0.08 then
		return
	end
	captureAccum = 0
	if not player:GetAttribute("Diving") then
		return
	end
	local root = rootPart()
	local folder = workspace:FindFirstChild("AbyssCreatures")
	if not root or not folder then
		return
	end
	local pos = root.Position
	for _, model in folder:GetChildren() do
		if model:IsA("Model") and not requested[model] then
			local base = basePivots[model] or model:GetPivot()
			if (base.Position - pos).Magnitude < A.captureRadius then
				requested[model] = true
				setHidden(model, true)
				Remotes.event("Capture"):FireServer(model:GetAttribute("SpawnId"))
				-- Si el servidor la rechaza, vuelve a mostrarse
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

-- Animación de flotar y girar (solo local)
local function animateStep()
	local t = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero

	local folder = workspace:FindFirstChild("AbyssCreatures")
	if folder then
		for _, model in folder:GetChildren() do
			if model:IsA("Model") then
				local base = basePivots[model]
				if not base then
					base = model:GetPivot()
					basePivots[model] = base
					model.Destroying:Once(function()
						basePivots[model] = nil
						requested[model] = nil
					end)
				end
				if (base.Position - camPos).Magnitude < 180 then
					local seed = (model:GetAttribute("SpawnId") :: number? or 0) * 1.7
					model:PivotTo(base * CFrame.new(0, math.sin(t * 1.6 + seed) * 0.8, 0) * CFrame.Angles(0, t * 0.6 + seed, 0))
				end
			end
		end
	end

	local plots = workspace:FindFirstChild("Map") and (workspace :: any).Map:FindFirstChild("Plots")
	if plots then
		for _, plot in plots:GetChildren() do
			local display = plot:FindFirstChild("Display")
			if display then
				for _, model in display:GetChildren() do
					if model:IsA("Model") then
						local base = basePivots[model]
						if not base then
							base = model:GetPivot()
							basePivots[model] = base
							model.Destroying:Once(function()
								basePivots[model] = nil
							end)
						end
						if (base.Position - camPos).Magnitude < 200 then
							model:PivotTo(base * CFrame.new(0, math.sin(t * 2) * 0.5, 0) * CFrame.Angles(0, t * 0.8, 0))
						end
					end
				end
			end
		end
	end
end

-- Atmósfera según profundidad
local function atmosphereStep()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local p = cam.CFrame.Position
	local depth = -p.Y
	if inShaft(p) and depth > 2 then
		local zi = Config.zoneForDepth(depth) or #Config.Zones
		local zone = Config.Zones[zi]
		local k = math.clamp(depth / A.depth, 0, 1)
		Lighting.FogColor = zone.color:Lerp(Color3.new(0, 0, 0), 0.4 + k * 0.4)
		Lighting.FogEnd = 420 - k * 300
		Lighting.FogStart = 0
		cc.TintColor = Color3.new(1, 1, 1):Lerp(zone.color, 0.35)
		cc.Brightness = -k * 0.15
		cc.Saturation = 0.15
	else
		Lighting.FogColor = surfaceFog.FogColor
		Lighting.FogEnd = surfaceFog.FogEnd
		cc.TintColor = Color3.new(1, 1, 1)
		cc.Brightness = 0
		cc.Saturation = 0.1
	end
end

function DiveController.depth(): number?
	local root = rootPart()
	if root and inShaft(root.Position) then
		return -root.Position.Y
	end
	return nil
end

function DiveController.init()
	cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "DepthTint"
	cc.Parent = Lighting

	RunService.Stepped:Connect(physicsStep)
	RunService.Heartbeat:Connect(captureStep)
	RunService.RenderStepped:Connect(animateStep)
	RunService.RenderStepped:Connect(atmosphereStep)
end

return DiveController
