--!strict
-- Genera el mapa en tiempo de ejecución, en piezas con STUDS y colores muy vivos:
--   · Prado a cuadros verde chillón, cerrado por acantilados de tierra a cuadros con borde de hierba.
--   · Un pasillo central común (camino naranja a cuadros) con el PORTAL en el medio y el
--     GRIMORIO al fondo norte.
--   · 4 recintos a cada lado, abiertos al pasillo: valla de madera, nidos para los huevos,
--     prado donde pasean las criaturas y plataforma de cobro.

local Lighting = game:GetService("Lighting")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local ReadingRig = require(Shared.ReadingRig)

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

-- Matas de hierba
local function bush(parent: Instance, base: CFrame, s: number)
	block(parent, "Bush", Vector3.new(4, 2.4, 4) * s, base * CFrame.new(0, 1.2 * s, 0), P.leafDark)
	block(parent, "BushTop", Vector3.new(3, 1.6, 3) * s, base * CFrame.new(0.3 * s, 2.8 * s, 0), P.leafA)
end

----------------------------------------------------------------------
-- Dimensiones
----------------------------------------------------------------------
local CORRIDOR_W = 74 -- ancho del pasillo central (eje X)
local LENGTH = 430 -- largo del pasillo (eje Z)
local PLOT_W, PLOT_D = 66, 76 -- recinto: ancho a lo largo del pasillo, fondo hacia fuera
local PLOT_Z = { -135, 0, 135 } -- 3 por lado = 6 jugadores por servidor, bien separados
local OUTER_X = CORRIDOR_W / 2 + PLOT_D + 4

