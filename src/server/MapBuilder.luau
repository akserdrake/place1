--!strict
-- Genera el mapa en tiempo de ejecución: suelo, cañón central, parcelas y tienda.
-- Los objetos del cielo (anillos, nubes, criaturas) los crea FlightService.
-- Geometría provisional: se sustituirá por modelos de verdad.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local MapBuilder = {}

local L = Config.Launch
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

local function buildGround()
	block("Ground", Vector3.new(700, 4, 700), CFrame.new(0, -2, 0), Color3.fromRGB(90, 170, 110), Enum.Material.Grass)
end

local function buildCannon(): BasePart
	local pos = L.padPosition
	local pad = block("LaunchPad", Vector3.new(1, L.padRadius * 2, L.padRadius * 2), CFrame.new(pos + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(255, 120, 40), Enum.Material.Neon)
	pad.Shape = Enum.PartType.Cylinder
	local ring = block("PadRing", Vector3.new(0.8, L.padRadius * 2 + 4, L.padRadius * 2 + 4), CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 40, 50), Enum.Material.Metal)
	ring.Shape = Enum.PartType.Cylinder
	-- Columnas decorativas del cañón
	for i = 1, 4 do
		local a = i / 4 * math.pi * 2
		local p = pos + Vector3.new(math.cos(a) * (L.padRadius + 4), 6, math.sin(a) * (L.padRadius + 4))
		block("Pillar", Vector3.new(2, 12, 2), CFrame.new(p), Color3.fromRGB(60, 60, 80), Enum.Material.Metal)
		local top = block("PillarLight", Vector3.new(2.4, 2.4, 2.4), CFrame.new(p + Vector3.new(0, 7, 0)), Color3.fromRGB(255, 160, 60), Enum.Material.Neon)
		top.Shape = Enum.PartType.Ball
	end
	billboard(pad, "🚀 CAÑÓN\nPonte encima y mantén pulsado", 14, Vector2.new(320, 80))
	return pad
end

-- Parcelas del santuario alrededor del cañón
local function buildPlots(): { Model }
	local plots = {}
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = map
	local count = 8
	local radius = 220
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local pos = Vector3.new(math.cos(a) * radius, 0.5, math.sin(a) * radius)
		local m = Instance.new("Model")
		m.Name = "Plot" .. i
		local cf = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0))
		local floor = block("Floor", Vector3.new(64, 1, 64), cf, Color3.fromRGB(70, 90, 120), Enum.Material.Pebble, m)
		local border = block("Border", Vector3.new(66, 0.6, 66), cf * CFrame.new(0, -0.2, 0), Color3.fromRGB(120, 220, 255), Enum.Material.Neon, m)
		local _ = border

		local signPart = block("Sign", Vector3.new(24, 6, 1), cf * CFrame.new(0, 7, 30), Color3.fromRGB(20, 30, 50), Enum.Material.SmoothPlastic, m)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "OwnerGui"
		gui.Face = Enum.NormalId.Front
		gui.PixelsPerStud = 30
		gui.Parent = signPart
		local label = Instance.new("TextLabel")
		label.Name = "Owner"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "Santuario libre"
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Parent = gui

		-- Generador de energía (visual provisional)
		local gen = block("Generator", Vector3.new(5, 8, 5), cf * CFrame.new(24, 4.5, 24), Color3.fromRGB(80, 200, 255), Enum.Material.Neon, m)
		gen.Shape = Enum.PartType.Cylinder
		gen.CFrame = cf * CFrame.new(24, 4.5, 24) * CFrame.Angles(0, 0, math.rad(90))
		gen.Size = Vector3.new(8, 5, 5)
		billboard(gen, "⚡ Generador", 7, Vector2.new(160, 40))

		local display = Instance.new("Folder")
		display.Name = "Display"
		display.Parent = m

		m.PrimaryPart = floor
		m.Parent = folder
		table.insert(plots, m)
	end
	return plots
end

local function buildShop(): BasePart
	local pos = Vector3.new(-40, 0, -45)
	local stand = block("Shop", Vector3.new(14, 8, 8), CFrame.new(pos + Vector3.new(0, 4, 0)), Color3.fromRGB(255, 170, 40))
	block("ShopRoof", Vector3.new(18, 1, 12), CFrame.new(pos + Vector3.new(0, 10, 0)), Color3.fromRGB(230, 60, 60))
	billboard(stand, "🛒 TIENDA", 9)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir tienda"
	prompt.ObjectText = "Mejoras"
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = stand
	return stand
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

export type Built = { plots: { Model }, shop: BasePart, pad: BasePart }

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
	local pad = buildCannon()
	local plots = buildPlots()
	local shop = buildShop()

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(0, 0.5, -45)
	spawn.Color = Color3.fromRGB(120, 220, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	setupLighting()
	return { plots = plots, shop = shop, pad = pad }
end

return MapBuilder
