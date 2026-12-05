--!strict
-- Genera el mapa en tiempo de ejecución, en piezas con STUDS y colores muy vivos:
--   · Prado a cuadros verde chillón, cerrado por acantilados de tierra a cuadros con borde de hierba.
--   · Un pasillo central común (camino naranja a cuadros) con el PORTAL en el medio y el
--     GRIMORIO al fondo norte.
--   · 4 recintos a cada lado, abiertos al pasillo: valla de madera, nidos para los huevos,
--     prado donde pasean las criaturas y plataforma de cobro.

local Lighting = game:GetService("Lighting")

local MapBuilder = {}

local map: Folder
local hex = Color3.fromHex

-- Paleta (colores saturados; cada uno con su función)
local P = {
	grassA = hex("63d321"), grassB = hex("52c01a"), grassLip = hex("4fd12a"), grassLipDark = hex("3aa81c"),
	dirtA = hex("8f5a2e"), dirtB = hex("7c4b25"), dirtDark = hex("5e3518"),
	pathA = hex("ffb52e"), pathB = hex("ff8f1f"), pathEdge = hex("fff3c8"),
	wood = hex("c98a40"), woodDark = hex("8a5424"),
	leafA = hex("4cc93a"), leafB = hex("72e04a"), leafDark = hex("2f9a2a"),
	stone = hex("b9b4d8"), stoneDark = hex("6e6a94"), stoneLight = hex("e2def8"),
	gold = hex("ffc800"), magic = hex("d000ff"), cyan = hex("00e5ff"),
	roof = hex("7a1fd0"), red = hex("ff2d3d"), white = hex("ffffff"),
	straw = hex("e8c45a"), strawDark = hex("b8902e"),
}

local STUDS = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

local function block(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, opts: { [string]: any }?): Part
	local o = opts or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	if o.neon then
		p.Material = Enum.Material.Neon
	elseif o.smooth then
		p.Material = Enum.Material.SmoothPlastic
	else
		p.Material = Enum.Material.Plastic
		for _, f in STUDS do
			(p :: any)[f] = Enum.SurfaceType.Studs
		end
	end
	if o.shape then
		p.Shape = o.shape
	end
	if o.noCollide then
		p.CanCollide = false
	end
	p.Transparency = o.transparency or 0
	p.CastShadow = not o.neon
	p.Parent = parent
	return p
end

