--!strict
-- Genera el mapa en tiempo de ejecución, en piezas con studs:
--   · ZONA DE RECINTOS: un solo suelo liso, 3 recintos a cada lado de un pasillo, muros
--     limpios alrededor. Delante de cada recinto, su máquina de lectura y sus carteles.
--   · Junto a la LÍNEA DE LANZAMIENTO (norte): las tiendas VENDER y VARITAS y la ruleta.
--   · Detrás de la línea: el PASADIZO MÁGICO y, al fondo, el PORTAL.
-- El plano está en Config.Layout.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local ReadingRig = require(Shared.ReadingRig)
local PortalModel = require(Shared.PortalModel)
local WandModel = require(Shared.WandModel)

local MapBuilder = {}

local map: Folder
local hex = Color3.fromHex
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")

local L = Config.Layout
local GY = L.groundY
local PLOT_W, PLOT_D = L.plotW, L.plotD

-- Paleta
local P = {
	grass = hex("7ed957"), grassDark = hex("58ad3c"), under = hex("6cc04a"),
	wallA = hex("b9a6e0"), wallB = hex("ad99d6"), wallBase = hex("8a76b8"), lip = hex("f6d675"),
	wood = hex("c98a40"), woodDark = hex("8a5424"),
	passFloor = hex("342a62"), passFloorB = hex("3c316e"), passWall = hex("2a2252"), passWallB = hex("31285c"),
	stone = hex("5a5190"), stoneDark = hex("2e2850"),
	gold = hex("ffc94a"), magic = hex("b56bff"), cyan = hex("62e8ff"), pink = hex("ff6ac8"),
	slate = hex("232842"), slateHi = hex("353c61"), white = hex("ffffff"), red = hex("f4465a"),
}
-- Color de la valla de cada recinto
local PLOT_COLORS = { hex("ff7a6b"), hex("4fb8ff"), hex("ffd04a"), hex("5fd6a0"), hex("b78cff"), hex("ff8fc8") }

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

local function textLabel(parent: Instance, props: { [string]: any }, strokeT: number?): TextLabel
	local t = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), FontFace = FONT, TextScaled = true, TextColor3 = WHITE }, parent)
	for k, v in props do
		(t :: any)[k] = v
	end
	if strokeT ~= 0 then
		new("UIStroke", { Thickness = strokeT or 3, Color = BLACK }, t)
	end
	return t
end

-- Cartel flotante: solo texto, limpio
local function floating(parent: BasePart, text: string, color: Color3, offset: number, height: number, maxDist: number): BillboardGui
	local bb = new("BillboardGui", {
		Size = UDim2.new(0, 320, 0, height), StudsOffsetWorldSpace = Vector3.new(0, offset, 0),
		MaxDistance = maxDist, LightInfluence = 0,
	}, parent)
	textLabel(bb, { Text = text, TextColor3 = color }, 3)
	return bb
end

local function invisible(parent: Instance, name: string, pos: Vector3): Part
	local p = block(parent, name, Vector3.one * 0.2, CFrame.new(pos), WHITE, { noCollide = true, transparency = 1, smooth = true })
	p.CanQuery = false
	p.CanTouch = false
	return p
end

----------------------------------------------------------------------
-- Datos que usan los servicios
----------------------------------------------------------------------
MapBuilder.PortalPosition = L.portal
MapBuilder.Stalls = L.stalls

local EGG_SPOTS = {} -- sitios por defecto para huevos sin posición guardada
for row = 0, 1 do
	for col = 0, 3 do
		table.insert(EGG_SPOTS, Vector3.new(-26 + col * 6.2, 0, -14 + row * 8))
	end
end
local MEADOW_SPOTS = {} -- dónde aparece cada criatura (luego pasean)
for row = 0, 2 do
	for col = 0, 4 do
		table.insert(MEADOW_SPOTS, Vector3.new(-22 + col * 11, 0, 2 + row * 10))
	end
end
MapBuilder.EggSpots = EGG_SPOTS
MapBuilder.MeadowSpots = MEADOW_SPOTS
MapBuilder.Meadow = { -26, 26, -6, 30 }

----------------------------------------------------------------------
-- Suelo y muros de la zona de recintos
----------------------------------------------------------------------
local WALL_H = 24