MapBuilder.PortalPosition = Vector3.new(0, 15, 0)
-- tiendas del pasillo: una pareja (VENDER + VARITAS) a cada lado del portal, en el centro del
-- pasillo (como estaba el libro al principio), mirando al portal. Van en el hueco entre recintos
-- para no tapar las máquinas de lectura ni los carteles.
MapBuilder.Stalls = {
	Sell = { Vector3.new(-10, 0, -67), Vector3.new(10, 0, 67) },
	Wand = { Vector3.new(10, 0, -67), Vector3.new(-10, 0, 67) },
}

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
	for tier = 1, 1 do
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
				for _ = 1, 1 do
					local dz = rng:NextNumber(-seg / 2 + 1.5, seg / 2 - 1.5)
					local dh = rng:NextInteger(2, 5)
					local w = rng:NextInteger(2, 4)
					local face = cf * CFrame.new(0, 0, dz)
					local drip = block(parent, "Drip", Vector3.new(1.2, dh, w), face * CFrame.new(0, h - dh / 2 + 0.2, 0) + inward * (depth / 2 + 0.6), if rng:NextNumber() < 0.5 then P.grassLip else P.grassLipDark)
					drip.CanCollide = false
				end
			end
			-- árboles sobre las terrazas
			if rng:NextNumber() < 0.15 then
				tree(parent, cf * CFrame.new(0, h + 2.4, 0), rng:NextNumber(0.6, 0.9))
			elseif rng:NextNumber() < 0.1 then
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
		block(map, "PathEdge", Vector3.new(1, 0.7, LENGTH - 8), CFrame.new(sx * (pathW / 2 + 0.5), 0.35, 0), P.pathEdge)
	end
	-- Acantilados que cierran el mapa
	local rng = Random.new(42)
	local zN, zS = -LENGTH / 2 - 10, LENGTH / 2 + 10
	local xW, xE = -W / 2, W / 2
	cliff(map, Vector3.new(xW, 0, zN), Vector3.new(xW, 0, zS), Vector3.new(1, 0, 0), rng)
	cliff(map, Vector3.new(xE, 0, zS), Vector3.new(xE, 0, zN), Vector3.new(-1, 0, 0), rng)
	cliff(map, Vector3.new(xE, 0, zN), Vector3.new(xW, 0, zN), Vector3.new(0, 0, 1), rng)
	cliff(map, Vector3.new(xW, 0, zS), Vector3.new(xE, 0, zS), Vector3.new(0, 0, -1), rng)
	-- Árboles en los huecos entre recintos
	for _, z in { -200, -67, 67, 200 } do
		for _, sx in { -1, 1 } do
			tree(map, CFrame.new(sx * (CORRIDOR_W / 2 + PLOT_D / 2 + 2), 0, z), 0.9)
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
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- siempre cargado (los efectos lo buscan)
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
	-- corona exterior: segundo arco escalonado con piezas doradas
	for k = 1, 22 do
		local a = k / 22 * math.pi * 2
		local pos = c + Vector3.new(math.cos(a) * (R + 6.4), math.sin(a) * (R + 6.4), 0)
		if pos.Y > 6 then
			block(m, "Crown", Vector3.new(3.4, 3.4, 3.6), CFrame.new(pos) * CFrame.Angles(0, 0, a), if k % 2 == 0 then P.gold else P.roof)
			if k % 2 == 0 then
				block(m, "Spike", Vector3.new(1.6, 3, 1.6), CFrame.new(pos + (pos - c).Unit * 2.6) * CFrame.Angles(0, 0, a - math.pi / 2), P.gold)
			end
		end
	end
	-- piedra clave con gema gigante
	block(m, "Keystone", Vector3.new(7, 7, 6), CFrame.new(c + Vector3.new(0, R + 6.6, 0)) * CFrame.Angles(0, 0, math.rad(45)), P.stoneDark)
	local gem = block(m, "KeyGem", Vector3.new(4, 4, 6.6), CFrame.new(c + Vector3.new(0, R + 6.6, 0)) * CFrame.Angles(0, 0, math.rad(45)), P.cyan, { neon = true, noCollide = true })
	light(gem, P.cyan, 30, 2)
	-- obeliscos (dos por lado) con bandas de luz y cristal arriba
	for _, sx in { -1, 1 } do
		for _, off in { 0, 9 } do
			local x = sx * (20 + off)
			local h = if off == 0 then 24 else 16
			block(m, "ObeliskBase", Vector3.new(7, 2, 7), CFrame.new(x, 1, 0), P.stoneDark)
			block(m, "Obelisk", Vector3.new(5, h, 5), CFrame.new(x, 2 + h / 2, 0), if off == 0 then P.stone else P.stoneDark)
			for b = 1, 3 do
				block(m, "Band", Vector3.new(5.3, 0.8, 5.3), CFrame.new(x, 2 + h * b / 4, 0), P.magic, { neon = true, noCollide = true })
			end
			block(m, "ObeliskCap", Vector3.new(7, 2, 7), CFrame.new(x, 3 + h, 0), P.gold)
			crystal(m, CFrame.new(x, 4 + h, 0), if off == 0 then P.magic else P.cyan, if off == 0 then 1.2 else 0.9)
		end
	end
	-- círculo de runas en el suelo alrededor del portal
	for k = 1, 40 do
		local a = k / 40 * math.pi * 2
		local tile = block(m, "FloorRune", Vector3.new(2.6, 0.3, 1.2), CFrame.new(math.cos(a) * 25, 0.6, math.sin(a) * 25) * CFrame.Angles(0, -a, 0), if k % 2 == 0 then P.magic else P.cyan, { neon = true, noCollide = true })
		tile.CanQuery = false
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
-- Recintos de los jugadores (coordenadas locales: -Z = entrada al pasillo)
----------------------------------------------------------------------
local EGG_SPOTS = {} -- nidos: 2 filas de 4 a la izquierda de la entrada
for row = 0, 1 do
	for col = 0, 3 do
		table.insert(EGG_SPOTS, Vector3.new(-26 + col * 6.2, 0, -14 + row * 8))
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

----------------------------------------------------------------------
-- Máquina de lectura de cada recinto: está DELANTE del recinto, en el pasillo. Es uno de los
-- arcos del pack de barras de dominadas (sin la barra), con una silla y un atril con el libro.
-- Cambia de arco cada 5 niveles de lectura (ReadingRig.Tiers).
----------------------------------------------------------------------
MapBuilder.NookLocal = CFrame.new(20, 0, -PLOT_D / 2 - 8.5)
MapBuilder.NookTiers = ReadingRig.Tiers