local function light(parent: BasePart, color: Color3, range: number, brightness: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = parent
end

local function billboardTitle(parent: BasePart, text: string, offset: number, c1: Color3, c2: Color3)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(320, 80)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	bb.MaxDistance = 260
	bb.Parent = parent
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 4
	st.Parent = t
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(c1, c2)
	g.Parent = t
end

----------------------------------------------------------------------
-- Props voxel (siempre en capas: base + cuerpo + detalle)
----------------------------------------------------------------------
-- Árbol voxel: tronco con raíces y copas escalonadas (oscuro abajo, claro arriba)
local function tree(parent: Instance, base: CFrame, s: number)
	local m = Instance.new("Model")
	m.Name = "Tree"
	block(m, "Root", Vector3.new(5, 1.4, 5) * s, base * CFrame.new(0, 0.7 * s, 0), P.woodDark)
	block(m, "Trunk", Vector3.new(2.6, 11, 2.6) * s, base * CFrame.new(0, 6 * s, 0), P.wood)
	block(m, "Branch", Vector3.new(4, 1.2, 1.2) * s, base * CFrame.new(1.6 * s, 8 * s, 0) * CFrame.Angles(0, 0, math.rad(35)), P.wood)
	local clumps = {
		{ Vector3.new(12, 4, 12), Vector3.new(0, 12, 0), P.leafDark },
		{ Vector3.new(10, 4, 10), Vector3.new(1, 15.5, 0.5), P.leafA },
		{ Vector3.new(7, 3, 7), Vector3.new(-0.5, 18.5, -0.5), P.leafB },
		{ Vector3.new(4, 2, 4), Vector3.new(0.5, 20.6, 0.5), P.leafB },
		{ Vector3.new(6, 3, 6), Vector3.new(4.5, 13.5, 3), P.leafA },
	}
	for i, cl in clumps do
		block(m, "Leaves" .. i, cl[1] * s, base * CFrame.new(cl[2] * s), cl[3])
	end
	m.Parent = parent
end

-- Farol: poste, jaula con barras y luz dentro
local function lantern(parent: Instance, base: CFrame, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	block(m, "Base", Vector3.new(2.8, 1, 2.8), base * CFrame.new(0, 0.5, 0), P.stoneDark)
	block(m, "Post", Vector3.new(1.2, 9, 1.2), base * CFrame.new(0, 5, 0), P.woodDark)
	block(m, "Floor", Vector3.new(3, 0.6, 3), base * CFrame.new(0, 9.8, 0), P.woodDark)
	local core = block(m, "Glow", Vector3.new(1.6, 2, 1.6), base * CFrame.new(0, 11.1, 0), color, { neon = true, noCollide = true })
	for _, d in { Vector3.new(1.2, 0, 1.2), Vector3.new(-1.2, 0, 1.2), Vector3.new(1.2, 0, -1.2), Vector3.new(-1.2, 0, -1.2) } do
		block(m, "Bar", Vector3.new(0.4, 2.6, 0.4), base * CFrame.new(d + Vector3.new(0, 11.4, 0)), P.woodDark)
	end
	block(m, "Cap", Vector3.new(3.6, 0.8, 3.6), base * CFrame.new(0, 13, 0), P.red)
	block(m, "Tip", Vector3.new(1.8, 0.8, 1.8), base * CFrame.new(0, 13.8, 0), P.red)
	light(core, color, 22, 1.5)
	m.Parent = parent
end

-- Cristal mágico escalonado sobre roca
local function crystal(parent: Instance, base: CFrame, color: Color3, s: number)
	local m = Instance.new("Model")
	m.Name = "Crystal"
	block(m, "Rock", Vector3.new(5, 1.5, 5) * s, base * CFrame.new(0, 0.75 * s, 0), P.stoneDark)
	local steps = { { 3, 4 }, { 2.2, 3 }, { 1.4, 2.4 }, { 0.7, 1.6 } }
	local y = 1.5
	for i, st in steps do
		local p = block(m, "Shard" .. i, Vector3.new(st[1], st[2], st[1]) * s, base * CFrame.new(0, (y + st[2] / 2) * s, 0), color, { neon = i >= 3 })
		if i < 3 then
			p.Color = color:Lerp(Color3.new(0, 0, 0), 0.25)
		end
		y += st[2]
	end
	light(m:FindFirstChild("Shard4") :: BasePart, color, 16, 1)
	m.Parent = parent
end

-- Flores y matas de hierba para que el prado no quede vacío
local function flower(parent: Instance, base: CFrame, color: Color3)
	block(parent, "Stem", Vector3.new(0.4, 1.6, 0.4), base * CFrame.new(0, 0.8, 0), P.leafDark)
	block(parent, "Petal", Vector3.new(1.4, 0.6, 1.4), base * CFrame.new(0, 1.8, 0), color)
	block(parent, "Heart", Vector3.new(0.6, 0.4, 0.6), base * CFrame.new(0, 2.2, 0), P.gold)
end

local function bush(parent: Instance, base: CFrame, s: number)
	block(parent, "Bush", Vector3.new(4, 2.4, 4) * s, base * CFrame.new(0, 1.2 * s, 0), P.leafDark)
	block(parent, "BushTop", Vector3.new(3, 1.6, 3) * s, base * CFrame.new(0.3 * s, 2.8 * s, 0), P.leafA)
end

----------------------------------------------------------------------
-- Dimensiones
----------------------------------------------------------------------
local CORRIDOR_W = 60 -- ancho del pasillo central (eje X)
local LENGTH = 300 -- largo del pasillo (eje Z)
local PLOT_W, PLOT_D = 62, 70 -- recinto: ancho a lo largo del pasillo, fondo hacia fuera
local PLOT_Z = { -105, -35, 35, 105 }
local OUTER_X = CORRIDOR_W / 2 + PLOT_D + 4

MapBuilder.PortalPosition = Vector3.new(0, 15, 0)
MapBuilder.BookPosition = Vector3.new(0, 0, -128)

-- Suelo a cuadros (dos tonos) en baldosas grandes
local function checker(parent: Instance, name: string, x0: number, x1: number, z0: number, z1: number, y: number, tile: number, a: Color3, b: Color3, h: number?)
	local nx = math.max(1, math.floor((x1 - x0) / tile + 0.5))
	local nz = math.max(1, math.floor((z1 - z0) / tile + 0.5))
	local tw, td = (x1 - x0) / nx, (z1 - z0) / nz
	local hh = h or 1
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local col = if (ix + iz) % 2 == 0 then a else b
			block(parent, name, Vector3.new(tw, hh, td), CFrame.new(x0 + tw * (ix + 0.5), y - hh / 2, z0 + td * (iz + 0.5)), col)
		end
	end
end

-- Acantilado de tierra a cuadros en terrazas, con borde de hierba que "gotea" hacia dentro
local function cliff(parent: Instance, a: Vector3, b: Vector3, inward: Vector3, rng: Random)
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local seg = 12
	local n = math.floor(len / seg)
	for tier = 1, 2 do
		local depth = 14
		local off = inward * -((tier - 1) * depth + depth / 2)
		for j = 0, n - 1 do
			local h = 16 + tier * 14 + rng:NextInteger(-2, 3) * 2
			local mid = a + dir * (seg * (j + 0.5)) + off
			local cf = CFrame.lookAt(mid, mid + dir)
			-- tierra en dos tonos (cuadros verticales)
			local half = h / 2
			block(parent, "Dirt", Vector3.new(depth, half, seg + 0.05), cf * CFrame.new(0, half / 2, 0), if j % 2 == 0 then P.dirtA else P.dirtB)
			block(parent, "Dirt", Vector3.new(depth, h - half, seg + 0.05), cf * CFrame.new(0, half + (h - half) / 2, 0), if j % 2 == 0 then P.dirtB else P.dirtA)
			-- tapa de hierba
			block(parent, "Lip", Vector3.new(depth + 1.4, 2.4, seg + 0.1), cf * CFrame.new(0, h + 1.2, 0), P.grassLip)
			-- goteos de hierba por la cara que mira al mapa
			if tier == 1 then
				for _ = 1, 3 do
					local dz = rng:NextNumber(-seg / 2 + 1.5, seg / 2 - 1.5)
					local dh = rng:NextInteger(2, 5)
					local w = rng:NextInteger(2, 4)
					local face = cf * CFrame.new(0, 0, dz)
					local drip = block(parent, "Drip", Vector3.new(1.2, dh, w), face * CFrame.new(0, h - dh / 2 + 0.2, 0) + inward * (depth / 2 + 0.6), if rng:NextNumber() < 0.5 then P.grassLip else P.grassLipDark)
					drip.CanCollide = false
				end
			end
			-- árboles sobre las terrazas
			if rng:NextNumber() < 0.3 then
				tree(parent, cf * CFrame.new(0, h + 2.4, 0), rng:NextNumber(0.6, 0.9))
			elseif rng:NextNumber() < 0.3 then
				bush(parent, cf * CFrame.new(rng:NextNumber(-4, 4), h + 2.4, 0), 1)
			end
		end
	end
end

local function buildGround()
	local W = OUTER_X * 2 + 8
	block(map, "Ground", Vector3.new(W + 80, 4, LENGTH + 100), CFrame.new(0, -3, 0), P.grassB)
	-- Prado a cuadros por todas partes
	checker(map, "Grass", -W / 2, W / 2, -LENGTH / 2 - 10, LENGTH / 2 + 10, 0, 12, P.grassA, P.grassB)
	-- Camino central naranja a cuadros, con bordes brillantes
	local pathW = 18
	checker(map, "Path", -pathW / 2, pathW / 2, -LENGTH / 2 + 4, LENGTH / 2 - 4, 0.4, 6, P.pathA, P.pathB, 0.6)
	for _, sx in { -1, 1 } do
		block(map, "PathEdge", Vector3.new(1, 0.7, LENGTH - 8), CFrame.new(sx * (pathW / 2 + 0.5), 0.35, 0), P.pathEdge, { neon = true })
	end
	-- Acantilados que cierran el mapa
	local rng = Random.new(42)
	local zN, zS = -LENGTH / 2 - 10, LENGTH / 2 + 10
	local xW, xE = -W / 2, W / 2
	cliff(map, Vector3.new(xW, 0, zN), Vector3.new(xW, 0, zS), Vector3.new(1, 0, 0), rng)
	cliff(map, Vector3.new(xE, 0, zS), Vector3.new(xE, 0, zN), Vector3.new(-1, 0, 0), rng)
	cliff(map, Vector3.new(xE, 0, zN), Vector3.new(xW, 0, zN), Vector3.new(0, 0, 1), rng)
	cliff(map, Vector3.new(xW, 0, zS), Vector3.new(xE, 0, zS), Vector3.new(0, 0, -1), rng)
	-- Farolillos a lo largo del pasillo y árboles en los huecos entre recintos
	for z = -LENGTH / 2 + 30, LENGTH / 2 - 10, 35 do
		lantern(map, CFrame.new(-CORRIDOR_W / 2 + 4, 0, z), P.gold)
		lantern(map, CFrame.new(CORRIDOR_W / 2 - 4, 0, z), P.gold)
	end
	for _, z in { -140, -70, 0, 70, 140 } do
		for _, sx in { -1, 1 } do
			tree(map, CFrame.new(sx * (CORRIDOR_W / 2 + PLOT_D / 2 + 2), 0, z), 0.9)
		end
	end
	-- Flores sueltas por los bordes del pasillo
	local flowers = { P.red, hex("ffffff"), hex("ff7ad9"), hex("4fb6ff") }
	for k = 1, 40 do
		local sx = if k % 2 == 0 then 1 else -1
		local x = sx * rng:NextNumber(pathW / 2 + 3, CORRIDOR_W / 2 - 3)
		local z = rng:NextNumber(-LENGTH / 2 + 20, LENGTH / 2 - 20)
		if math.abs(z) > 24 and math.abs(z - MapBuilder.BookPosition.Z) > 26 then
			flower(map, CFrame.new(x, 0, z), flowers[k % #flowers + 1])
		end
	end
	-- Entrada sur: árboles grandes y cristales
	for _, sx in { -1, 1 } do
		tree(map, CFrame.new(sx * 18, 0, LENGTH / 2 - 8), 1.2)
		crystal(map, CFrame.new(sx * 8, 0, LENGTH / 2 - 14), P.cyan, 1.2)
	end
end

----------------------------------------------------------------------
-- El portal comunitario (centro del pasillo)
----------------------------------------------------------------------
local function buildPortal()
	local m = Instance.new("Model")
	m.Name = "Portal"
	local c = MapBuilder.PortalPosition
	-- Estrado escalonado
	block(m, "Dais1", Vector3.new(46, 1.6, 32), CFrame.new(0, 0.8, 0), P.stoneDark)
	block(m, "Dais2", Vector3.new(38, 1.6, 24), CFrame.new(0, 2.4, 0), P.stone)
	block(m, "Dais3", Vector3.new(30, 1, 16), CFrame.new(0, 3.7, 0), P.roof)
	-- Arco de piedra en el plano XY (se ve desde los dos lados del pasillo)
	local R, n = 12, 28
	for k = 1, n do
		local a = k / n * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * (R + 2.2), math.sin(a) * (R + 2.2), 0)
		if pos.Y > 3.5 then
			block(m, "Arch", Vector3.new(4.4, 4.4, 5), CFrame.new(pos) * CFrame.Angles(0, 0, a), if k % 2 == 0 then P.stoneDark else P.stone)
		end
	end
	for k = 1, 36 do
		local a = k / 36 * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * R, math.sin(a) * R, 0)
		if pos.Y > 4 then
			block(m, "Rune", Vector3.new(1.4, 1.4, 5.4), CFrame.new(pos) * CFrame.Angles(0, 0, a), P.magic, { neon = true, noCollide = true })
		end
	end
	for _, sx in { -1, 1 } do
		block(m, "Pillar", Vector3.new(5, 22, 5), CFrame.new(sx * 19, 15, 0), P.stoneDark)
		block(m, "PillarCap", Vector3.new(7, 2, 7), CFrame.new(sx * 19, 27, 0), P.stoneLight)
		crystal(m, CFrame.new(sx * 19, 28, 0), P.magic, 1)
	end
	local membrane = block(m, "Membrane", Vector3.new(0.6, R * 2 - 1, R * 2 - 1), CFrame.new(c) * CFrame.Angles(0, math.rad(90), 0), P.magic, { neon = true, noCollide = true, shape = Enum.PartType.Cylinder, transparency = 0.35 })
	light(membrane, P.magic, 50, 3)
	local att = Instance.new("Attachment")
	att.Parent = membrane
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = 30
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(1, 3)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	pe.Color = ColorSequence.new(P.magic, P.cyan)
	pe.LightEmission = 1
	pe.Parent = att
	m.PrimaryPart = membrane
	billboardTitle(membrane, "PORTAL", R + 6, hex("ff2bd6"), hex("a800ff"))
	m.Parent = map
	return m
end

----------------------------------------------------------------------
-- El Grimorio (fondo norte del pasillo): atril con libro flotante
----------------------------------------------------------------------
local function buildLibrary()
	local m = Instance.new("Model")
	m.Name = "Library"
	local b = MapBuilder.BookPosition
	block(m, "Floor1", Vector3.new(1.5, 40, 40), CFrame.new(b + Vector3.new(0, 0.75, 0)) * CFrame.Angles(0, 0, math.rad(90)), P.stoneDark, { shape = Enum.PartType.Cylinder })
	block(m, "Floor2", Vector3.new(1, 30, 30), CFrame.new(b + Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), P.roof, { shape = Enum.PartType.Cylinder })
	local circle = block(m, "ReadCircle", Vector3.new(0.3, 22, 22), CFrame.new(b + Vector3.new(0, 2.45, 6)) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { neon = true, noCollide = true, shape = Enum.PartType.Cylinder, transparency = 0.5 })
	circle.CanQuery = false
	block(m, "LecternBase", Vector3.new(4, 1, 4), CFrame.new(b + Vector3.new(0, 2.9, -4)), P.woodDark)
	block(m, "LecternPost", Vector3.new(1.6, 4, 1.6), CFrame.new(b + Vector3.new(0, 5.4, -4)), P.wood)
	block(m, "LecternTop", Vector3.new(5, 0.8, 3.5), CFrame.new(b + Vector3.new(0, 7.6, -4)) * CFrame.Angles(math.rad(-25), 0, 0), P.woodDark)
	local book = Instance.new("Model")
	book.Name = "Book"
	local bc = CFrame.new(b + Vector3.new(0, 10, -4)) * CFrame.Angles(math.rad(-25), 0, 0)
	block(book, "CoverL", Vector3.new(2.6, 0.4, 3.4), bc * CFrame.new(-1.35, 0, 0) * CFrame.Angles(0, 0, math.rad(-8)), hex("8a00f0"))
	block(book, "CoverR", Vector3.new(2.6, 0.4, 3.4), bc * CFrame.new(1.35, 0, 0) * CFrame.Angles(0, 0, math.rad(8)), hex("8a00f0"))
	local pages = block(book, "Pages", Vector3.new(4.8, 0.3, 3), bc * CFrame.new(0, 0.3, 0), hex("fff6d0"), { neon = true, noCollide = true })
	light(pages, P.gold, 24, 2.5)
	book.PrimaryPart = pages
	book.Parent = m
	for k = -3, 3 do
		local a = math.rad(k * 22)
		local pos = b + Vector3.new(math.sin(a) * 17, 0, -math.cos(a) * 17)
		local cf = CFrame.lookAt(pos, Vector3.new(b.X, pos.Y, b.Z))
		block(m, "Shelf", Vector3.new(6, 14, 2.4), cf * CFrame.new(0, 9, 0), P.woodDark)
		for row = 0, 3 do
			local colors = { hex("ff1f2a"), hex("0062ff"), hex("12e600"), hex("ffc800"), hex("cc00ff") }
			for i = 0, 3 do
				block(m, "Tome", Vector3.new(1.1, 2.2, 0.6), cf * CFrame.new(-2 + i * 1.3, 4.4 + row * 3.2, -1.4), colors[(i + row + k) % #colors + 1])
			end
		end
		block(m, "ShelfTop", Vector3.new(7, 1.2, 3), cf * CFrame.new(0, 16.6, 0), P.roof)
	end
	crystal(m, CFrame.new(b + Vector3.new(-16, 2.4, 8)), P.gold, 1.1)
	crystal(m, CFrame.new(b + Vector3.new(16, 2.4, 8)), P.gold, 1.1)
	billboardTitle(pages, "GRIMORIO", 7, hex("ffe600"), hex("ff8a00"))
	m.Parent = map
	return m
end

----------------------------------------------------------------------
-- Recintos de los jugadores (coordenadas locales: -Z = entrada al pasillo)
----------------------------------------------------------------------
local EGG_SPOTS = {} -- nidos: 2 filas de 4 a la izquierda de la entrada
for row = 0, 1 do
	for col = 0, 3 do
		table.insert(EGG_SPOTS, Vector3.new(-26 + col * 6.2, 0, -26 + row * 8))
	end
end
local MEADOW_SPOTS = {} -- prado del fondo: dónde aparece cada criatura (luego pasean)
for row = 0, 2 do
	for col = 0, 4 do
		table.insert(MEADOW_SPOTS, Vector3.new(-22 + col * 11, 0, 2 + row * 10))
	end
end
MapBuilder.EggSpots = EGG_SPOTS
MapBuilder.MeadowSpots = MEADOW_SPOTS
-- zona por la que pasean las criaturas (local x0, x1, z0, z1)
MapBuilder.Meadow = { -26, 26, -6, 30 }

local function buildPlot(index: number, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Plot" .. index
	local floor = block(m, "Floor", Vector3.new(PLOT_W, 1, PLOT_D), cf * CFrame.new(0, 0.5, 0), P.grassA)
	m.PrimaryPart = floor
	m:SetAttribute("Meadow", Vector3.new(0, 0, 0))
	-- Hierba a cuadros
	local TX, TZ = 5, 6
	for ix = 0, TX - 1 do
		for iz = 0, TZ - 1 do
			if (ix + iz) % 2 == 0 then
				local tw, td = PLOT_W / TX, PLOT_D / TZ
				local t = block(m, "Tile", Vector3.new(tw, 0.1, td), cf * CFrame.new(-PLOT_W / 2 + tw * (ix + 0.5), 1.05, -PLOT_D / 2 + td * (iz + 0.5)), P.grassB)
				t.CanCollide = false
				t.CanQuery = false
			end
		end
	end
	-- Camino de la entrada (naranja a cuadros)
	for k = 0, 9 do
		block(m, "Path", Vector3.new(8, 0.3, 6), cf * CFrame.new(0, 1.15, -PLOT_D / 2 + 3 + k * 6), if k % 2 == 0 then P.pathA else P.pathB)
	end

	-- Valla de madera: postes cada ~6 studs, dos travesaños, postes gordos con remate en las esquinas
	local function fence(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 6))
		local dir = (b - a).Unit
		for k = 0, n do
			local pt = a + dir * (len * k / n)
			local corner = k == 0 or k == n
			local ph = if corner then 6.4 else 5
			local w = if corner then 1.8 else 1.2
			block(m, "Post", Vector3.new(w, ph, w), cf * CFrame.new(pt + Vector3.new(0, 1 + ph / 2, 0)), P.woodDark)
			if corner then
				block(m, "PostCap", Vector3.new(w + 0.6, 0.6, w + 0.6), cf * CFrame.new(pt + Vector3.new(0, 1 + ph + 0.3, 0)), P.wood)
			end
		end
		local mid = (a + b) / 2
		for _, y in { 2.6, 4.6 } do
			block(m, "Rail", Vector3.new(0.6, 0.9, len), cf * CFrame.lookAt(mid + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), P.wood)
		end
	end
	local hx, hz = PLOT_W / 2 - 1, PLOT_D / 2 - 1
	fence(Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, hz))
	fence(Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-10.5, 0, -hz))
	fence(Vector3.new(10.5, 0, -hz), Vector3.new(hx, 0, -hz))

	-- Arco de entrada con cartel del dueño
	for _, x in { -9, 9 } do
		block(m, "GatePost", Vector3.new(2.4, 16, 2.4), cf * CFrame.new(x, 9, -PLOT_D / 2 + 1), P.woodDark)
	end
	block(m, "GateBeam", Vector3.new(22, 2, 3), cf * CFrame.new(0, 17.5, -PLOT_D / 2 + 1), P.red)
	local sign = block(m, "Sign", Vector3.new(16, 4.4, 0.8), cf * CFrame.new(0, 14, -PLOT_D / 2 + 0.2), hex("fff6d0"), { smooth = true })
	local sg = Instance.new("SurfaceGui")
	sg.Name = "OwnerGui"
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(400, 110)
	sg.Parent = sign
	local owner = Instance.new("TextLabel")
	owner.Name = "Owner"
	owner.Size = UDim2.fromScale(1, 1)
	owner.BackgroundTransparency = 1
	owner.Text = "Recinto libre"
	owner.TextScaled = true
	owner.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	owner.TextColor3 = hex("8a00f0")
	owner.Parent = sg

	-- Nidos de paja para los huevos
	for i, spot in EGG_SPOTS do
		local base = cf * CFrame.new(spot)
		block(m, "Nest" .. i, Vector3.new(0.6, 5.2, 5.2), base * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.rad(90)), P.strawDark, { shape = Enum.PartType.Cylinder })
		block(m, "NestIn", Vector3.new(0.6, 3.8, 3.8), base * CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90)), P.straw, { shape = Enum.PartType.Cylinder })
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2 + i
			local straw = block(m, "Straw", Vector3.new(0.4, 0.4, 2.2), base * CFrame.new(math.cos(a) * 2.4, 1.8, math.sin(a) * 2.4) * CFrame.Angles(0, -a, 0.3), P.straw)
			straw.CanCollide = false
		end
	end
	local eggs = Instance.new("Folder")
	eggs.Name = "Eggs"
	eggs.Parent = m

	-- Plataforma de COBRO
	local padCf = cf * CFrame.new(20, 1, -26)
	local collect = block(m, "CollectPad", Vector3.new(0.8, 7, 7), padCf * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { shape = Enum.PartType.Cylinder })
	block(m, "CollectRim", Vector3.new(0.6, 8.4, 8.4), padCf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), hex("b07800"), { shape = Enum.PartType.Cylinder })
	for k = 0, 15 do
		if k % 2 == 0 then
			local a = k / 16 * math.pi * 2
			local d = block(m, "Dash", Vector3.new(0.3, 0.3, 2), padCf * CFrame.new(math.cos(a) * 6.2, 0.15, math.sin(a) * 6.2) * CFrame.Angles(0, -a, 0), hex("ffffff"), { smooth = true })
			d.CanCollide = false
		end
	end
	local cb = Instance.new("BillboardGui")
	cb.Name = "CollectGui"
	cb.Size = UDim2.fromOffset(220, 70)
	cb.StudsOffsetWorldSpace = Vector3.new(0, 5.5, 0)
	cb.MaxDistance = 90
	cb.Adornee = collect
	local amount = Instance.new("TextLabel")
	amount.Name = "Amount"
	amount.Size = UDim2.fromScale(1, 0.62)
	amount.BackgroundTransparency = 1
	amount.TextScaled = true
	amount.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	amount.TextColor3 = hex("ffe14a")
	amount.Text = "$0"
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Parent = amount
	amount.Parent = cb
	local hint = Instance.new("TextLabel")
	hint.Name = "Hint"
	hint.Size = UDim2.fromScale(1, 0.36)
	hint.Position = UDim2.fromScale(0, 0.64)
	hint.BackgroundTransparency = 1
	hint.TextScaled = true
	hint.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	hint.TextColor3 = hex("ffffff")
	hint.Text = "Písala para cobrar"
	local st2 = Instance.new("UIStroke")
	st2.Thickness = 2
	st2.Parent = hint
	hint.Parent = cb
	cb.Parent = collect

	-- Criaturas sueltas por el prado
	local display = Instance.new("Folder")
	display.Name = "Display"
	display.Parent = m

	-- Decoración: árboles, matas y flores en el fondo
	tree(m, cf * CFrame.new(-PLOT_W / 2 + 6, 1, PLOT_D / 2 - 6), 0.75)
	tree(m, cf * CFrame.new(PLOT_W / 2 - 6, 1, PLOT_D / 2 - 6), 0.75)
	bush(m, cf * CFrame.new(-PLOT_W / 2 + 4, 1, 4), 0.9)
	bush(m, cf * CFrame.new(PLOT_W / 2 - 4, 1, 12), 0.9)
	local rng = Random.new(index * 11)
	for _ = 1, 8 do
		flower(m, cf * CFrame.new(rng:NextNumber(-PLOT_W / 2 + 3, PLOT_W / 2 - 3), 1, rng:NextNumber(PLOT_D / 2 - 8, PLOT_D / 2 - 3)), ({ P.red, hex("ffffff"), hex("ff7ad9"), hex("4fb6ff") })[rng:NextInteger(1, 4)])
	end

	-- Punto de aparición: en la entrada, mirando al pasillo
	local spawn = block(m, "SpawnPoint", Vector3.new(4, 1, 4), cf * CFrame.new(0, 1.5, -PLOT_D / 2 + 6), P.gold, { noCollide = true, transparency = 1, smooth = true })
	spawn.CanQuery = false
	spawn.CanTouch = false

	m:SetAttribute("Index", index)
	return m
