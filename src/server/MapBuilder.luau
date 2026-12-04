--!strict
-- Genera el mapa en tiempo de ejecución: superficie, pozo del abismo, campanas,
-- parcelas del santuario y tienda. Así todo el mapa vive en el repositorio.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local MapBuilder = {}

local A = Config.Abyss
local HW = A.halfWidth
local GROUND = 320 -- media anchura de la superficie
local WALL = 6

local map: Folder

local function block(name: string, size: Vector3, pos: Vector3, color: Color3, material: Enum.Material?, parent: Instance?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = pos
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or map
	return p
end

local function buildSurface()
	local grass = Color3.fromRGB(90, 170, 110)
	local side = GROUND - HW
	local mid = HW + side / 2
	block("GroundN", Vector3.new(GROUND * 2, 4, side), Vector3.new(0, -2, mid), grass, Enum.Material.Grass)
	block("GroundS", Vector3.new(GROUND * 2, 4, side), Vector3.new(0, -2, -mid), grass, Enum.Material.Grass)
	block("GroundE", Vector3.new(side, 4, HW * 2), Vector3.new(mid, -2, 0), grass, Enum.Material.Grass)
	block("GroundW", Vector3.new(side, 4, HW * 2), Vector3.new(-mid, -2, 0), grass, Enum.Material.Grass)

	-- Borde luminoso del abismo
	local edge = Color3.fromRGB(80, 220, 255)
	for _, d in { 1, -1 } do
		block("EdgeX", Vector3.new(HW * 2 + 2, 0.6, 2), Vector3.new(0, 0.3, d * (HW + 1)), edge, Enum.Material.Neon)
		block("EdgeZ", Vector3.new(2, 0.6, HW * 2 + 2), Vector3.new(d * (HW + 1), 0.3, 0), edge, Enum.Material.Neon)
	end

	-- Cartel del abismo
	local sign = block("AbyssSign", Vector3.new(30, 8, 1), Vector3.new(0, 14, -HW - 4), Color3.fromRGB(20, 30, 50), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.PixelsPerStud = 30
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "⬇ ¡SALTA AL ABISMO! ⬇"
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.fromRGB(120, 230, 255)
	label.Parent = gui
	block("SignPostL", Vector3.new(1, 14, 1), Vector3.new(-13, 5, -HW - 4), Color3.fromRGB(60, 50, 40), Enum.Material.Wood)
	block("SignPostR", Vector3.new(1, 14, 1), Vector3.new(13, 5, -HW - 4), Color3.fromRGB(60, 50, 40), Enum.Material.Wood)
end

local function buildShaft()
	local shaft = Instance.new("Folder")
	shaft.Name = "Shaft"
	shaft.Parent = map

	for zi, zone in Config.Zones do
		local top = if zi == 1 then 0 else zone.top
		local bottom = if zi == #Config.Zones then A.depth else zone.bottom
		local h = bottom - top
		local y = -(top + h / 2)
		local wallColor = zone.color:Lerp(Color3.new(0, 0, 0), 0.65)
		for _, d in { 1, -1 } do
			block("Wall", Vector3.new(HW * 2 + WALL * 2, h, WALL), Vector3.new(0, y, d * (HW + WALL / 2)), wallColor, Enum.Material.Slate, shaft)
			block("Wall", Vector3.new(WALL, h, HW * 2), Vector3.new(d * (HW + WALL / 2), y, 0), wallColor, Enum.Material.Slate, shaft)
		end
		-- Franja de neón al empezar cada zona
		local stripY = -(top + 1)
		for _, d in { 1, -1 } do
			block("Strip", Vector3.new(HW * 2, 2, 0.6), Vector3.new(0, stripY, d * (HW - 0.2)), zone.color, Enum.Material.Neon, shaft).CanCollide = false
			block("Strip", Vector3.new(0.6, 2, HW * 2), Vector3.new(d * (HW - 0.2), stripY, 0), zone.color, Enum.Material.Neon, shaft).CanCollide = false
		end
		-- Cristales decorativos en las paredes
		for i = 1, 10 do
			local side = (i % 4)
			local depth = top + math.random() * h
			local along = (math.random() - 0.5) * (HW * 2 - 10)
			local pos
			if side == 0 then
				pos = Vector3.new(along, -depth, HW - 1)
			elseif side == 1 then
				pos = Vector3.new(along, -depth, -HW + 1)
			elseif side == 2 then
				pos = Vector3.new(HW - 1, -depth, along)
			else
				pos = Vector3.new(-HW + 1, -depth, along)
			end
			local c = block("Crystal", Vector3.new(2, 4 + math.random() * 5, 2), pos, zone.color, Enum.Material.Neon, shaft)
			c.CanCollide = false
			c.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 0.8, math.random() * 6, math.random() * 0.8)
		end
	end

	local floor = block("Floor", Vector3.new(HW * 2, 4, HW * 2), Vector3.new(0, -A.depth - 2, 0), Color3.fromRGB(20, 10, 25), Enum.Material.Basalt, shaft)
	floor:SetAttribute("AbyssFloor", true)
end

-- Campanas AFK en las esquinas del pozo
local function buildBells(): { Model }
	local bells = {}
	local folder = Instance.new("Folder")
	folder.Name = "Bells"
	folder.Parent = map
	local corners = { Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, -1) }
	for i = 1, Config.Bell.count do
		local c = corners[i]
		local pos = Vector3.new(c.X * (HW - 7), 0, c.Z * (HW - 7))
		local m = Instance.new("Model")
		m.Name = "Bell" .. i

		local base = block("Base", Vector3.new(11, 1, 11), pos + Vector3.new(0, -0.5, 0), Color3.fromRGB(180, 140, 60), Enum.Material.Metal, m)
		local seat = Instance.new("Seat")
		seat.Name = "Seat"
		seat.Anchored = true
		seat.Size = Vector3.new(4, 1, 4)
		seat.Position = pos + Vector3.new(0, 0.5, 0)
		seat.Color = Color3.fromRGB(220, 60, 60)
		seat.Material = Enum.Material.Fabric
		seat.CFrame = CFrame.lookAt(seat.Position, Vector3.new(0, seat.Position.Y, 0))
		seat.Parent = m
		local dome = block("Dome", Vector3.new(11, 11, 11), pos + Vector3.new(0, 2, 0), Color3.fromRGB(150, 230, 255), Enum.Material.Glass, m)
		dome.Transparency = 0.7
		dome.CanCollide = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Scale = Vector3.new(1, 1, 1)
		mesh.Parent = dome
		local light = Instance.new("PointLight")
		light.Range = 18
		light.Color = Color3.fromRGB(150, 230, 255)
		light.Parent = base

		local label = Instance.new("BillboardGui")
		label.Size = UDim2.fromOffset(200, 50)
		label.StudsOffset = Vector3.new(0, 8, 0)
		label.AlwaysOnTop = false
		label.MaxDistance = 120
		label.Parent = base
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.Text = "🔔 CAMPANA (AFK)\nSiéntate y pesca sola"
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.TextColor3 = Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0.3
		t.Parent = label

		m.PrimaryPart = base
		m:SetAttribute("Home", base.CFrame)
		m.Parent = folder
		table.insert(bells, m)
	end
	return bells