-- Muro de bloques a cuadros en dos tonos, con zócalo y remate dorado. a y b en el plano XZ.
local function wall(parent: Instance, a: Vector3, b: Vector3, h: number, colA: Color3, colB: Color3, base: Color3, lip: Color3, thick: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local dir = (b - a).Unit
	local n = math.max(1, math.floor(len / 12 + 0.5))
	local seg = len / n
	for j = 0, n - 1 do
		local mid = a + dir * (seg * (j + 0.5))
		local cf = CFrame.lookAt(Vector3.new(mid.X, GY, mid.Z), Vector3.new(mid.X, GY, mid.Z) + dir)
		local rows = 2
		for r = 0, rows - 1 do
			local rh = (h - 3) / rows
			block(parent, "Wall", Vector3.new(thick, rh, seg), cf * CFrame.new(0, 3 + rh * (r + 0.5), 0), if (j + r) % 2 == 0 then colA else colB)
		end
		block(parent, "WallBase", Vector3.new(thick + 1, 3, seg), cf * CFrame.new(0, 1.5, 0), base)
		block(parent, "WallLip", Vector3.new(thick + 1.6, 1.6, seg), cf * CFrame.new(0, h + 0.8, 0), lip)
	end
end

local function buildGround()
	local depth = L.southZ - L.passEndZ + 200
	local midZ = (L.southZ + L.passEndZ) / 2
	-- terreno exterior (para que desde arriba nunca se vea el vacío)
	block(map, "Outside", Vector3.new(2048, 4, math.max(2048, depth + 900)), CFrame.new(0, -4, midZ), P.grassDark)
	-- EL suelo: una sola pieza lisa, igual dentro y fuera de los recintos
	block(map, "Ground", Vector3.new(L.wallX * 2, 4, L.southZ - L.castZ), CFrame.new(0, GY - 2, (L.southZ + L.castZ) / 2), P.grass)
	-- muros
	local x, s, c, w = L.wallX, L.southZ, L.castZ, L.passHalfW
	local function side(a: Vector3, b: Vector3)
		wall(map, a, b, WALL_H, P.wallA, P.wallB, P.wallBase, P.lip, 6)
	end
	side(Vector3.new(-x - 3, 0, c), Vector3.new(-x - 3, 0, s))
	side(Vector3.new(x + 3, 0, s), Vector3.new(x + 3, 0, c))
	side(Vector3.new(x + 6, 0, s + 3), Vector3.new(-x - 6, 0, s + 3))
	side(Vector3.new(-x - 6, 0, c - 3), Vector3.new(-w - 6, 0, c - 3))
	side(Vector3.new(w + 6, 0, c - 3), Vector3.new(x + 6, 0, c - 3))
end

----------------------------------------------------------------------
-- Línea de lanzamiento
----------------------------------------------------------------------
local function buildCastLine()
	local w = L.passHalfW * 2
	block(map, "CastLine", Vector3.new(w, 0.3, 1.6), CFrame.new(0, GY + 0.1, L.castZ), P.cyan, { neon = true, noCollide = true })
	for _, sx in { -1, 1 } do
		-- mojones a los lados con cristal
		local x = sx * (w / 2 + 2)
		block(map, "Post", Vector3.new(4, 2, 4), CFrame.new(x, GY + 1, L.castZ), P.stoneDark)
		block(map, "Post", Vector3.new(2.6, 6, 2.6), CFrame.new(x, GY + 5, L.castZ), P.stone)
		block(map, "Post", Vector3.new(3.4, 1, 3.4), CFrame.new(x, GY + 8.5, L.castZ), P.gold)
		local gem = block(map, "PostGem", Vector3.new(1.8, 2.8, 1.8), CFrame.new(x, GY + 11, L.castZ) * CFrame.Angles(0, math.rad(45), 0), P.cyan, { neon = true, noCollide = true })
		light(gem, P.cyan, 14, 1)
	end
	-- en la cara de arriba el texto corre a lo largo del eje Z de la pieza: por eso va girada
	local txt = block(map, "CastText", Vector3.new(6, 0.1, w - 6), CFrame.new(0, GY + 0.06, L.castZ + 5) * CFrame.Angles(0, math.rad(-90), 0), P.grass, { noCollide = true, transparency = 1, smooth = true })
	txt.CanQuery = false
	local sg = new("SurfaceGui", { Face = Enum.NormalId.Top, CanvasSize = Vector2.new(840, 120), LightInfluence = 0 }, txt)
	textLabel(sg, { Text = "LÍNEA DE LANZAMIENTO", TextColor3 = hex("eafcff") }, 6)
	-- el nombre del portal flota sobre la línea (sobre el portal, al fondo, no se veía)
	local anchor = invisible(map, "PortalTitle", Vector3.new(0, GY + 28, L.castZ))
	floating(anchor, "PORTAL", hex("f3d6ff"), 0, 60, 480)
end

----------------------------------------------------------------------
-- Pasadizo mágico hasta el portal
----------------------------------------------------------------------
-- libro de hechizos flotando (tapas, páginas y marca)
local function floatingBook(parent: Instance, cf: CFrame, cover: Color3)
	local m = new("Model", { Name = "SpellBook" }, parent)
	for _, sx in { -1, 1 } do
		local half = cf * CFrame.new(sx * 1.5, 0, 0) * CFrame.Angles(0, 0, math.rad(sx * 14))
		block(m, "Cover", Vector3.new(3, 0.5, 4), half, cover)
		block(m, "Pages", Vector3.new(2.6, 0.4, 3.6), half * CFrame.new(0, 0.4, 0), hex("fff2d0"))
		block(m, "Line", Vector3.new(1.6, 0.1, 0.4), half * CFrame.new(0, 0.66, -0.6), cover, { neon = true, noCollide = true })
		block(m, "Line", Vector3.new(1.6, 0.1, 0.4), half * CFrame.new(0, 0.66, 0.6), cover, { neon = true, noCollide = true })
	end
	for _, p in m:GetChildren() do
		(p :: BasePart).CanCollide = false
	end
	m.PrimaryPart = m:FindFirstChild("Cover") :: BasePart
	m:AddTag("Floating")
end

local function crystalCluster(parent: Instance, base: CFrame, color: Color3, s: number)
	block(parent, "Rock", Vector3.new(6, 1.4, 5) * s, base * CFrame.new(0, 0.7 * s, 0), P.stoneDark)
	local spikes = { { 0, 0, 2.2, 7, 0 }, { -1.8, 0.6, 1.5, 4.5, 14 }, { 1.7, -0.4, 1.4, 3.6, -16 }, { 0.6, 1.4, 1, 2.6, -8 } }
	for _, k in spikes do
		local cf = base * CFrame.new(k[1] * s, 1.4 * s, k[2] * s) * CFrame.Angles(0, 0, math.rad(k[5]))
		block(parent, "Shard", Vector3.new(k[3], k[4] * 0.7, k[3]) * s, cf * CFrame.new(0, k[4] * 0.35 * s, 0), color:Lerp(BLACK, 0.2))
		block(parent, "ShardTip", Vector3.new(k[3] * 0.6, k[4] * 0.35, k[3] * 0.6) * s, cf * CFrame.new(0, k[4] * 0.87 * s, 0), color, { neon = true, noCollide = true })
	end
end

local function buildPassage()
	local w, z0, z1 = L.passHalfW, L.castZ, L.passEndZ
	local len = z0 - z1
	block(map, "PassGround", Vector3.new(w * 2, 4, len), CFrame.new(0, GY - 2, (z0 + z1) / 2), P.passFloor)
	-- baldosas y sendero de runas
	for k = 0, math.floor(len / 10) - 1 do
		local z = z0 - 5 - k * 10
		for _, sx in { -1, 1 } do
			if k % 2 == (if sx > 0 then 0 else 1) then
				block(map, "PassTile", Vector3.new(w - 5, 0.1, 10), CFrame.new(sx * (w / 2 + 1.5), GY + 0.02, z), P.passFloorB, { noCollide = true })
			end
		end
		if k >= 1 then
			block(map, "RuneDash", Vector3.new(1.4, 0.15, 4), CFrame.new(0, GY + 0.05, z), if k % 2 == 0 then P.magic else P.cyan, { neon = true, noCollide = true })
			for _, sx in { -1, 1 } do
				block(map, "RuneDot", Vector3.new(1, 0.15, 1), CFrame.new(sx * 3, GY + 0.05, z + 3), P.gold, { neon = true, noCollide = true })
			end
		end
	end
	-- muros altos y oscuros
	for _, sx in { -1, 1 } do
		local x = sx * (w + 3)
		local a, b = Vector3.new(x, 0, z0 - 6), Vector3.new(x, 0, z1 - 6)
		if sx > 0 then
			a, b = b, a
		end
		wall(map, a, b, 34, P.passWall, P.passWallB, P.stoneDark, P.gold, 6)
		-- contrafuertes con cristales y glifos de luz en el muro
		for k = 1, 4 do
			local z = z0 - 12 - (k - 1) * 30
			block(map, "Buttress", Vector3.new(3, 22, 5), CFrame.new(sx * (w - 1), GY + 11, z), P.stone)
			block(map, "ButtressCap", Vector3.new(4, 1.6, 6.4), CFrame.new(sx * (w - 1), GY + 22.8, z), P.gold)
			local col = if k % 2 == 0 then P.magic else P.cyan
			local gem = block(map, "Lamp", Vector3.new(2, 3.4, 2), CFrame.new(sx * (w - 1.4), GY + 26.4, z) * CFrame.Angles(0, math.rad(45), 0), col, { neon = true, noCollide = true })
			light(gem, col, 26, 1.4)
			crystalCluster(map, CFrame.new(sx * (w - 4), GY, z - 14), col, 1)
			-- glifo (dibujo de píxeles)
			local glyph = { "0110", "1001", "1111", "0100", "1010" }
			for r, row in glyph do
				for c = 1, #row do
					if string.sub(row, c, c) == "1" then
						block(map, "Glyph", Vector3.new(0.4, 1.4, 1.4), CFrame.new(sx * (w + 0.1), GY + 18 - r * 1.5, z - 15 + (c - 2.5) * 1.5), col, { neon = true, noCollide = true })
					end
				end
			end
		end
		-- libros flotantes
		for k = 1, 4 do
			local z = z0 - 26 - (k - 1) * 28
			floatingBook(map, CFrame.new(sx * (w - 8 - (k % 2) * 3), GY + 12 + (k % 3) * 4, z) * CFrame.Angles(math.rad(-20), math.rad(sx * 35), 0), if k % 2 == 0 then hex("8a3cff") else hex("d8466e"))
		end
	end
	-- arcos con farol colgante
	for k = 1, 3 do
		local z = z0 - 28 - (k - 1) * 34
		for _, sx in { -1, 1 } do
			block(map, "ArchLeg", Vector3.new(3, 4, 3), CFrame.new(sx * (w - 2), GY + 31, z), P.stoneDark)
			for j = 1, 3 do
				block(map, "ArchStep", Vector3.new(8, 4, 3), CFrame.new(sx * (w - 3 - j * 5.4), GY + 32 + j * 2, z), if j % 2 == 0 then P.stone else P.stoneDark, { noCollide = true })
			end
		end
		block(map, "ArchKey", Vector3.new(8, 3, 3.4), CFrame.new(0, GY + 39, z), P.gold, { noCollide = true })
		block(map, "Chain", Vector3.new(0.5, 6, 0.5), CFrame.new(0, GY + 35, z), P.stoneDark, { noCollide = true })
		local star = block(map, "Star", Vector3.new(2.4, 2.4, 2.4), CFrame.new(0, GY + 31, z) * CFrame.Angles(math.rad(45), 0, math.rad(45)), hex("fff0a8"), { neon = true, noCollide = true })
		light(star, hex("ffe9a0"), 30, 1.2)
	end
	-- fondo detrás del portal con estrellas
	block(map, "PassEnd", Vector3.new(w * 2 + 12, 60, 4), CFrame.new(0, GY + 28, z1 - 8), P.passWall)
	local rng = Random.new(7)
	for _ = 1, 46 do
		local s = rng:NextNumber(0.5, 1.2)
		block(map, "Spark", Vector3.new(s, s, 0.3), CFrame.new(rng:NextNumber(-w, w), GY + rng:NextNumber(3, 55), z1 - 5.8), if rng:NextNumber() < 0.5 then hex("ffffff") else P.cyan, { neon = true, noCollide = true })
	end
	-- polvo mágico en el aire
	local dust = block(map, "Dust", Vector3.new(w * 2 - 6, 1, len - 20), CFrame.new(0, GY + 8, (z0 + z1) / 2), P.magic, { noCollide = true, transparency = 1, smooth = true })
	dust.CanQuery = false
	new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 22, Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(0.5, 1.5), SpreadAngle = Vector2.new(60, 60), LightEmission = 1,
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(P.cyan, P.magic),
	}, dust)
