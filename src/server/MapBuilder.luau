--!strict
-- Genera el mapa en tiempo de ejecución: una fila de torres cerradas, cada una con su portal.
-- Geometría provisional: se sustituirá por modelos de verdad.

local Lighting = game:GetService("Lighting")

local MapBuilder = {}

local map: Folder

local function block(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or map
	return p
end

local function billboard(parent: BasePart, text: string, offset: number, size: Vector2?)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset((size or Vector2.new(240, 60)).X, (size or Vector2.new(240, 60)).Y)
	bb.StudsOffset = Vector3.new(0, offset, 0)
	bb.MaxDistance = 180
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
end

local PLOT_COUNT = 8
local PLOT_W, PLOT_D = 64, 84
local GAP = 16

local function buildGround()
	local width = PLOT_COUNT * (PLOT_W + GAP) + 40
	block("Ground", Vector3.new(width, 4, PLOT_D + 60), CFrame.new(0, -2, 0), Color3.fromRGB(70, 130, 90), Enum.Material.Grass)
	-- Muro del fondo (detrás de los portales) y muro trasero: el mapa está cerrado
	block("BackWall", Vector3.new(width, 40, 4), CFrame.new(0, 20, -PLOT_D / 2 - 14), Color3.fromRGB(60, 50, 90), Enum.Material.Slate)
	block("RearWall", Vector3.new(width, 20, 4), CFrame.new(0, 10, PLOT_D / 2 + 14), Color3.fromRGB(60, 50, 90), Enum.Material.Slate)
	block("SideWallL", Vector3.new(4, 40, PLOT_D + 60), CFrame.new(-width / 2, 20, 0), Color3.fromRGB(60, 50, 90), Enum.Material.Slate)
	block("SideWallR", Vector3.new(4, 40, PLOT_D + 60), CFrame.new(width / 2, 20, 0), Color3.fromRGB(60, 50, 90), Enum.Material.Slate)
end

-- Portal de la torre: aro de neón + membrana. Lo que se ve al entrar en el juego.
local function buildPortal(m: Model, cf: CFrame)
	local center = cf * CFrame.new(0, 13, -PLOT_D / 2 + 6)
	local folder = Instance.new("Model")
	folder.Name = "Portal"
	local radius = 10
	local segments = 20
	for i = 1, segments do
		local a = i / segments * math.pi * 2
		local p = block("Ring", Vector3.new(3.4, 3.4, 2), center * CFrame.new(math.cos(a) * radius, math.sin(a) * radius, 0) * CFrame.Angles(0, 0, a), Color3.fromRGB(180, 80, 255), Enum.Material.Neon, folder)
		p.CanCollide = false
	end
	local membrane = block("Membrane", Vector3.new(0.6, radius * 2, radius * 2), center * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(120, 40, 220), Enum.Material.Neon, folder)
	membrane.Shape = Enum.PartType.Cylinder
	membrane.Transparency = 0.35
	membrane.CanCollide = false
	local swirl = Instance.new("ParticleEmitter")
	swirl.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	swirl.Color = ColorSequence.new(Color3.fromRGB(255, 160, 255), Color3.fromRGB(120, 220, 255))
	swirl.Rate = 25
	swirl.Lifetime = NumberRange.new(1, 2)
	swirl.Speed = NumberRange.new(2, 4)
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.Size = NumberSequence.new(1.2, 0)
	swirl.LightEmission = 1
	swirl.Parent = membrane
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(190, 110, 255)
	light.Range = 30
	light.Brightness = 3
	light.Parent = membrane
	local base = block("Base", Vector3.new(26, 2, 8), center * CFrame.new(0, -radius - 2, 0), Color3.fromRGB(70, 60, 100), Enum.Material.Slate, folder)
	local _ = base
	billboard(membrane, "🔮 PORTAL", radius + 4, Vector2.new(240, 60))
	folder.PrimaryPart = membrane
	folder.Parent = m
end

-- Torres de los jugadores, en fila. Cada una: entrada (spawn) -> pedestales -> portal.
local function buildPlots(): { Model }
	local plots = {}
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = map
	for i = 1, PLOT_COUNT do
		local x = (i - (PLOT_COUNT + 1) / 2) * (PLOT_W + GAP)
		local cf = CFrame.new(x, 0.5, 0)
		local m = Instance.new("Model")
		m.Name = "Plot" .. i
		local floor = block("Floor", Vector3.new(PLOT_W, 1, PLOT_D), cf, Color3.fromRGB(70, 60, 110), Enum.Material.Pebble, m)
		block("Path", Vector3.new(12, 0.2, PLOT_D), cf * CFrame.new(0, 0.6, 0), Color3.fromRGB(150, 120, 220), Enum.Material.SmoothPlastic, m)
		-- Setos laterales: cada uno en su torre, solo se puede ir hacia delante
		for _, side in { -1, 1 } do
			block("Hedge", Vector3.new(3, 6, PLOT_D), cf * CFrame.new(side * (PLOT_W / 2 + 1.5), 3, 0), Color3.fromRGB(40, 110, 60), Enum.Material.Grass, m)
		end

		local signPart = block("Sign", Vector3.new(24, 6, 1), cf * CFrame.new(0, 9, PLOT_D / 2 - 2), Color3.fromRGB(20, 30, 50), Enum.Material.SmoothPlastic, m)
		signPart.CanCollide = false
		local gui = Instance.new("SurfaceGui")
		gui.Name = "OwnerGui"
		gui.Face = Enum.NormalId.Back
		gui.PixelsPerStud = 30
		gui.Parent = signPart
		local label = Instance.new("TextLabel")
		label.Name = "Owner"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "Torre libre"
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Parent = gui

		local spawnPoint = Instance.new("Part")
		spawnPoint.Name = "SpawnPoint"
		spawnPoint.Anchored = true
		spawnPoint.CanCollide = false
		spawnPoint.Transparency = 1
		spawnPoint.Size = Vector3.new(4, 1, 4)
		-- Mira hacia el portal (-Z)
		spawnPoint.CFrame = cf * CFrame.new(0, 4, PLOT_D / 2 - 8)
		spawnPoint.Parent = m

		buildPortal(m, cf)

		local display = Instance.new("Folder")
		display.Name = "Display"
		display.Parent = m

		m.PrimaryPart = floor
		m.Parent = folder
		table.insert(plots, m)
	end
	return plots
end

local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 160)
	if not Lighting:FindFirstChild("Bloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 1.2
		bloom.Parent = Lighting
	end
end

export type Built = { plots: { Model } }

function MapBuilder.build(): Built
	local old = workspace:FindFirstChild("Baseplate")
	if old then
		old:Destroy()
	end
	for _, s in workspace:GetChildren() do
		if s:IsA("SpawnLocation") then
			s:Destroy()
		end
	end

	map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	buildGround()
	local plots = buildPlots()

	-- Spawn por defecto (el servidor mueve a cada jugador a su torre)
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.Position = Vector3.new(0, 0.5, PLOT_D / 2 + 4)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	setupLighting()
	return { plots = plots }
end

return MapBuilder