function MapBuilder.nookTier(bookLevel: number): number
	return math.clamp(math.floor(bookLevel / 5) + 1, 1, #ReadingRig.Tiers)
end

-- el suelo del recinto en coordenadas locales (y = 0 = suelo del pasillo)
local function plotGround(plot: Model): CFrame
	return (plot.PrimaryPart :: BasePart).CFrame * CFrame.new(0, -0.5, 0)
end

-- Cartel flotante con icono de la GUI + texto, centrados
local function iconBillboard(parent: BasePart, icon: string, text: string, offset: number, color: Color3, maxDist: number?): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(340, 64)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	bb.MaxDistance = maxDist or 120
	bb.Parent = parent
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.fromScale(1, 1)
	row.Parent = bb
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 6)
	lay.Parent = row
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromOffset(58, 58)
	img.Image = Config.Icons[icon] or ""
	img.ScaleType = Enum.ScaleType.Fit
	img.Parent = row
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, 48)
	t.TextSize = 36
	t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	t.TextColor3 = color
	t.Text = text
	t.Parent = row
	local st = Instance.new("UIStroke")
	st.Thickness = 3.5
	st.Parent = t
	return bb
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = Enum.Material.Plastic
	w.Parent = parent
	return w
end

function MapBuilder.buildNook(plot: Model, bookLevel: number)
	local old = plot:FindFirstChild("ReadingNook")
	if old then
		old:Destroy()
	end
	local tier = MapBuilder.nookTier(bookLevel)
	local info = ReadingRig.Tiers[tier]
	local acc = info.accent
	local base = plotGround(plot) * MapBuilder.NookLocal -- -Z = hacia el pasillo
	local m = Instance.new("Model")
	m.Name = "ReadingNook"
	local arch = ReadingRig.build(tier, base, m)
	local c = base * CFrame.new(0, (arch:GetAttribute("FloorY") :: number?) or 1, 0)
	-- silla: mira al pasillo; el atril con el libro queda delante
	local dark = acc:Lerp(Color3.new(0, 0, 0), 0.45)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "ChairLeg", Vector3.new(0.6, 1.2, 0.6), c * CFrame.new(sx * 1.5, 0.6, 1.8 + sz * 1.2), P.woodDark)
		end
		block(m, "ChairArm", Vector3.new(0.6, 0.6, 3), c * CFrame.new(sx * 2.1, 2.9, 1.9), P.wood)
		block(m, "ChairArmPost", Vector3.new(0.6, 1.2, 0.6), c * CFrame.new(sx * 2.1, 2, 0.7), P.wood)
	end
	block(m, "ChairBase", Vector3.new(4.2, 0.6, 3.4), c * CFrame.new(0, 1.5, 1.9), P.woodDark)
	local seat = Instance.new("Seat")
	seat.Name = "Seat"
	seat.Anchored = true
	seat.Size = Vector3.new(3.4, 0.8, 3)
	seat.CFrame = c * CFrame.new(0, 2.2, 1.9)
	seat.Color = acc
	seat.Material = Enum.Material.Plastic
	seat.TopSurface = Enum.SurfaceType.Studs
	seat.CanTouch = false -- solo te sientas con "Sentarse a leer", no al rozarlo
	seat.Parent = m
	block(m, "ChairBack", Vector3.new(4.2, 3.8, 0.7), c * CFrame.new(0, 3.7, 3.6), acc)
	block(m, "ChairBackTop", Vector3.new(4.8, 0.7, 1), c * CFrame.new(0, 5.9, 3.6), P.woodDark)
	block(m, "ChairEmblem", Vector3.new(1.2, 1.2, 0.3), c * CFrame.new(0, 4.2, 3.2) * CFrame.Angles(0, 0, math.rad(45)), P.gold)
	-- atril con el libro abierto (inclinado hacia el lector)
	block(m, "LecternFoot", Vector3.new(2.2, 0.4, 2), c * CFrame.new(0, 0.2, -1.4), P.woodDark)
	block(m, "LecternPost", Vector3.new(0.8, 3, 0.8), c * CFrame.new(0, 1.9, -1.4), P.wood)
	local top = c * CFrame.new(0, 3.5, -1.4) * CFrame.Angles(math.rad(25), 0, 0)
	block(m, "LecternTop", Vector3.new(3.4, 0.4, 2.4), top, P.woodDark)
	block(m, "CoverL", Vector3.new(1.6, 0.25, 2.1), top * CFrame.new(-0.82, 0.3, 0) * CFrame.Angles(0, 0, math.rad(-6)), dark)
	block(m, "CoverR", Vector3.new(1.6, 0.25, 2.1), top * CFrame.new(0.82, 0.3, 0) * CFrame.Angles(0, 0, math.rad(6)), dark)
	local pages = block(m, "Pages", Vector3.new(2.9, 0.2, 1.9), top * CFrame.new(0, 0.48, 0), hex("fff4d8"), { smooth = true, noCollide = true })
	light(pages, acc, 10, 0.8)
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 0.6, 0)
	att.Parent = pages
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = 4
	pe.Lifetime = NumberRange.new(1, 1.6)
	pe.Speed = NumberRange.new(0.6, 1.2)
	pe.SpreadAngle = Vector2.new(30, 30)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	pe.Color = ColorSequence.new(acc)
	pe.LightEmission = 0.6
	pe.Parent = att
	-- cartel encima del arco
	local _, size = arch:GetBoundingBox()
	local anchor = block(m, "TitleAnchor", Vector3.one * 0.2, base * CFrame.new(0, size.Y + 1, 0), acc, { noCollide = true, transparency = 1, smooth = true })
	anchor.CanQuery = false
	iconBillboard(anchor, "book", "LECTURA · " .. info.name:upper(), 1.5, acc:Lerp(Color3.new(1, 1, 1), 0.35), 55)
	m.PrimaryPart = seat
	m:SetAttribute("Tier", tier)
	m.Parent = plot