end

local function buildPortal(): Model
	local portal = PortalModel.build(map, CFrame.new(L.portal), L.portalRadius, P.magic, { floor = L.portal.Y - GY, pillars = false })
	local m = portal.model
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- siempre cargado (los efectos lo buscan)
	return m
end

----------------------------------------------------------------------
-- Máquina de lectura (delante de cada recinto): arco del pack de barras + silla + atril
----------------------------------------------------------------------
MapBuilder.NookLocal = CFrame.new(21, 0, -PLOT_D / 2 - 8.5)
MapBuilder.NookTiers = ReadingRig.Tiers

function MapBuilder.nookTier(bookLevel: number): number
	return math.clamp(math.floor(bookLevel / 5) + 1, 1, #ReadingRig.Tiers)
end

-- suelo del recinto en coordenadas locales (y = 0 = suelo)
local function plotGround(plot: Model): CFrame
	return (plot.PrimaryPart :: BasePart).CFrame * CFrame.new(0, 0.5, 0)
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
	local dark = acc:Lerp(BLACK, 0.45)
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
	block(m, "LecternFoot", Vector3.new(2.2, 0.4, 2), c * CFrame.new(0, 0.2, -1.4), P.woodDark)
	block(m, "LecternPost", Vector3.new(0.8, 3, 0.8), c * CFrame.new(0, 1.9, -1.4), P.wood)
	local top = c * CFrame.new(0, 3.5, -1.4) * CFrame.Angles(math.rad(25), 0, 0)
	block(m, "LecternTop", Vector3.new(3.4, 0.4, 2.4), top, P.woodDark)
	block(m, "CoverL", Vector3.new(1.6, 0.25, 2.1), top * CFrame.new(-0.82, 0.3, 0) * CFrame.Angles(0, 0, math.rad(-6)), dark)
	block(m, "CoverR", Vector3.new(1.6, 0.25, 2.1), top * CFrame.new(0.82, 0.3, 0) * CFrame.Angles(0, 0, math.rad(6)), dark)
	local pages = block(m, "Pages", Vector3.new(2.9, 0.2, 1.9), top * CFrame.new(0, 0.48, 0), hex("fff4d8"), { smooth = true, noCollide = true })
	light(pages, acc, 10, 0.8)
	local att = new("Attachment", { Position = Vector3.new(0, 0.6, 0) }, pages)
	new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 4, Lifetime = NumberRange.new(1, 1.6),
		Speed = NumberRange.new(0.6, 1.2), SpreadAngle = Vector2.new(30, 30), LightEmission = 0.6, Color = ColorSequence.new(acc),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) }),
	}, att)
	local _, size = arch:GetBoundingBox()
	local anchor = invisible(m, "TitleAnchor", (base * CFrame.new(0, size.Y + 1.5, 0)).Position)
	floating(anchor, "Lectura", acc:Lerp(WHITE, 0.55), 0, 30, 45)
	m.PrimaryPart = seat
	m:SetAttribute("Tier", tier)
	m.Parent = plot
