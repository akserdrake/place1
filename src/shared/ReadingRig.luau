--!strict
-- Máquina de lectura de cada recinto: los arcos del pack de barras de dominadas (sin la barra),
-- rehechos en cajas de colores por tools/voxelize_pullups.py. Uno por nivel de lectura.
-- Las piezas que se mueven (medallón, engranajes, gema...) van en carpetas "Moving_<Nombre>"
-- con su bisagra; el cliente las anima (World.luau).
local Data = require(script.Parent.ReadingRigData)

local ReadingRig = {}

-- un nivel de aspecto cada 5 niveles de lectura
ReadingRig.Tiers = {
	{ bar = "Oakgrip", name = "Roble", accent = Color3.fromHex("c98a40") },
	{ bar = "Blossom", name = "Cerezo", accent = Color3.fromHex("ff8fc8") },
	{ bar = "Lantern", name = "Farolillos", accent = Color3.fromHex("ff5a3c") },
	{ bar = "Clocktower", name = "Reloj", accent = Color3.fromHex("4f8cff") },
	{ bar = "Voidgate", name = "Vacío", accent = Color3.fromHex("a35cff") },
	{ bar = "Aurora", name = "Aurora", accent = Color3.fromHex("5ff0ff") },
}

ReadingRig.Glow = {
	cyan = Color3.fromHex("3ce0ff"), lime = Color3.fromHex("8cff3c"), mag = Color3.fromHex("ff4cc0"),
	lava = Color3.fromHex("ff4418"), gold = Color3.fromHex("ffc83c"), violet = Color3.fromHex("9a5cff"),
	white = Color3.fromHex("fff6e0"),
}

-- bisagras y movimiento (del PullupData del pack; posiciones en studs a escala 0.75)
ReadingRig.Moving = {
	OakgripMedal = { pivot = Vector3.new(0, 10.575, 0), motion = "rockZ", amp = 2.5, speed = 2 },
	BlossomCanopy = { pivot = Vector3.new(0, 10.575, 0), motion = "rockZ", amp = 2, speed = 2 },
	LanternCluster = { pivot = Vector3.new(0, 13.725, 0), motion = "rockX", amp = 4, speed = 2 },
	ClocktowerHands = { pivot = Vector3.new(0, 11.7, 0.99), motion = "spinZ", amp = -60, speed = 1 },
	ClocktowerGearL = { pivot = Vector3.new(-4.95, 3.375, 0), motion = "spinX", amp = -90, speed = 1 },
	ClocktowerGearR = { pivot = Vector3.new(4.95, 3.375, 0), motion = "spinX", amp = 90, speed = 1 },
	VoidgateVoid = { pivot = Vector3.new(0, 9, -0.9), motion = "spinZ", amp = -70, speed = 1 },
	VoidgateGem = { pivot = Vector3.new(0, 11.025, 0), motion = "spinY", amp = 60, speed = 1 },
	AuroraRibbons = { pivot = Vector3.new(3.15, 10.8, 1.125), motion = "rockX", amp = 4, speed = 2 },
	AuroraCrystal = { pivot = Vector3.new(0, 10.575, 0), motion = "spinY", amp = 30, speed = 1 },
}

ReadingRig.Scale = 1 -- studs por unidad del modelo (el pack usa 0.75)

function ReadingRig.offset(name: string, t: number): CFrame
	local r = ReadingRig.Moving[name]
	if not r then
		return CFrame.identity
	end
	local a = r.amp
	local s = math.sin(t * r.speed)
	if r.motion == "spinX" then
		return CFrame.Angles(math.rad(a * t), 0, 0)
	elseif r.motion == "spinY" then
		return CFrame.Angles(0, math.rad(a * t), 0)
	elseif r.motion == "spinZ" then
		return CFrame.Angles(0, 0, math.rad(a * t))
	elseif r.motion == "rockX" then
		return CFrame.Angles(math.rad(a * s), 0, 0)
	elseif r.motion == "rockZ" then
		return CFrame.Angles(0, 0, math.rad(a * s))
	end
	return CFrame.identity
end

local function boxes(parent: Instance, piece: any, origin: CFrame, v: number, solid: boolean)
	local pal = {}
	for i, h in piece.pal do
		pal[i] = Color3.fromHex(h)
	end
	for _, b in piece.boxes do
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(b[4], b[5], b[6]) * v
		p.CFrame = origin * CFrame.new((b[1] + b[4] / 2) * v, (b[2] + b[5] / 2) * v, (b[3] + b[6] / 2) * v)
		p.Color = pal[b[7]] or Color3.new(1, 1, 1)
		p.Material = Enum.Material.Plastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = solid
		p.CanTouch = false
		p.Parent = parent
	end
	for _, b in piece.glow do
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(b[4], b[5], b[6]) * v
		p.CFrame = origin * CFrame.new((b[1] + b[4] / 2) * v, (b[2] + b[5] / 2) * v, (b[3] + b[6] / 2) * v)
		p.Color = ReadingRig.Glow[b[7]] or Color3.new(1, 1, 1)
		p.Material = Enum.Material.Neon
		p.CastShadow = false
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Parent = parent
	end
end

-- Construye el arco del nivel `tier` con su base en `cf` (mirando a -Z de cf). Devuelve el Model.
function ReadingRig.build(tier: number, cf: CFrame, parent: Instance?): Model
	local info = ReadingRig.Tiers[math.clamp(tier, 1, #ReadingRig.Tiers)]
	local bar = Data.Bars[info.bar]
	local S = ReadingRig.Scale
	local v = Data.Voxel * S
	local model = Instance.new("Model")
	model.Name = "Arch"
	local body = Instance.new("Folder")
	body.Name = "Body"
	body.Parent = model
	-- la base del modelo toca el suelo de cf; el suelo del arco (donde va la silla) queda en FloorY
	local minY, floorY = math.huge, 0
	for _, b in bar[info.bar].boxes do
		minY = math.min(minY, b[2])
	end
	for _, b in bar[info.bar].boxes do
		local top = b[2] + b[5] - minY
		if b[1] <= 0 and b[1] + b[4] > 0 and b[3] <= 0 and b[3] + b[6] > 0 and top * v < 4 then
			floorY = math.max(floorY, top * v)
		end
	end
	cf = cf * CFrame.new(0, -minY * v, 0)
	model:SetAttribute("FloorY", floorY)
	boxes(body, bar[info.bar], cf, v, true)
	for name, piece in bar do
		if name ~= info.bar then
			local mv = ReadingRig.Moving[name]
			local hinge = cf * CFrame.new(if mv then mv.pivot / 0.75 * S else Vector3.zero)
			local f = Instance.new("Model")
			f.Name = "Moving_" .. name
			f:SetAttribute("Piece", name)
			boxes(f, piece, hinge, v, false)
			local h = Instance.new("Part")
			h.Name = "Hinge"
			h.Anchored = true
			h.Transparency = 1
			h.Size = Vector3.one * 0.2
			h.CanCollide, h.CanQuery, h.CanTouch = false, false, false
			h.CFrame = hinge
			h.Parent = f
			f.PrimaryPart = h
			f.Parent = model
		end
	end
	model:SetAttribute("Tier", tier)
	if parent then
		model.Parent = parent
	end
	return model
end

return ReadingRig