end

-- Parcelas del santuario alrededor del abismo
local function buildPlots(): { Model }
	local plots = {}
	local folder = Instance.new("Folder")
	folder.Name = "Plots"
	folder.Parent = map
	local count = 8
	local radius = 200
	for i = 1, count do
		local a = (i / count) * math.pi * 2
		local pos = Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
		local m = Instance.new("Model")
		m.Name = "Plot" .. i
		local floor = block("Floor", Vector3.new(64, 1, 64), pos + Vector3.new(0, 0.5, 0), Color3.fromRGB(70, 90, 120), Enum.Material.Pebble, m)
		floor.CFrame = CFrame.lookAt(floor.Position, Vector3.new(0, floor.Position.Y, 0))
		local border = block("Border", Vector3.new(66, 0.6, 66), pos + Vector3.new(0, 0.3, 0), Color3.fromRGB(120, 220, 255), Enum.Material.Neon, m)
		border.CFrame = floor.CFrame * CFrame.new(0, -0.2, 0)

		local signPart = block("Sign", Vector3.new(24, 6, 1), (floor.CFrame * CFrame.new(0, 7, 30)).Position, Color3.fromRGB(20, 30, 50), Enum.Material.SmoothPlastic, m)
		signPart.CFrame = floor.CFrame * CFrame.new(0, 7, 30)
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
	local pos = Vector3.new(-30, 0, -HW - 40)
	local stand = block("Shop", Vector3.new(14, 8, 8), pos + Vector3.new(0, 4, 0), Color3.fromRGB(255, 170, 40), Enum.Material.SmoothPlastic)
	block("ShopRoof", Vector3.new(18, 1, 12), pos + Vector3.new(0, 10, 0), Color3.fromRGB(230, 60, 60), Enum.Material.SmoothPlastic)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 60)
	bb.StudsOffset = Vector3.new(0, 9, 0)
	bb.MaxDistance = 150
	bb.Parent = stand
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "🛒 TIENDA"
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Parent = bb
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
	Lighting.GlobalShadows = true
	if not Lighting:FindFirstChild("Bloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.6
		bloom.Size = 30
		bloom.Threshold = 1.2
		bloom.Parent = Lighting
	end
end

export type Built = { bells: { Model }, plots: { Model }, shop: BasePart }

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

	buildSurface()
	task.wait()
	buildShaft()
	task.wait()
	local bells = buildBells()
	local plots = buildPlots()
	local shop = buildShop()

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.Position = Vector3.new(0, 0.5, -HW - 25)
	spawn.Color = Color3.fromRGB(120, 220, 255)
	spawn.Material = Enum.Material.Neon
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	setupLighting()
	return { bells = bells, plots = plots, shop = shop }
end

return MapBuilder