end

----------------------------------------------------------------------
-- Carteles de mejora: un poste y una pizarra oscura limpia (título, nivel y precio)
----------------------------------------------------------------------
MapBuilder.SignLocal = {
	book = CFrame.new(31, 0, -PLOT_D / 2 - 3),
	incubator = CFrame.new(-16, 0, -PLOT_D / 2 - 3),
	warmth = CFrame.new(-23.5, 0, -PLOT_D / 2 - 3),
	pedestal = CFrame.new(-31, 0, -PLOT_D / 2 - 3),
}
local SIGN_NAMES = { book = "Lectura", incubator = "Huevos", warmth = "Calor", pedestal = "Prado" }
local SIGN_ICONS = { book = "book", incubator = "egg", warmth = "fire", pedestal = "leaf" }

function MapBuilder.buildSign(plot: Model, key: string, level: number)
	local name = "Sign_" .. key
	local old = plot:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local base = plotGround(plot) * MapBuilder.SignLocal[key] -- -Z = hacia el pasillo
	local m = Instance.new("Model")
	m.Name = name
	block(m, "Foot", Vector3.new(2.4, 0.5, 2), base * CFrame.new(0, 0.25, 0), P.slate)
	block(m, "Post", Vector3.new(1, 2.4, 1), base * CFrame.new(0, 1.7, 0), P.slateHi)
	-- pizarra con las esquinas recortadas (dos piezas cruzadas) y canto de color
	block(m, "Slab", Vector3.new(6.6, 4.2, 0.8), base * CFrame.new(0, 5, 0), P.slate)
	block(m, "SlabV", Vector3.new(5.8, 5, 0.8), base * CFrame.new(0, 5, 0), P.slate)
	block(m, "Rim", Vector3.new(5.8, 0.4, 1), base * CFrame.new(0, 7.6, 0), P.slateHi)
	local board = block(m, "Board", Vector3.new(6.2, 4.6, 0.1), base * CFrame.new(0, 5, -0.46), P.slate, { smooth = true, transparency = 1 })
	local sg = new("SurfaceGui", { Name = "Gui", Face = Enum.NormalId.Front, CanvasSize = Vector2.new(310, 230), LightInfluence = 0 }, board)
	local u = Config.Upgrades[key]
	local maxed = level >= u.maxLevel
	new("ImageLabel", { BackgroundTransparency = 1, Image = Config.Icons[SIGN_ICONS[key]], Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(14, 12), ScaleType = Enum.ScaleType.Fit }, sg)
	textLabel(sg, { Text = SIGN_NAMES[key], Size = UDim2.fromOffset(222, 50), Position = UDim2.fromOffset(76, 14), TextXAlignment = Enum.TextXAlignment.Left }, 3)
	textLabel(sg, {
		Name = "Level", Text = if maxed then "Nivel máximo" else "Nivel " .. level .. "  ›  " .. (level + 1),
		Size = UDim2.fromOffset(286, 42), Position = UDim2.fromOffset(12, 84), TextColor3 = hex("7dff6a"),
	}, 3)
	local price = new("Frame", { Name = "Price", Size = UDim2.fromOffset(270, 66), Position = UDim2.fromOffset(20, 146), BackgroundColor3 = if maxed then hex("5a6088") else hex("2fbf5a") }, sg)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, price)
	new("UIStroke", { Thickness = 4, Color = hex("101322") }, price)
	textLabel(price, {
		Text = if maxed then "MÁXIMO" else "$" .. Config.formatNumber(Config.upgradeCost(key, level)),
		Size = UDim2.new(1, -20, 1, -16), Position = UDim2.fromOffset(10, 8),
	}, 3)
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