end

----------------------------------------------------------------------
-- Tiendas pequeñas del pasillo (mostrador + toldo a rayas + cartel con icono)
----------------------------------------------------------------------
local WandModel = require(Shared.WandModel)

local function stall(name: string, title: string, pos: Vector3, face: Vector3, c1: Color3, c2: Color3, icon: string)
	local m = Instance.new("Model")
	m.Name = name .. "Stall"
	local cf = CFrame.lookAt(pos, pos + face) -- -Z = hacia el portal
	block(m, "Floor", Vector3.new(16, 0.6, 12), cf * CFrame.new(0, 0.3, 0), P.woodDark)
	block(m, "FloorTop", Vector3.new(15, 0.3, 11), cf * CFrame.new(0, 0.75, 0), P.wood)
	block(m, "Counter", Vector3.new(13, 3.4, 3), cf * CFrame.new(0, 2.6, -3), P.wood)
	block(m, "CounterTrim", Vector3.new(13.4, 0.6, 3.2), cf * CFrame.new(0, 1.2, -3.05), P.woodDark)
	block(m, "CounterTop", Vector3.new(14, 0.6, 3.6), cf * CFrame.new(0, 4.6, -3), c1)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "Post", Vector3.new(1, 9, 1), cf * CFrame.new(sx * 7, 5, sz * 5), P.woodDark)
		end
	end
	for k = 0, 6 do
		block(m, "Awning", Vector3.new(2.1, 0.6, 13), cf * CFrame.new(-6.3 + k * 2.1, 9.8, 0) * CFrame.Angles(math.rad(-12), 0, 0), if k % 2 == 0 then c1 else c2)
		block(m, "Scallop", Vector3.new(1.4, 0.8, 0.4), cf * CFrame.new(-6.3 + k * 2.1, 10.6, -6.6), if k % 2 == 0 then c1 else c2)
	end
	-- mercancía encima del mostrador
	local onTop = cf * CFrame.new(0, 4.9, -3)
	if name == "Sell" then
		for k, x in { -4.5, -2.5, 3, 5 } do
			for h = 1, 2 + k % 3 do
				block(m, "Coin", Vector3.new(0.5, 1.6, 1.6), onTop * CFrame.new(x, h * 0.5 - 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { shape = Enum.PartType.Cylinder })
			end
		end
		for k = 0, 2 do
			block(m, "Cash", Vector3.new(2, 0.5, 1.2), onTop * CFrame.new(0, 0.25 + k * 0.5, 0) * CFrame.Angles(0, math.rad(k * 12), 0), hex("4cc94a"))
		end
	else
		for k, idx in { 3, 5, 7 } do
			local w = WandModel.build(idx, 0.16, onTop * CFrame.new((k - 2) * 3.6, 0.4, 0) * CFrame.Angles(0, math.rad(30), 0))
			w.Parent = m
			block(m, "Stand", Vector3.new(1.4, 0.4, 1.4), onTop * CFrame.new((k - 2) * 3.6, 0.2, 0), P.woodDark)
		end
	end
	local sign = block(m, "Sign", Vector3.new(12, 3, 0.6), cf * CFrame.new(0, 12.2, -6.4), c1)
	block(m, "SignTrim", Vector3.new(12.6, 3.6, 0.4), cf * CFrame.new(0, 12.2, -6.1), P.woodDark)
	iconBillboard(sign, icon, title, 2.6, Color3.new(1, 1, 1), 160)
	m:SetAttribute("Stall", name)
	m.PrimaryPart = m:FindFirstChild("Counter") :: BasePart
	m.Parent = map
end

----------------------------------------------------------------------
-- Carteles de mejora de cada recinto: FUERA, en el pasillo, junto a la entrada (el de lectura
-- al lado de la máquina). Marco y estrellas cambian con el nivel.
----------------------------------------------------------------------
MapBuilder.SignLocal = {
	book = CFrame.new(32, 0, -PLOT_D / 2 - 4),
	incubator = CFrame.new(-15, 0, -PLOT_D / 2 - 4),
	warmth = CFrame.new(-22.5, 0, -PLOT_D / 2 - 4),
	pedestal = CFrame.new(-30, 0, -PLOT_D / 2 - 4),
}
local SIGN_INFO = {
	book = { name = "LECTURA", icon = "book" },
	incubator = { name = "HUEVOS", icon = "egg" },
	warmth = { name = "CALOR", icon = "fire" },
	pedestal = { name = "PRADO", icon = "leaf" },
}
local SIGN_TIERS = { hex("5fcf4a"), hex("b9b4d8"), hex("3ef0c0"), hex("ffc800"), hex("ff6ad5"), hex("ff5a1f") }

function MapBuilder.signTier(key: string, level: number): number
	local max = (Config.Upgrades[key] and Config.Upgrades[key].maxLevel) or 25
	return math.clamp(math.floor(level / max * 5) + 1, 1, 6)
end

function MapBuilder.buildSign(plot: Model, key: string, level: number)
	local name = "Sign_" .. key
	local old = plot:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local tier = MapBuilder.signTier(key, level)
	local acc = SIGN_TIERS[tier]
	local base = plotGround(plot) * MapBuilder.SignLocal[key] -- -Z = hacia el pasillo
	local m = Instance.new("Model")
	m.Name = name
	-- pedestal de piedra en dos escalones
	block(m, "Plinth", Vector3.new(6.6, 0.8, 3.2), base * CFrame.new(0, 0.4, 0), P.stoneDark)
	block(m, "PlinthTop", Vector3.new(6, 0.5, 2.6), base * CFrame.new(0, 1.05, 0), P.stone)
	-- postes con remate dorado
	for _, sx in { -1, 1 } do
		block(m, "Post", Vector3.new(0.9, 8, 0.9), base * CFrame.new(sx * 2.9, 5.3, 0.4), P.woodDark)
		block(m, "PostCap", Vector3.new(1.3, 0.5, 1.3), base * CFrame.new(sx * 2.9, 9.55, 0.4), P.gold)
	end
	-- tablero con marco del color del nivel
	local board = block(m, "Board", Vector3.new(5, 4.8, 0.4), base * CFrame.new(0, 5.7, 0), hex("fff6e0"), { smooth = true })
	block(m, "FrameT", Vector3.new(5.8, 0.6, 0.8), base * CFrame.new(0, 8.4, 0), acc)
	block(m, "FrameB", Vector3.new(5.8, 0.6, 0.8), base * CFrame.new(0, 3, 0), acc)
	for _, sx in { -1, 1 } do
		block(m, "FrameS", Vector3.new(0.5, 4.8, 0.8), base * CFrame.new(sx * 2.65, 5.7, 0), acc)
	end
	-- tejadito a dos aguas
	local roofCol = acc:Lerp(Color3.new(0, 0, 0), 0.35)
	wedge(m, "RoofF", Vector3.new(7, 1.2, 1.3), base * CFrame.new(0, 9.4, -0.65), roofCol)
	wedge(m, "RoofB", Vector3.new(7, 1.2, 1.3), base * CFrame.new(0, 9.4, 0.65) * CFrame.Angles(0, math.pi, 0), roofCol)
	block(m, "Ridge", Vector3.new(7.2, 0.35, 0.45), base * CFrame.new(0, 10.1, 0), P.gold)
	-- una estrella por nivel de aspecto
	for k = 1, tier do
		block(m, "Star", Vector3.new(0.45, 0.45, 0.2), base * CFrame.new((k - (tier + 1) / 2) * 0.75, 8.4, -0.45), hex("fff2a0"), { neon = true, noCollide = true })
	end
	local sg = Instance.new("SurfaceGui")
	sg.Name = "Gui"
	sg.Face = Enum.NormalId.Front
	sg.CanvasSize = Vector2.new(250, 240)
	sg.LightInfluence = 0
	sg.Parent = board
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 6)
	icon.Size = UDim2.fromOffset(92, 92)
	icon.Image = Config.Icons[SIGN_INFO[key].icon]
	icon.Parent = sg
	local function line(txt: string, y: number, h: number, col: Color3, strokeCol: Color3?)
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -10, 0, h)
		t.Position = UDim2.fromOffset(5, y)
		t.BackgroundTransparency = 1
		t.TextScaled = true
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
		t.TextColor3 = col
		t.Text = txt
		t.Parent = sg
		if strokeCol then
			local st = Instance.new("UIStroke")
			st.Thickness = 2
			st.Color = strokeCol
			st.Parent = t
		end
		return t
	end
	line(SIGN_INFO[key].name, 100, 44, hex("4a2a10"))
	line("Nivel " .. level, 146, 34, acc:Lerp(Color3.new(0, 0, 0), 0.4))
	local pill = Instance.new("Frame")
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.new(0.5, 0, 0, 186)
	pill.Size = UDim2.fromOffset(170, 44)
	pill.BackgroundColor3 = hex("4cc94a")
	pill.Parent = sg
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 12)
	pc.Parent = pill
	local ps = Instance.new("UIStroke")
	ps.Thickness = 3
	ps.Color = hex("1f6b1f")
	ps.Parent = pill
	local pt = Instance.new("TextLabel")
	pt.BackgroundTransparency = 1
	pt.Size = UDim2.fromScale(1, 1)
	pt.TextScaled = true
	pt.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	pt.TextColor3 = Color3.new(1, 1, 1)
	pt.Text = "MEJORAR"
	pt.Parent = pill
	local pst = Instance.new("UIStroke")
	pst.Thickness = 2
	pst.Parent = pt
	board:SetAttribute("Upgrade", key)
	m:SetAttribute("Upgrade", key)
	m.PrimaryPart = board
	m.Parent = plot