end

function MapBuilder.build(): { plots: { Model }, portal: Model, library: Model }
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	buildGround()
	local portal = buildPortal()
	local library = buildLibrary()

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = map
	local plots = {}
	local i = 0
	for _, side in { -1, 1 } do
		for _, z in PLOT_Z do
			i += 1
			local center = Vector3.new(side * (CORRIDOR_W / 2 + PLOT_D / 2), 0, z)
			local cf = CFrame.lookAt(center, Vector3.new(0, 0, z)) -- -Z local mira al pasillo
			local plot = buildPlot(i, cf)
			plot.Parent = plotsFolder
			table.insert(plots, plot)
		end
	end

	-- Spawn neutro en la entrada sur (el jugador se lleva luego a su recinto)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, 1.5, LENGTH / 2 - 20)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	-- Iluminación: día soleado, colores muy vivos (como un juego de prado)
	Lighting.ClockTime = 14.2
	Lighting.Brightness = 3
	Lighting.Ambient = hex("8a8aa0")
	Lighting.OutdoorAmbient = hex("a0a0b8")
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.4
	Lighting.GlobalShadows = true
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atm then
		atm = Instance.new("Atmosphere")
		atm.Parent = Lighting
	end
	local a = atm :: Atmosphere
	a.Density = 0.2
	a.Color = hex("c8e8ff")
	a.Decay = hex("80b0ff")
	a.Glare = 0
	a.Haze = 0.6
	a.Offset = 0
	local bloom = Lighting:FindFirstChild("MagicBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		;(bloom :: BloomEffect).Name = "MagicBloom"
		;(bloom :: BloomEffect).Parent = Lighting
	end
	;(bloom :: BloomEffect).Intensity = 0.3
	;(bloom :: BloomEffect).Size = 24
	;(bloom :: BloomEffect).Threshold = 2.4
	local cc = Lighting:FindFirstChild("Vivid") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		;(cc :: ColorCorrectionEffect).Name = "Vivid"
		;(cc :: ColorCorrectionEffect).Parent = Lighting
	end
	;(cc :: ColorCorrectionEffect).Saturation = 0.2
	;(cc :: ColorCorrectionEffect).Contrast = 0.05

	return { plots = plots, portal = portal, library = library }
end

return MapBuilder