----------------------------------------------------------------------
-- Recintos (coordenadas locales: -Z = entrada al pasillo). Dentro no hay nada.
----------------------------------------------------------------------
local GATE = 12 -- medio ancho de la entrada

local function buildPlot(index: number, cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Plot" .. index
	-- suelo invisible (solo para saber dónde está el recinto): lo que se ve es el suelo común
	local floor = block(m, "Floor", Vector3.new(PLOT_W, 1, PLOT_D), cf * CFrame.new(0, GY - 0.5, 0), P.grass, { noCollide = true, transparency = 1, smooth = true })
	m.PrimaryPart = floor
	local col = PLOT_COLORS[(index - 1) % #PLOT_COLORS + 1]
	local postCol = col:Lerp(BLACK, 0.3)
	local function post(pt: Vector3, big: boolean)
		local h = if big then 5.2 else 4.2
		local w = if big then 1.8 else 1.2
		block(m, "Post", Vector3.new(w, h, w), cf * CFrame.new(pt + Vector3.new(0, GY + h / 2, 0)), postCol)
		block(m, "Knob", Vector3.new(w + 0.5, 0.5, w + 0.5), cf * CFrame.new(pt + Vector3.new(0, GY + h + 0.25, 0)), col)
		block(m, "KnobTip", Vector3.new(w * 0.55, 0.5, w * 0.55), cf * CFrame.new(pt + Vector3.new(0, GY + h + 0.75, 0)), col:Lerp(WHITE, 0.4))
	end
	local function fence(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 9 + 0.5))
		local dir = (b - a).Unit
		for k = 0, n do
			post(a + dir * (len * k / n), k == 0 or k == n)
		end
		local mid = (a + b) / 2
		local rail = function(y: number, h: number, c: Color3)
			block(m, "Rail", Vector3.new(0.5, h, len), cf * CFrame.lookAt(mid + Vector3.new(0, GY + y, 0), b + Vector3.new(0, GY + y, 0)), c)
		end
		rail(3.4, 0.9, col)
		rail(1.7, 0.5, col:Lerp(WHITE, 0.35))
		-- barrotes cortos entre los dos travesaños
		for k = 1, math.floor(len / 3) - 1 do
			local pt = a + dir * (k * len / math.floor(len / 3))
			block(m, "Picket", Vector3.new(0.4, 1.3, 0.4), cf * CFrame.new(pt + Vector3.new(0, GY + 2.5, 0)), col:Lerp(WHITE, 0.35), { noCollide = true })
		end
	end
	local hx, hz = PLOT_W / 2 - 1, PLOT_D / 2 - 1
	fence(Vector3.new(-hx, 0, hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-hx, 0, hz))
	fence(Vector3.new(hx, 0, -hz), Vector3.new(hx, 0, hz))
	fence(Vector3.new(-hx, 0, -hz), Vector3.new(-GATE, 0, -hz))
	fence(Vector3.new(GATE, 0, -hz), Vector3.new(hx, 0, -hz))

	-- marca del dueño: su cara y su nombre flotando sobre la entrada
	local anchor = invisible(m, "OwnerAnchor", (cf * CFrame.new(0, GY + 13, -hz)).Position)
	local bb = new("BillboardGui", { Name = "OwnerGui", Size = UDim2.fromOffset(150, 110), MaxDistance = 260, LightInfluence = 0, Enabled = false }, anchor)
	local face = new("ImageLabel", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(78, 78), BackgroundColor3 = col }, bb)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, face)
	new("UIStroke", { Thickness = 4, Color = hex("101322") }, face)
	textLabel(bb, { Name = "Owner", Text = "", Position = UDim2.new(0, 0, 0, 82), Size = UDim2.new(1, 0, 0, 26) }, 2.5)

	new("Folder", { Name = "Eggs" }, m)
	new("Folder", { Name = "Display" }, m)

	local spawn = block(m, "SpawnPoint", Vector3.new(4, 1, 4), cf * CFrame.new(0, GY + 0.5, -PLOT_D / 2 + 8), P.gold, { noCollide = true, transparency = 1, smooth = true })
	spawn.CanQuery = false
	spawn.CanTouch = false

	m:SetAttribute("Index", index)
	return m