end

function MapBuilder.buildSigns(plot: Model, levels: { [string]: number })
	for key in MapBuilder.SignLocal do
		MapBuilder.buildSign(plot, key, levels[key] or 0)
	end
end

local function buildPlot(index: number, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Plot" .. index
	-- suelo liso de un color (dentro no hay nada: ahí van tus huevos y tus criaturas)
	local floor = block(m, "Floor", Vector3.new(PLOT_W, 1, PLOT_D), cf * CFrame.new(0, 0.5, 0), P.grassA)
	m.PrimaryPart = floor
	m:SetAttribute("Meadow", Vector3.new(0, 0, 0))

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

	local eggs = Instance.new("Folder")
	eggs.Name = "Eggs"
	eggs.Parent = m
	local display = Instance.new("Folder")
	display.Name = "Display"
	display.Parent = m

	-- Punto de aparición: en la entrada, mirando al pasillo
	local spawn = block(m, "SpawnPoint", Vector3.new(4, 1, 4), cf * CFrame.new(0, 1.5, -PLOT_D / 2 + 6), P.gold, { noCollide = true, transparency = 1, smooth = true })
	spawn.CanQuery = false
	spawn.CanTouch = false

	m:SetAttribute("Index", index)
	return m
end

function MapBuilder.build(): { plots: { Model }, portal: Model }
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	-- la base gris de la plantilla de Roblox está a la misma altura que el césped (parpadea)
	for _, name in { "Baseplate", "SpawnLocation" } do
		local o = workspace:FindFirstChild(name)
		if o then
			o:Destroy()
		end
	end
	map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	buildGround()
	local portal = buildPortal()
	-- tiendas: mirando al portal
	for _, pos in MapBuilder.Stalls.Sell do
		stall("Sell", "VENDER", pos, Vector3.new(0, 0, -math.sign(pos.Z)), P.red, P.white, "sell")
	end
	for _, pos in MapBuilder.Stalls.Wand do
		stall("Wand", "VARITAS", pos, Vector3.new(0, 0, -math.sign(pos.Z)), hex("8a3cff"), P.white, "portal")
	end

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

	-- Iluminación y cielo: tarde soleada con nubes de verdad (Terrain.Clouds), sol cálido y
	-- un azul limpio que se aclara hacia el horizonte (Atmosphere)
	Lighting.ClockTime = 15.2
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.6
	Lighting.Ambient = hex("7a7f9a")
	Lighting.OutdoorAmbient = hex("9aa4c4")
	Lighting.ColorShift_Top = hex("fff1d6")
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.3
	Lighting.GlobalShadows = true
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then
		sky = Instance.new("Sky")
		;(sky :: Sky).Parent = Lighting
	end
	;(sky :: Sky).SunAngularSize = 14
	;(sky :: Sky).MoonAngularSize = 8
	;(sky :: Sky).StarCount = 1500
	;(sky :: Sky).CelestialBodiesShown = true
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if not clouds then
		clouds = Instance.new("Clouds")
		;(clouds :: Clouds).Parent = workspace.Terrain
	end
	;(clouds :: Clouds).Cover = 0.62
	;(clouds :: Clouds).Density = 0.55
	;(clouds :: Clouds).Color = hex("ffffff")
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atm then
		atm = Instance.new("Atmosphere")
		atm.Parent = Lighting
	end
	local a = atm :: Atmosphere
	a.Density = 0.28
	a.Offset = 0.12
	a.Color = hex("bfe2ff")
	a.Decay = hex("6fa8ff")
	a.Glare = 0.35
	a.Haze = 1.2
	for _, e in Lighting:GetChildren() do
		if e:IsA("DepthOfFieldEffect") then
			e.Enabled = false
		end
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity = 0.04
		rays.Spread = 0.6
	end
	for _, e in Lighting:GetChildren() do
		if e:IsA("BloomEffect") and e.Name ~= "MagicBloom" then
			e.Enabled = false -- el bloom de la plantilla satura demasiado
		end
	end
	local bloom = Lighting:FindFirstChild("MagicBloom") :: BloomEffect?
	if not bloom then
		bloom = Instance.new("BloomEffect")
		;(bloom :: BloomEffect).Name = "MagicBloom"
		;(bloom :: BloomEffect).Parent = Lighting
	end
	;(bloom :: BloomEffect).Intensity = 0.12
	;(bloom :: BloomEffect).Size = 18
	;(bloom :: BloomEffect).Threshold = 3
	local cc = Lighting:FindFirstChild("Vivid") :: ColorCorrectionEffect?
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		;(cc :: ColorCorrectionEffect).Name = "Vivid"
		;(cc :: ColorCorrectionEffect).Parent = Lighting
	end
	;(cc :: ColorCorrectionEffect).Saturation = 0.1
	;(cc :: ColorCorrectionEffect).Contrast = 0.05

	for _, plot in plots do
		MapBuilder.buildNook(plot, 0)
		MapBuilder.buildSigns(plot, {})
	end
	return { plots = plots, portal = portal }
end

return MapBuilder
