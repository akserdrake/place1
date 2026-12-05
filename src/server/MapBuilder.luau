--!strict
-- Genera el mapa en tiempo de ejecución, todo en piezas con studs (estilo voxel):
--   · Un pasillo central común con el PORTAL en el medio y el GRIMORIO al fondo.
--   · 4 recintos a cada lado del pasillo, abiertos hacia él (incubadoras + pedestales).
--   · Muros exteriores: el mapa está cerrado, solo hay un camino.

local Lighting = game:GetService("Lighting")

local MapBuilder = {}

local map: Folder
local hex = Color3.fromHex

-- Paleta (pocos colores, cada uno con su función)
local P = {
	grass = hex("5fcf4a"), grassDark = hex("3fae38"),
	stone = hex("a8a4c8"), stoneDark = hex("6e6a94"), stoneLight = hex("d6d2f0"),
	path = hex("7a52d8"), pathLight = hex("a07aff"),
	wood = hex("9a5a2a"), woodDark = hex("6e3a18"),
	leaf = hex("3fbf5a"), leafLight = hex("7fe36a"), leafDark = hex("2a8a3f"),
	gold = hex("ffc800"), magic = hex("cc00ff"), cyan = hex("00e5ff"),
	roof = hex("5e00b0"),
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
	else
		p.Material = Enum.Material.SmoothPlastic
		for _, f in STUDS do
			(p :: any)[f] = Enum.SurfaceType.Smooth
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

----------------------------------------------------------------------
-- Props voxel
----------------------------------------------------------------------
-- Árbol: tronco con raíces y 5 copas superpuestas (oscuro abajo, claro arriba)
local function tree(parent: Instance, base: CFrame, s: number)
	local m = Instance.new("Model")
	m.Name = "Tree"
	block(m, "Trunk", Vector3.new(3, 12, 3) * s, base * CFrame.new(0, 6 * s, 0), P.wood)
	block(m, "Root", Vector3.new(5, 2, 5) * s, base * CFrame.new(0, 1 * s, 0), P.woodDark)
	local clumps = {
		{ Vector3.new(11, 6, 11), Vector3.new(0, 13, 0), P.leafDark },
		{ Vector3.new(8, 6, 8), Vector3.new(3, 16, 1), P.leaf },
		{ Vector3.new(8, 6, 8), Vector3.new(-3, 16, -1), P.leaf },
		{ Vector3.new(7, 5, 7), Vector3.new(0, 19, 2), P.leaf },
		{ Vector3.new(6, 4, 6), Vector3.new(0, 21, -1), P.leafLight },
	}
	for i, cl in clumps do
		block(m, "Leaves" .. i, cl[1] * s, base * CFrame.new(cl[2] * s), cl[3])
	end
	m.Parent = parent
end

-- Farol: poste, jaula con barras y luz dentro (nunca un cubo suelto)
local function lantern(parent: Instance, base: CFrame, color: Color3)
	local m = Instance.new("Model")
	m.Name = "Lantern"
	block(m, "Post", Vector3.new(1.2, 9, 1.2), base * CFrame.new(0, 4.5, 0), P.woodDark)
	block(m, "Base", Vector3.new(2.6, 1, 2.6), base * CFrame.new(0, 0.5, 0), P.stoneDark)
	block(m, "Floor", Vector3.new(3, 0.6, 3), base * CFrame.new(0, 9.3, 0), P.woodDark)
	local core = block(m, "Glow", Vector3.new(1.6, 2, 1.6), base * CFrame.new(0, 10.6, 0), color, { neon = true, noCollide = true })
	for _, d in { Vector3.new(1.2, 0, 1.2), Vector3.new(-1.2, 0, 1.2), Vector3.new(1.2, 0, -1.2), Vector3.new(-1.2, 0, -1.2) } do
		block(m, "Bar", Vector3.new(0.4, 2.6, 0.4), base * CFrame.new(d + Vector3.new(0, 10.9, 0)), P.woodDark)
	end
	block(m, "Cap", Vector3.new(3.4, 0.8, 3.4), base * CFrame.new(0, 12.5, 0), P.roof)
	block(m, "Tip", Vector3.new(1.6, 0.8, 1.6), base * CFrame.new(0, 13.3, 0), P.roof)
	light(core, color, 22, 2)
	m.Parent = parent
end

-- Cristal mágico escalonado (ancho abajo, fino arriba) sobre una base de piedra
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

local function buildGround()
	block(map, "Ground", Vector3.new(OUTER_X * 2 + 8, 4, LENGTH + 20), CFrame.new(0, -2, 0), P.grassDark)
	-- Pasillo: losas de piedra y una franja mágica en el centro
	block(map, "Corridor", Vector3.new(CORRIDOR_W - 4, 1, LENGTH), CFrame.new(0, 0.5, 0), P.stone)
	block(map, "CorridorStripe", Vector3.new(10, 1.2, LENGTH), CFrame.new(0, 0.6, 0), P.path)
	for z = -LENGTH / 2 + 10, LENGTH / 2 - 10, 20 do
		block(map, "StripeTile", Vector3.new(4, 1.4, 4), CFrame.new(0, 0.7, z), P.pathLight)
	end
	-- Muros exteriores con almenas
	local wallH = 22
	local function wall(size: Vector3, cf: CFrame)
		local w = block(map, "Wall", size, cf, P.stoneDark)
		w.Material = Enum.Material.SmoothPlastic
		block(map, "WallTrim", Vector3.new(size.X + 1, 2, size.Z + 1), cf * CFrame.new(0, size.Y / 2 + 1, 0), P.stoneLight)
	end
	wall(Vector3.new(4, wallH, LENGTH + 16), CFrame.new(-OUTER_X - 2, wallH / 2, 0))
	wall(Vector3.new(4, wallH, LENGTH + 16), CFrame.new(OUTER_X + 2, wallH / 2, 0))
	wall(Vector3.new(OUTER_X * 2 + 8, wallH, 4), CFrame.new(0, wallH / 2, -LENGTH / 2 - 6))
	wall(Vector3.new(OUTER_X * 2 + 8, wallH, 4), CFrame.new(0, wallH / 2, LENGTH / 2 + 6))
	-- Farolillos a lo largo del pasillo y árboles en los huecos entre recintos
	for z = -LENGTH / 2 + 30, LENGTH / 2 - 10, 35 do
		lantern(map, CFrame.new(-CORRIDOR_W / 2 + 4, 1, z), P.gold)
		lantern(map, CFrame.new(CORRIDOR_W / 2 - 4, 1, z), P.gold)
	end
	for _, z in { -140, -70, 0, 70, 140 } do
		for _, sx in { -1, 1 } do
			tree(map, CFrame.new(sx * (CORRIDOR_W / 2 + PLOT_D / 2 + 2), 0, z), 0.9)
		end
	end
	-- Entrada sur: árboles grandes y cristales
	for _, sx in { -1, 1 } do
		tree(map, CFrame.new(sx * 18, 1, LENGTH / 2 - 8), 1.2)
		crystal(map, CFrame.new(sx * 8, 1, LENGTH / 2 - 14), P.cyan, 1.2)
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
	block(m, "Dais1", Vector3.new(44, 1.5, 30), CFrame.new(0, 1.25, 0), P.stoneDark)
	block(m, "Dais2", Vector3.new(36, 1.5, 22), CFrame.new(0, 2.75, 0), P.stone)
	block(m, "Dais3", Vector3.new(28, 1, 14), CFrame.new(0, 4, 0), P.path)
	-- Arco de piedra: bloques alrededor de un anillo (en el plano XY, se ve desde los dos lados del pasillo)
	local R, n = 12, 28
	for k = 1, n do
		local a = k / n * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * (R + 2.2), math.sin(a) * (R + 2.2), 0)
		if pos.Y > 3.5 then
			block(m, "Arch", Vector3.new(4.4, 4.4, 5), CFrame.new(pos) * CFrame.Angles(0, 0, a), if k % 2 == 0 then P.stoneDark else P.stone)
		end
	end
	-- Anillo de runas (neón)
	for k = 1, 36 do
		local a = k / 36 * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * R, math.sin(a) * R, 0)
		if pos.Y > 4 then
			block(m, "Rune", Vector3.new(1.4, 1.4, 5.4), CFrame.new(pos) * CFrame.Angles(0, 0, a), P.magic, { neon = true, noCollide = true })
		end
	end
	-- Pilares a los lados con cristales encima
	for _, sx in { -1, 1 } do
		block(m, "Pillar", Vector3.new(5, 22, 5), CFrame.new(sx * 19, 15, 0), P.stoneDark)
		block(m, "PillarCap", Vector3.new(7, 2, 7), CFrame.new(sx * 19, 27, 0), P.stoneLight)
		crystal(m, CFrame.new(sx * 19, 28, 0), P.magic, 1)
	end
	-- Membrana
	local membrane = block(m, "Membrane", Vector3.new(0.6, R * 2 - 1, R * 2 - 1), CFrame.new(c) * CFrame.Angles(0, math.rad(90), 0), P.magic, { neon = true, noCollide = true, shape = Enum.PartType.Cylinder, transparency = 0.35 })
	light(membrane, P.magic, 50, 3)
	local att = Instance.new("Attachment")
	att.Parent = membrane
	local pe = Instance.new("ParticleEmitter")
	pe.Rate = 30
	pe.Lifetime = NumberRange.new(1.5, 2.5)
	pe.Speed = NumberRange.new(1, 3)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 0) })
	pe.Color = ColorSequence.new(P.magic, P.cyan)
	pe.LightEmission = 1
	pe.Parent = att
	m.PrimaryPart = membrane

	-- Cartel flotante
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(320, 80)
	bb.StudsOffsetWorldSpace = Vector3.new(0, R + 6, 0)
	bb.MaxDistance = 250
	bb.Parent = membrane
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "PORTAL"
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 3.7
	st.LineJoinMode = Enum.LineJoinMode.Bevel
	st.Parent = t
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(hex("ff2bd6"), hex("a800ff"))
	g.Parent = t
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
	-- Plataforma circular escalonada
	block(m, "Floor1", Vector3.new(1.5, 40, 40), CFrame.new(b + Vector3.new(0, 0.75, 0)) * CFrame.Angles(0, 0, math.rad(90)), P.stoneDark, { shape = Enum.PartType.Cylinder })
	block(m, "Floor2", Vector3.new(1, 30, 30), CFrame.new(b + Vector3.new(0, 1.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), P.roof, { shape = Enum.PartType.Cylinder })
	-- Círculo de lectura (donde hay que ponerse)
	local circle = block(m, "ReadCircle", Vector3.new(0.3, 22, 22), CFrame.new(b + Vector3.new(0, 2.45, 6)) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { neon = true, noCollide = true, shape = Enum.PartType.Cylinder, transparency = 0.5 })
	circle.CanQuery = false
	-- Atril
	block(m, "LecternBase", Vector3.new(4, 1, 4), CFrame.new(b + Vector3.new(0, 2.9, -4)), P.woodDark)
	block(m, "LecternPost", Vector3.new(1.6, 4, 1.6), CFrame.new(b + Vector3.new(0, 5.4, -4)), P.wood)
	block(m, "LecternTop", Vector3.new(5, 0.8, 3.5), CFrame.new(b + Vector3.new(0, 7.6, -4)) * CFrame.Angles(math.rad(-25), 0, 0), P.woodDark)
	-- Libro abierto flotando (tapas + páginas) con brillo
	local book = Instance.new("Model")
	book.Name = "Book"
	local bc = CFrame.new(b + Vector3.new(0, 10, -4)) * CFrame.Angles(math.rad(-25), 0, 0)
	block(book, "CoverL", Vector3.new(2.6, 0.4, 3.4), bc * CFrame.new(-1.35, 0, 0) * CFrame.Angles(0, 0, math.rad(-8)), hex("8a00f0"))
	block(book, "CoverR", Vector3.new(2.6, 0.4, 3.4), bc * CFrame.new(1.35, 0, 0) * CFrame.Angles(0, 0, math.rad(8)), hex("8a00f0"))
	local pages = block(book, "Pages", Vector3.new(4.8, 0.3, 3), bc * CFrame.new(0, 0.3, 0), hex("fff6d0"), { neon = true, noCollide = true })
	light(pages, P.gold, 24, 2.5)
	book.PrimaryPart = pages
	book.Parent = m
	-- Estanterías voxel en semicírculo detrás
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

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(320, 80)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
	bb.MaxDistance = 250
	bb.Parent = pages
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "GRIMORIO"
	t.TextScaled = true
	t.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	t.TextColor3 = Color3.new(1, 1, 1)
	t.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 3.7
	st.LineJoinMode = Enum.LineJoinMode.Bevel
	st.Parent = t
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(hex("ffe600"), hex("ff8a00"))
	g.Parent = t
	m.Parent = map
	return m
end

----------------------------------------------------------------------
-- Recintos de los jugadores
----------------------------------------------------------------------
local INCUBATOR_SPOTS = {} -- local (x, z): 2 filas de 4 cerca de la entrada
for row = 0, 1 do
	for col = 0, 3 do
		table.insert(INCUBATOR_SPOTS, Vector3.new(-21 + col * 14, 0, -16 + row * 11))
	end
end
local PEDESTAL_SPOTS = {} -- 3 filas de 5 al fondo
for row = 0, 2 do
	for col = 0, 4 do
		table.insert(PEDESTAL_SPOTS, Vector3.new(-24 + col * 12, 0, 8 + row * 10))
	end
end
MapBuilder.IncubatorSpots = INCUBATOR_SPOTS
MapBuilder.PedestalSpots = PEDESTAL_SPOTS

local function buildPlot(index: number, cf: CFrame): Model
	-- cf mira hacia el pasillo: -Z local = entrada
	local m = Instance.new("Model")
	m.Name = "Plot" .. index
	local floor = block(m, "Floor", Vector3.new(PLOT_W, 1, PLOT_D), cf * CFrame.new(0, 0.5, 0), P.grass)
	m.PrimaryPart = floor
	-- Hierba a cuadros (dos tonos), como un prado cuidado
	local TX, TZ = 4, 5
	for ix = 0, TX - 1 do
		for iz = 0, TZ - 1 do
			if (ix + iz) % 2 == 0 then
				local tw, td = PLOT_W / TX, PLOT_D / TZ
				local t = block(m, "Tile", Vector3.new(tw, 0.1, td), cf * CFrame.new(-PLOT_W / 2 + tw * (ix + 0.5), 1.02, -PLOT_D / 2 + td * (iz + 0.5)), P.grassDark)
				t.CanCollide = false
				t.CanQuery = false
			end
		end
	end
	-- Camino de la entrada
	block(m, "Path", Vector3.new(8, 1.2, PLOT_D - 4), cf * CFrame.new(0, 0.6, 0), P.stoneLight)

	-- Valla de madera: postes cada ~6 studs y dos travesaños; postes gordos con remate en las esquinas
	local function fence(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 6))
		local dir = (b - a).Unit
		for k = 0, n do
			local pt = a + dir * (len * k / n)
			local corner = k == 0 or k == n
			local ph = if corner then 6.4 else 5
			local w = if corner then 1.8 else 1.1
			block(m, "Post", Vector3.new(w, ph, w), cf * CFrame.new(pt + Vector3.new(0, 1 + ph / 2, 0)), P.woodDark)
			if corner then
				block(m, "PostCap", Vector3.new(w + 0.6, 0.6, w + 0.6), cf * CFrame.new(pt + Vector3.new(0, 1 + ph + 0.3, 0)), P.wood)
			end
		end
		local mid = (a + b) / 2
		for _, y in { 2.6, 4.6 } do
			block(m, "Rail", Vector3.new(0.6, 0.8, len), cf * CFrame.lookAt(mid + Vector3.new(0, y, 0), b + Vector3.new(0, y, 0)), P.wood)
		end
	end
	local hx, hz = PLOT_W / 2 - 1, PLOT_D / 2 - 1
	fence(Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, hz))
	fence(Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-10.5, 0, -hz))
	fence(Vector3.new(10.5, 0, -hz), Vector3.new(hx, 0, -hz))

	-- Plataforma de COBRO: el dinero de tus criaturas se acumula aquí; písala para cobrar
	local padCf = cf * CFrame.new(20, 1, -26)
	local collect = block(m, "CollectPad", Vector3.new(0.8, 7, 7), padCf * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { shape = Enum.PartType.Cylinder })
	collect.Material = Enum.Material.SmoothPlastic
	block(m, "CollectRim", Vector3.new(0.6, 8.4, 8.4), padCf * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), hex("b07800"), { shape = Enum.PartType.Cylinder })
	for k = 0, 15 do
		if k % 2 == 0 then
			local a = k / 16 * math.pi * 2
			local d = block(m, "Dash", Vector3.new(0.2, 0.3, 2), padCf * CFrame.new(math.cos(a) * 6.2, 0.1, math.sin(a) * 6.2) * CFrame.Angles(0, -a, 0), hex("ffffff"))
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
	-- Arco de entrada con cartel del dueño
	for _, x in { -9, 9 } do
		block(m, "GatePost", Vector3.new(2.4, 16, 2.4), cf * CFrame.new(x, 9, -PLOT_D / 2 + 1), P.woodDark)
	end
	block(m, "GateBeam", Vector3.new(22, 2, 3), cf * CFrame.new(0, 17.5, -PLOT_D / 2 + 1), P.roof)
	local sign = block(m, "Sign", Vector3.new(16, 4.4, 0.8), cf * CFrame.new(0, 14, -PLOT_D / 2 + 0.2), hex("fff6d0"))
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
	owner.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	owner.TextColor3 = hex("8a00f0")
	owner.Parent = sg

	-- Incubadoras (se encienden según las que tengas)
	local incs = Instance.new("Folder")
	incs.Name = "Incubators"
	incs.Parent = m
	for i, spot in INCUBATOR_SPOTS do
		local base = cf * CFrame.new(spot)
		local inc = Instance.new("Model")
		inc.Name = "Inc" .. i
		local pad = block(inc, "Pad", Vector3.new(1, 8, 8), base * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), P.stoneDark, { shape = Enum.PartType.Cylinder })
		block(inc, "Ring", Vector3.new(0.4, 7, 7), base * CFrame.new(0, 2.1, 0) * CFrame.Angles(0, 0, math.rad(90)), P.stoneDark, { neon = true, noCollide = true, shape = Enum.PartType.Cylinder })
		for k = 0, 3 do
			local a = k * math.pi / 2 + math.pi / 4
			block(inc, "Claw", Vector3.new(1, 3.6, 1), base * CFrame.new(math.cos(a) * 3, 3.4, math.sin(a) * 3) * CFrame.Angles(math.sin(a) * 0.35, 0, -math.cos(a) * 0.35), P.wood)
		end
		inc.PrimaryPart = pad
		inc:SetAttribute("Index", i)
		inc.Parent = incs
	end

	-- Pedestales (se rellenan con tus mejores criaturas)
	local display = Instance.new("Folder")
	display.Name = "Display"
	display.Parent = m

	-- Decoración: un árbol en cada esquina del fondo
	tree(m, cf * CFrame.new(-PLOT_W / 2 + 7, 1, PLOT_D / 2 - 7), 0.7)
	tree(m, cf * CFrame.new(PLOT_W / 2 - 7, 1, PLOT_D / 2 - 7), 0.7)

	-- Punto de aparición: en la entrada, mirando al pasillo (al portal)
	local spawn = block(m, "SpawnPoint", Vector3.new(4, 1, 4), cf * CFrame.new(0, 1.5, -PLOT_D / 2 + 6), P.gold, { noCollide = true, transparency = 1 })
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
			local cf = CFrame.lookAt(center, Vector3.new(0, 0, z)) -- LookVector hacia el pasillo
			-- lookAt mira hacia -Z local, que es la entrada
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

	-- Iluminación: atardecer mágico
	Lighting.ClockTime = 17.2
	Lighting.Brightness = 2.2
	Lighting.Ambient = hex("5a4a7a")
	Lighting.OutdoorAmbient = hex("8a7ab0")
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.3
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local a = Instance.new("Atmosphere")
		a.Density = 0.32
		a.Color = hex("c8a8ff")
		a.Decay = hex("6a4ab0")
		a.Glare = 0.3
		a.Haze = 1.4
		a.Parent = Lighting
	end
	if not Lighting:FindFirstChild("MagicBloom") then
		local b = Instance.new("BloomEffect")
		b.Name = "MagicBloom"
		b.Intensity = 0.35
		b.Size = 28
		b.Threshold = 2.2
		b.Parent = Lighting
	end

	return { plots = plots, portal = portal, library = library }
end

return MapBuilder