end

-- Pone (o quita) al dueño sobre la entrada del recinto
function MapBuilder.setOwner(plot: Model, player: Player?)
	local anchor = plot:FindFirstChild("OwnerAnchor")
	local bb = anchor and anchor:FindFirstChild("OwnerGui") :: BillboardGui?
	if not bb then
		return
	end
	bb.Enabled = player ~= nil
	if player then
		(bb:FindFirstChild("Owner") :: TextLabel).Text = player.DisplayName
		local face = bb:FindFirstChild("Face") :: ImageLabel
		task.spawn(function()
			local ok, img = pcall(function()
				return Players:GetUserThumbnailAsync(math.max(1, player.UserId), Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			end)
			if ok then
				face.Image = img
			end
		end)
	end
end

----------------------------------------------------------------------
-- Tiendas junto a la línea: puesto con toldo, círculo en el suelo y nombre flotando
----------------------------------------------------------------------
local function floorCircle(parent: Instance, pos: Vector3, r: number, color: Color3)
	local n = 28
	for k = 1, n do
		local a = k / n * math.pi * 2
		local p = block(parent, "Circle", Vector3.new(0.6, 0.12, 2 * math.pi * r / n * 0.8), CFrame.new(pos + Vector3.new(math.cos(a) * r, 0.06, math.sin(a) * r)) * CFrame.Angles(0, -a, 0), color, { neon = true, noCollide = true })
		p.CanQuery = false
	end
end

local function stall(name: string, title: string, pos: Vector3, accent: Color3, titleColor: Color3)
	local m = Instance.new("Model")
	m.Name = name .. "Stall"
	local cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)) -- -Z local = hacia los recintos
	block(m, "Floor", Vector3.new(15, 0.6, 11), cf * CFrame.new(0, 0.3, 0), P.woodDark)
	block(m, "Counter", Vector3.new(12, 3.2, 3), cf * CFrame.new(0, 2.2, -2.6), P.wood)
	block(m, "CounterTrim", Vector3.new(12.4, 0.5, 3.2), cf * CFrame.new(0, 1.1, -2.65), P.woodDark)
	block(m, "CounterTop", Vector3.new(13, 0.5, 3.6), cf * CFrame.new(0, 4.05, -2.6), accent)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(m, "Post", Vector3.new(0.9, 9, 0.9), cf * CFrame.new(sx * 6.4, 4.8, sz * 4.2), P.woodDark)
		end
	end
	for k = 0, 6 do
		local col = if k % 2 == 0 then accent else P.white
		block(m, "Awning", Vector3.new(2, 0.5, 11), cf * CFrame.new(-6 + k * 2, 9.6, -0.2) * CFrame.Angles(math.rad(-14), 0, 0), col)
		block(m, "Scallop", Vector3.new(1.5, 0.9, 0.4), cf * CFrame.new(-6 + k * 2, 8, -5.7), col)
	end
	local onTop = cf * CFrame.new(0, 4.3, -2.6)
	if name == "Sell" then
		for k, x in { -4.2, -2.4, 2.6, 4.4 } do
			for h = 1, 2 + k % 3 do
				block(m, "Coin", Vector3.new(0.45, 1.5, 1.5), onTop * CFrame.new(x, h * 0.45 - 0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), P.gold, { shape = Enum.PartType.Cylinder })
			end
		end
		for k = 0, 2 do
			block(m, "Cash", Vector3.new(2, 0.5, 1.2), onTop * CFrame.new(0, 0.25 + k * 0.5, 0) * CFrame.Angles(0, math.rad(k * 12), 0), hex("4cc94a"))
		end
	else
		for k, idx in { 3, 6, 8 } do
			local w = WandModel.build(idx, 0.16, onTop * CFrame.new((k - 2) * 3.4, 0.4, 0) * CFrame.Angles(0, math.rad(30), 0))
			w.Parent = m
			block(m, "Stand", Vector3.new(1.4, 0.4, 1.4), onTop * CFrame.new((k - 2) * 3.4, 0.2, 0), P.woodDark)
		end
	end
	local anchor = invisible(m, "TitleAnchor", (cf * CFrame.new(0, 12.6, -2)).Position)
	floating(anchor, title, titleColor, 0, 46, 190)
	floorCircle(m, pos, 11, accent:Lerp(WHITE, 0.2))
	m:SetAttribute("Stall", name)
	m.PrimaryPart = m:FindFirstChild("Counter") :: BasePart
	m.Parent = map
end

-- La ruleta de premios, de pie junto a las tiendas
local function wheelStand(pos: Vector3)
	local m = Instance.new("Model")
	m.Name = "WheelStall"
	local cf = CFrame.new(pos)
	block(m, "Counter", Vector3.new(9, 1.2, 5), cf * CFrame.new(0, 0.6, 0), P.slate)
	for _, sx in { -1, 1 } do
		block(m, "Leg", Vector3.new(1, 9, 1), cf * CFrame.new(sx * 3.6, 5, -0.6), P.slateHi)
	end
	local colors = { hex("3f8cff"), hex("e5568f"), hex("3f8cff"), hex("e5568f"), hex("3f8cff"), hex("e5568f"), hex("3f8cff"), P.gold }
	local R, c = 6, cf * CFrame.new(0, 9.4, 0)
	local S = 1
	for gx = -7, 7 do
		for gy = -7, 7 do
			local x, y = gx * S, gy * S
			local d = math.sqrt(x * x + y * y)
			if d <= R - 0.6 then
				local seg = math.floor(((math.atan2(y, x) + math.pi) / (math.pi * 2)) * 8) % 8 + 1
				block(m, "Wheel", Vector3.new(S, S, 0.8), c * CFrame.new(x, y, 0), if d < 1.4 then P.white else colors[seg])
			elseif d <= R + 0.8 then
				block(m, "WheelRim", Vector3.new(S, S, 1.2), c * CFrame.new(x, y, 0), P.gold)
			end
		end
	end
	block(m, "Pointer", Vector3.new(1.4, 1.8, 1.4), c * CFrame.new(0, R + 1.4, 0.4), P.red)
	local anchor = invisible(m, "TitleAnchor", (cf * CFrame.new(0, 18.4, 0)).Position)
	floating(anchor, "RULETA", hex("ffe14a"), 0, 46, 190)
	floorCircle(m, pos, 8, P.gold)
	m:SetAttribute("Stall", "Wheel")
	m.PrimaryPart = m:FindFirstChild("Counter") :: BasePart
	m.Parent = map
end

----------------------------------------------------------------------
-- Alrededores: colinas con árboles pegadas a los muros y montañas más lejos, para que al
-- alejar la cámara no parezca que el mapa está en medio de la nada
----------------------------------------------------------------------
local function scenery()
	local m = Instance.new("Model")
	m.Name = "Scenery"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- se ve siempre, también de lejos
	local rng = Random.new(91)

	local function deco(name: string, size: Vector3, cf: CFrame, color: Color3, shadow: boolean?)
		local p = block(m, name, size, cf, color, { noCollide = true })
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = shadow == true
		return p
	end

	local function tree(base: Vector3, s: number)
		deco("Trunk", Vector3.new(3, 8, 3) * s, CFrame.new(base + Vector3.new(0, 4 * s, 0)), hex("8a5a30"))
		deco("Leaves", Vector3.new(11, 5, 11) * s, CFrame.new(base + Vector3.new(0, 10 * s, 0)), hex("3fae3c"), true)
		deco("Leaves", Vector3.new(8, 4, 8) * s, CFrame.new(base + Vector3.new(0, 14 * s, 0)), hex("52c448"))
		deco("Leaves", Vector3.new(4, 3, 4) * s, CFrame.new(base + Vector3.new(0, 17 * s, 0)), hex("72da58"))
	end

	-- montaña escalonada: pisos cada vez más pequeños; devuelve la altura de la cima
	local function mound(x: number, z: number, w: number, d: number, h: number, colors: { Color3 }, trees: number)
		local n = #colors
		local y = -2
		local topW, topD, tx, tz = w, d, x, z
		for i = 1, n do
			local k = 1 - (i - 1) / n * 0.78
			local lh = h / n
			topW, topD = w * k, d * k
			tx = x + rng:NextNumber(-1, 1) * w * 0.05 * (i - 1)
			tz = z + rng:NextNumber(-1, 1) * d * 0.05 * (i - 1)
			deco("Mound", Vector3.new(topW, lh, topD), CFrame.new(tx, y + lh / 2, tz), colors[i], i == 1)
			-- árboles en el escalón que queda al aire
			if trees > 0 and i < n then
				for _ = 1, trees do
					local side = if rng:NextNumber() < 0.5 then -1 else 1
					local ox, oz = rng:NextNumber(-0.42, 0.42) * topW, side * topD * 0.42
					if rng:NextNumber() < 0.5 then
						ox, oz = side * topW * 0.42, rng:NextNumber(-0.42, 0.42) * topD
					end
					tree(Vector3.new(tx + ox, y + lh, tz + oz), rng:NextNumber(0.7, 1.05))
				end
			end
			y += lh
		end
		return y, tx, tz
	end

	local greens = { hex("55ab3e"), hex("62bd46"), hex("70cd4e"), hex("82da58") }
	local rock = { hex("7d8ac2"), hex("8894cb"), hex("949fd4"), hex("a2addd"), hex("b2bce6"), hex("c3ccee"), hex("d6ddf6") }

	local x = L.wallX
	local north, south = L.passEndZ - 8, L.southZ

	-- colinas verdes justo fuera de los muros
	for _, sx in { -1, 1 } do
		for z = north - 30, south + 40, 62 do
			mound(sx * (x + 52 + rng:NextNumber(0, 18)), z + rng:NextNumber(-8, 8), rng:NextNumber(66, 80), rng:NextNumber(60, 78), rng:NextNumber(34, 52), greens, 2)
		end
		-- los huecos a los lados del pasadizo
		for z = L.castZ - 42, north, -56 do
			mound(sx * 80 + rng:NextNumber(-6, 6), z, 62, 54, rng:NextNumber(30, 50), greens, 2)
		end
	end
	for px = -x - 20, x + 20, 58 do
		mound(px, south + 52 + rng:NextNumber(0, 14), rng:NextNumber(64, 76), 66, rng:NextNumber(32, 48), greens, 2)
		mound(px, north - 54 - rng:NextNumber(0, 14), rng:NextNumber(64, 76), 66, rng:NextNumber(44, 64), greens, 2)
	end

	-- cordillera lejana azulada con cumbres nevadas
	local midZ = (north + south) / 2
	local halfX, halfZ = x + 240, (south - north) / 2 + 240
	local function peak(px: number, pz: number)
		local w = rng:NextNumber(96, 132)
		local top, tx, tz = mound(px, pz, w, w * rng:NextNumber(0.85, 1.1), rng:NextNumber(80, 140), rock, 0)
		deco("Snow", Vector3.new(w * 0.22, 8, w * 0.22), CFrame.new(tx, top + 4, tz), P.white)
		deco("Snow", Vector3.new(w * 0.11, 7, w * 0.11), CFrame.new(tx, top + 11, tz), P.white)
	end
	for pz = midZ - halfZ, midZ + halfZ, 96 do
		peak(-halfX + rng:NextNumber(-20, 20), pz)
		peak(halfX + rng:NextNumber(-20, 20), pz)
	end
	for px = -halfX + 90, halfX - 90, 96 do
		peak(px, midZ - halfZ + rng:NextNumber(-20, 20))
		peak(px, midZ + halfZ + rng:NextNumber(-20, 20))
	end
	m.Parent = map
end

----------------------------------------------------------------------
-- Cielo y luz
----------------------------------------------------------------------
local function buildSky()
	Lighting.ClockTime = 14.6
	Lighting.GeographicLatitude = 30
	Lighting.Brightness = 2.4
	Lighting.Ambient = hex("7c82a0")
	Lighting.OutdoorAmbient = hex("a2acc8")
	Lighting.ColorShift_Top = hex("fff1d6")
	Lighting.EnvironmentDiffuseScale = 0.8
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.GlobalShadows = true
	local sky = Lighting:FindFirstChildOfClass("Sky") or new("Sky", {}, Lighting)
	;(sky :: Sky).SunAngularSize = 12
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or new("Clouds", {}, workspace.Terrain)
	;(clouds :: Clouds).Cover = 0.7
	;(clouds :: Clouds).Density = 0.72
	;(clouds :: Clouds).Color = WHITE
	local atm = (Lighting:FindFirstChildOfClass("Atmosphere") or new("Atmosphere", {}, Lighting)) :: Atmosphere
	atm.Density = 0.26
	atm.Offset = 0.15
	atm.Color = hex("c4e4ff")
	atm.Decay = hex("78aefc")
	atm.Glare = 0.2
	atm.Haze = 1
	for _, e in Lighting:GetChildren() do
		if e:IsA("DepthOfFieldEffect") or (e:IsA("BloomEffect") and e.Name ~= "MagicBloom") then
			e.Enabled = false
		end
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		rays.Intensity = 0.03
	end
	local bloom = (Lighting:FindFirstChild("MagicBloom") or new("BloomEffect", { Name = "MagicBloom" }, Lighting)) :: BloomEffect
	bloom.Intensity = 0.12
	bloom.Size = 18
	bloom.Threshold = 3
	local cc = (Lighting:FindFirstChild("Vivid") or new("ColorCorrectionEffect", { Name = "Vivid" }, Lighting)) :: ColorCorrectionEffect
	cc.Saturation = 0.08
	cc.Contrast = 0.04
end

function MapBuilder.build(): { plots: { Model }, portal: Model }
	local old = workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	-- la base gris de la plantilla de Roblox parpadea con el suelo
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
	scenery()
	buildCastLine()
	buildPassage()
	local portal = buildPortal()
	for _, pos in L.stalls.Sell do
		stall("Sell", "VENDER", pos, P.red, hex("ff7ab8"))
	end
	for _, pos in L.stalls.Wand do
		stall("Wand", "VARITAS", pos, hex("8a3cff"), hex("d9b8ff"))
	end
	wheelStand(L.wheel)

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = map
	local plots = {}
	local i = 0
	for _, side in { -1, 1 } do
		for _, z in L.plotZ do
			i += 1
			local center = Vector3.new(side * (L.avenueW / 2 + PLOT_D / 2), 0, z)
			local cf = CFrame.lookAt(center, Vector3.new(0, 0, z)) -- -Z local mira al pasillo
			local plot = buildPlot(i, cf)
			plot.Parent = plotsFolder
			table.insert(plots, plot)
		end
	end

	-- aparición neutra al sur (luego cada jugador va a su recinto)
	new("SpawnLocation", {
		Name = "Spawn", Anchored = true, Size = Vector3.new(12, 1, 12), CFrame = CFrame.new(0, GY + 0.4, L.southZ - 16),
		Transparency = 1, CanCollide = false, Neutral = true, Duration = 0,
	}, map)

	buildSky()

	for _, plot in plots do
		MapBuilder.buildNook(plot, 0)
		MapBuilder.buildSigns(plot, {})
	end
	return { plots = plots, portal = portal }
end

return MapBuilder
