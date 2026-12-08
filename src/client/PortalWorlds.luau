--!strict
-- Los 7 mundos que hay detrás del portal comunitario. Se construyen UNA vez en el cliente,
-- lejos del mapa, como un único cañón continuo hacia -Z: cada mundo tiene su suelo a cuadros,
-- paredes en terrazas con borde de color, decoración propia y, al final, el portal (puerta) al
-- siguiente mundo. Todo liso (sin studs): el estilo Lego queda solo para las criaturas.

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local PortalModel = require(game:GetService("ReplicatedStorage").Shared.PortalModel)

local PortalWorlds = {}

PortalWorlds.ORIGIN = Vector3.new(0, 3000, 0)
PortalWorlds.LENGTH = 280 -- largo de cada mundo
PortalWorlds.WIDTH = 84 -- ancho del suelo jugable
PortalWorlds.GATE_R = 15 -- radio del aro del portal
PortalWorlds.GATE_Y = 19 -- altura del centro del aro

local L, W = PortalWorlds.LENGTH, PortalWorlds.WIDTH
local hex = Color3.fromHex
local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

export type Theme = {
	floorA: Color3, floorB: Color3, line: Color3,
	wall: { Color3 }, lip: Color3, lipMat: Enum.Material?, wallMat: Enum.Material?,
	floorMat: Enum.Material?, fog: Color3, haze: number, ambient: Color3,
	motes: Color3, props: string, clock: number,
}

-- Paleta de cada mundo (3 tonos de pared de oscuro a claro, borde = acento del mundo)
local THEMES: { Theme } = {
	{ -- Bosque Encantado
		floorA = hex("62c24e"), floorB = hex("4fae3f"), line = hex("eaffd0"),
		wall = { hex("6b4428"), hex("7d5230"), hex("8f6038") }, lip = hex("5fd24a"), lipMat = Enum.Material.Grass,
		fog = hex("9fe0a0"), haze = 0.6, ambient = hex("6a8a5a"), motes = hex("fff27a"), props = "forest", clock = 14,
	},
	{ -- Cueva de Cristal
		floorA = hex("2e3a70"), floorB = hex("26305e"), line = hex("8ae8ff"),
		wall = { hex("1e2448"), hex("262e58"), hex("303a6c") }, lip = hex("6fd8ff"), lipMat = Enum.Material.Glass,
		wallMat = Enum.Material.Slate, fog = hex("2a3a80"), haze = 1.2, ambient = hex("4050a0"), motes = hex("9af0ff"), props = "crystal", clock = 0,
	},
	{ -- Volcán
		floorA = hex("3a2a26"), floorB = hex("2c201e"), line = hex("ff7a1a"),
		wall = { hex("3a1c14"), hex("4a2418"), hex("5c2c1c") }, lip = hex("ff5a14"), lipMat = Enum.Material.Neon,
		wallMat = Enum.Material.Basalt, floorMat = Enum.Material.Basalt, fog = hex("a0401a"), haze = 1.5, ambient = hex("b0603a"), motes = hex("ff9a3a"), props = "volcano", clock = 17.6,
	},
	{ -- Abismo (fondo marino)
		floorA = hex("d8c89a"), floorB = hex("c8b888"), line = hex("6ff0ff"),
		wall = { hex("12305a"), hex("163a6c"), hex("1c4680") }, lip = hex("2ad0c0"),
		floorMat = Enum.Material.Sand, fog = hex("1a5a9a"), haze = 2, ambient = hex("3a6aa0"), motes = hex("c8f8ff"), props = "abyss", clock = 0.5,
	},
	{ -- Reino Celestial
		floorA = hex("fff6dc"), floorB = hex("f4e6c0"), line = hex("ffd24a"),
		wall = { hex("e8eefc"), hex("f2f6ff"), hex("ffffff") }, lip = hex("ffd24a"),
		fog = hex("cfe0ff"), haze = 0.8, ambient = hex("c8c8e0"), motes = hex("fff4b0"), props = "sky", clock = 12.5,
	},
	{ -- Vacío
		floorA = hex("1a0f2a"), floorB = hex("120a1e"), line = hex("c050ff"),
		wall = { hex("0e0818"), hex("160c26"), hex("201234") }, lip = hex("b040ff"), lipMat = Enum.Material.Neon,
		fog = hex("2a0a40"), haze = 1.4, ambient = hex("7a54a8"), motes = hex("d68aff"), props = "void", clock = 0,
	},
	{ -- Origen
		floorA = hex("ffffff"), floorB = hex("f2ecf8"), line = hex("ff60dc"),
		wall = { hex("f4eefc"), hex("faf6ff"), hex("ffffff") }, lip = hex("ff9aea"), lipMat = Enum.Material.Glass,
		fog = hex("ffe8f8"), haze = 0.7, ambient = hex("e0d0f0"), motes = hex("ffffff"), props = "origin", clock = 13,
	},
}
PortalWorlds.Themes = THEMES

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	-- estilo de piezas con studs, como el mapa; solo la luz/cristal/agua van sin studs
	if mat == Enum.Material.Neon or mat == Enum.Material.Glass or mat == Enum.Material.ForceField then
		p.Material = mat :: Enum.Material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
	else
		p.Material = Enum.Material.Plastic
		for _, face in { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" } do
			(p :: any)[face] = Enum.SurfaceType.Studs
		end
	end
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function ball(parent: Instance, d: number, pos: Vector3, color: Color3, mat: Enum.Material?): Part
	return part(parent, Vector3.one * d, CFrame.new(pos), color, mat, Enum.PartType.Ball)
end

local function cyl(parent: Instance, d: number, h: number, base: CFrame, color: Color3, mat: Enum.Material?): Part
	-- cilindro vertical apoyado en base
	return part(parent, Vector3.new(h, d, d), base * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), color, mat, Enum.PartType.Cylinder)
end

local function glow(p: BasePart, color: Color3, range: number, brightness: number?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness or 1.5
	l.Shadows = false
	l.Parent = p
end

-- z (en el mundo) donde empieza el mundo i; el portal i está justo ahí
function PortalWorlds.gateZ(i: number): number
	return PortalWorlds.ORIGIN.Z - (i - 1) * L
end

-- Cada mundo está en su propio sitio (separados a lo ancho): desde uno no se puede ver el
-- siguiente. Las coordenadas "virtuales" siguen siendo un camino continuo hacia -Z y a ellas se
-- les suma este desplazamiento según el mundo en el que estás.
function PortalWorlds.offset(i: number): Vector3
	local p = math.clamp(i, 1, #Config.Worlds)
	return Vector3.new((p - 1) * 1600, 0, (p - 1) * L)
end

function PortalWorlds.floorY(): number
	return PortalWorlds.ORIGIN.Y
end

----------------------------------------------------------------------
-- Decoración de cada mundo (cada pieza en capas: base + cuerpo + detalle)
----------------------------------------------------------------------
local PROPS: { [string]: (Instance, CFrame, Random, number) -> () } = {}

PROPS.forest = function(f, b, rng, s)
	if rng:NextNumber() < 0.75 then
		-- árbol redondeado: tronco con raíces + 4 copas
		local h = rng:NextNumber(9, 14) * s
		cyl(f, 2.6 * s, h, b, hex("7a4a26"), Enum.Material.Wood)
		cyl(f, 4.4 * s, 1.4 * s, b, hex("5c361a"), Enum.Material.Wood)
		local top = b.Position + Vector3.new(0, h, 0)
		local greens = { hex("2f9a3a"), hex("3fb24a"), hex("5ccd52"), hex("86e46a") }
		ball(f, 11 * s, top, greens[1])
		ball(f, 8 * s, top + Vector3.new(3, 2.5, 1) * s, greens[2])
		ball(f, 8 * s, top + Vector3.new(-3, 2, -1.5) * s, greens[2])
		ball(f, 6 * s, top + Vector3.new(0.5, 5, 0.5) * s, greens[3])
		ball(f, 3 * s, top + Vector3.new(-1, 6.6, 1) * s, greens[4])
	else
		-- seta brillante
		cyl(f, 1.6 * s, 4 * s, b, hex("f4ecd8"))
		local cap = part(f, Vector3.new(6, 2.6, 6) * s, b * CFrame.new(0, 4.6 * s, 0), hex("ff4a7a"), nil, Enum.PartType.Ball)
		local _ = cap
		for k = 1, 3 do
			local a = k * 2.1
			ball(f, 1 * s, (b * CFrame.new(math.cos(a) * 1.9 * s, 5.5 * s, math.sin(a) * 1.9 * s)).Position, hex("fff6e0"), Enum.Material.Neon)
		end
		glow(cap, hex("ff8ab0"), 12, 1)
	end
end

PROPS.crystal = function(f, b, rng, s)
	part(f, Vector3.new(6, 2, 6) * s, b * CFrame.new(0, 0.8 * s, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), hex("1a2040"), Enum.Material.Slate)
	local cols = { hex("6fe0ff"), hex("b07aff"), hex("ff8af0") }
	local c = cols[rng:NextInteger(1, 3)]
	for k = 1, rng:NextInteger(3, 5) do
		local h = rng:NextNumber(5, 12) * s
		local w = rng:NextNumber(1.4, 2.6) * s
		local tilt = CFrame.Angles(rng:NextNumber(-0.45, 0.45), rng:NextNumber(0, 6), rng:NextNumber(-0.45, 0.45))
		local base = b * CFrame.new(rng:NextNumber(-1.5, 1.5) * s, 1.4 * s, rng:NextNumber(-1.5, 1.5) * s) * tilt
		part(f, Vector3.new(w, h, w), base * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), c, Enum.Material.Glass).Transparency = 0.15
		local tip = part(f, Vector3.new(w * 0.6, w * 0.6, w * 0.6), base * CFrame.new(0, h, 0) * CFrame.Angles(math.rad(45), math.rad(45), 0), c:Lerp(WHITE, 0.3), Enum.Material.Neon)
		if k == 1 then
			glow(tip, c, 18, 1.5)
		end
	end
end

PROPS.volcano = function(f, b, rng, s)
	if rng:NextNumber() < 0.6 then
		-- roca con grietas de lava
		local r = rng:NextNumber(5, 8) * s
		local rock = part(f, Vector3.new(r, r * 0.8, r), b * CFrame.new(0, r * 0.35, 0) * CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6), 0), hex("2a1a16"), Enum.Material.Basalt)
		part(f, Vector3.new(r * 1.02, 0.5, 0.5), rock.CFrame * CFrame.new(0, 0.2, 0) * CFrame.Angles(0, 0.6, 0.4), hex("ff6a1a"), Enum.Material.Neon)
		part(f, Vector3.new(0.5, 0.5, r * 1.02), rock.CFrame * CFrame.new(0, -0.6, 0) * CFrame.Angles(0.3, 0, 0), hex("ffa02a"), Enum.Material.Neon)
		glow(rock, hex("ff6a1a"), 14, 1.2)
	else
		-- chimenea de lava: cono escalonado con cráter brillante
		local h = 0
		for k, d in { 9, 7, 5.2 } do
			local hh = 3 * s
			cyl(f, d * s, hh, b * CFrame.new(0, h, 0), if k == 3 then hex("4a2418") else hex("3a1c14"), Enum.Material.Basalt)
			h += hh
		end
		local crater = cyl(f, 3.6 * s, 0.6, b * CFrame.new(0, h, 0), hex("ff7a1a"), Enum.Material.Neon)
		glow(crater, hex("ff6a1a"), 20, 2)
		local fire = Instance.new("Fire")
		fire.Size = 6 * s
		fire.Heat = 12
		fire.Color = hex("ff8a2a")
		fire.SecondaryColor = hex("ff3a0a")
		fire.Parent = crater
	end
end

PROPS.abyss = function(f, b, rng, s)
	if rng:NextNumber() < 0.55 then
		-- alga larga: tallos que se inclinan
		local cf = b
		local c = if rng:NextNumber() < 0.5 then hex("2ab06a") else hex("1f8a5a")
		for k = 1, rng:NextInteger(5, 8) do
			local seg = 3 * s
			cf = cf * CFrame.Angles(rng:NextNumber(-0.18, 0.18), 0, rng:NextNumber(-0.18, 0.18))
			part(f, Vector3.new(1.2 * s, seg, 0.5 * s), cf * CFrame.new(0, seg / 2, 0), c:Lerp(WHITE, k * 0.04))
			cf = cf * CFrame.new(0, seg, 0)
		end
	else
		-- coral de ramas + concha
		local cols = { hex("ff6a8a"), hex("ffa04a"), hex("c86aff") }
		local c = cols[rng:NextInteger(1, 3)]
		part(f, Vector3.new(5, 1.4, 5) * s, b * CFrame.new(0, 0.5 * s, 0), hex("b8a070"), Enum.Material.Sand)
		for k = 1, 5 do
			local a = k * 1.25
			local h = rng:NextNumber(3, 6) * s
			local stem = b * CFrame.new(0, 1, 0) * CFrame.Angles(math.cos(a) * 0.5, 0, math.sin(a) * 0.5)
			cyl(f, 1.1 * s, h, stem, c)
			ball(f, 1.8 * s, (stem * CFrame.new(0, h, 0)).Position, c:Lerp(WHITE, 0.3))
		end
		local pearl = ball(f, 1.2 * s, (b * CFrame.new(2.4 * s, 1.6 * s, 0)).Position, hex("f0fbff"), Enum.Material.Neon)
		glow(pearl, hex("8af6ff"), 12, 1)
	end
end

PROPS.sky = function(f, b, rng, s)
	if rng:NextNumber() < 0.5 then
		-- columna dorada con capitel
		local h = rng:NextNumber(12, 20) * s
		cyl(f, 5 * s, 1.2 * s, b, hex("e8d8a8"))
		cyl(f, 3.4 * s, h, b * CFrame.new(0, 1.2 * s, 0), hex("fff6e4"), Enum.Material.Marble)
		part(f, Vector3.new(5.4, 1.2, 5.4) * s, b * CFrame.new(0, h + 1.8 * s, 0), hex("ffd24a"))
		local orb = ball(f, 2.4 * s, (b * CFrame.new(0, h + 3.8 * s, 0)).Position, hex("fff0a0"), Enum.Material.Neon)
		glow(orb, hex("ffe07a"), 16, 1.2)
	else
		-- nube de bolas
		for k = 1, 5 do
			local off = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(0.5, 3), rng:NextNumber(-3, 3)) * s
			ball(f, rng:NextNumber(5, 8) * s, b.Position + off, if k == 5 then WHITE else hex("eef3ff"))
		end
	end
end

PROPS.void = function(f, b, rng, s)
	if rng:NextNumber() < 0.55 then
		-- obelisco flotante con runas
		local h = rng:NextNumber(10, 16) * s
		local base = b * CFrame.new(0, 3 * s, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), rng:NextNumber(-0.15, 0.15))
		part(f, Vector3.new(3 * s, h, 3 * s), base * CFrame.new(0, h / 2, 0), hex("140a22"), Enum.Material.Slate)
		part(f, Vector3.new(2 * s, 2 * s, 2 * s), base * CFrame.new(0, h + 0.6 * s, 0) * CFrame.Angles(0, 0, math.rad(45)), hex("140a22"), Enum.Material.Slate)
		for k = 1, 3 do
			part(f, Vector3.new(3.1 * s, 0.4, 0.6), base * CFrame.new(0, h * k / 4, 0), hex("c050ff"), Enum.Material.Neon)
		end
		local shard = part(f, Vector3.new(2, 2, 2) * s, b * CFrame.new(0, 0.8 * s, 0) * CFrame.Angles(0.6, 0.6, 0), hex("7a2aff"), Enum.Material.Neon)
		glow(shard, hex("b040ff"), 16, 1.2)
	else
		-- fragmentos de roca flotando
		for _ = 1, 4 do
			local sz = rng:NextNumber(2, 5) * s
			part(f, Vector3.new(sz, sz * 0.7, sz), CFrame.new(b.Position + Vector3.new(rng:NextNumber(-5, 5), rng:NextNumber(2, 14), rng:NextNumber(-5, 5)) * s) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), hex("241636"), Enum.Material.Slate)
		end
	end
end

PROPS.origin = function(f, b, rng, s)
	-- prisma de luz arcoíris
	local h = rng:NextNumber(8, 16) * s
	local hue = rng:NextNumber()
	part(f, Vector3.new(5, 1, 5) * s, b * CFrame.new(0, 0.5 * s, 0), hex("f2e8ff"), Enum.Material.Marble)
	local cf = b * CFrame.new(0, 1 * s, 0) * CFrame.Angles(0, rng:NextNumber(0, 3), rng:NextNumber(-0.2, 0.2))
	part(f, Vector3.new(2.6 * s, h, 2.6 * s), cf * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, math.rad(45), 0), Color3.fromHSV(hue, 0.35, 1), Enum.Material.Glass).Transparency = 0.2
	local core = part(f, Vector3.new(1 * s, h * 0.8, 1 * s), cf * CFrame.new(0, h / 2, 0), Color3.fromHSV(hue, 0.6, 1), Enum.Material.Neon)
	glow(core, Color3.fromHSV(hue, 0.5, 1), 16, 1.2)
end

----------------------------------------------------------------------
-- Construcción de un mundo
----------------------------------------------------------------------
local function buildFloor(f: Instance, i: number, t: Theme)
	local z0 = PortalWorlds.gateZ(i)
	local y = PortalWorlds.ORIGIN.Y
	local tile = W / 4
	local rows = math.floor(L / tile)
	for r = 0, rows - 1 do
		for c = 0, 3 do
			local col = if (r + c) % 2 == 0 then t.floorA else t.floorB
			part(f, Vector3.new(tile, 2, tile), CFrame.new(-W / 2 + tile * (c + 0.5), y - 1, z0 - tile * (r + 0.5)), col, t.floorMat)
		end
	end
	-- línea central brillante y bordillos
	part(f, Vector3.new(1, 0.2, L), CFrame.new(0, y + 0.05, z0 - L / 2), t.line, Enum.Material.Neon).Transparency = 0.2
	for _, side in { -1, 1 } do
		part(f, Vector3.new(3, 1.2, L), CFrame.new(side * (W / 2 - 1.5), y + 0.4, z0 - L / 2), t.lip, if t.lipMat == Enum.Material.Neon then Enum.Material.Neon else nil)
	end
end

local function buildWalls(f: Instance, i: number, t: Theme): { [number]: { [number]: { number } } }
	local heights = { [-1] = {}, [1] = {} }
	local z0 = PortalWorlds.gateZ(i)
	local y = PortalWorlds.ORIGIN.Y
	local rng = Random.new(1000 + i)
	local seg = 40
	local n = math.floor(L / seg)
	for _, side in { -1, 1 } do
		for k = 1, 3 do
			heights[side][k] = {}
			local depth = 22
			local x = side * (W / 2 + (k - 1) * depth + depth / 2)
			for j = 0, n - 1 do
				local h = 14 + k * 14 + rng:NextNumber(-3, 4)
				local z = z0 - seg * (j + 0.5)
				heights[side][k][j] = h + 1.6
				-- pared a cuadros: dos tonos alternos por tramo y por mitad de altura
				local cA = t.wall[k]
				local cB = t.wall[k]:Lerp(Color3.new(0, 0, 0), 0.14)
				local half = h / 2
				part(f, Vector3.new(depth, half, seg + 0.2), CFrame.new(x, y + half / 2, z), if j % 2 == 0 then cA else cB, t.wallMat)
				part(f, Vector3.new(depth, h - half, seg + 0.2), CFrame.new(x, y + half + (h - half) / 2, z), if j % 2 == 0 then cB else cA, t.wallMat)
				-- borde (hierba / cristal / lava…) con "goteos" que caen por la pared hacia el pasillo
				part(f, Vector3.new(depth + 1.2, 2, seg + 0.4), CFrame.new(x, y + h + 0.6, z), t.lip, t.lipMat)
				if k == 1 then
					for d = 1, 3 do
						local dz = z + rng:NextNumber(-seg / 2 + 3, seg / 2 - 3)
						local dh = rng:NextNumber(2, 5)
						part(f, Vector3.new(1.2, dh, rng:NextNumber(3, 6)), CFrame.new(side * (W / 2 - 0.4), y + h - dh / 2 + 0.4, dz), t.lip, t.lipMat)
						local _ = d
					end
				end
			end
		end
	end
	return heights
end

local function buildDecor(f: Instance, i: number, t: Theme, heights: { [number]: { [number]: { number } } })
	local z0 = PortalWorlds.gateZ(i)
	local y = PortalWorlds.ORIGIN.Y
	local rng = Random.new(500 + i * 13)
	local fn = PROPS[t.props]
	-- en el suelo, pegados a los lados (dejan libre el centro para el vuelo)
	for k = 1, 26 do
		local side = if k % 2 == 0 then 1 else -1
		local z = z0 - 24 - (k - 1) * ((L - 48) / 25) + rng:NextNumber(-5, 5)
		local x = side * rng:NextNumber(W / 2 - 13, W / 2 - 6)
		fn(f, CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng, rng:NextNumber(0.8, 1.2))
	end
	-- sobre las terrazas, más grandes
	for k = 1, 20 do
		local side = if k % 2 == 0 then 1 else -1
		local tier = rng:NextInteger(1, 3)
		local z = z0 - 14 - (k - 1) * ((L - 28) / 19)
		local x = side * (W / 2 + (tier - 1) * 22 + 11)
		local j = math.clamp(math.floor((z0 - z) / 40), 0, math.floor(L / 40) - 1)
		local top = y + heights[side][tier][j]
		fn(f, CFrame.new(x, top, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng, rng:NextNumber(1.2, 1.7))
	end
	-- PIEZA GIGANTE del mundo: dos versiones enormes de su decoración a media distancia
	for _, side in { -1, 1 } do
		local z = z0 - L * (if side < 0 then 0.42 else 0.62)
		local j = math.clamp(math.floor((z0 - z) / 40), 0, math.floor(L / 40) - 1)
		local top = y + heights[side][2][j]
		fn(f, CFrame.new(side * (W / 2 + 33), top, z) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), rng, 3.2)
	end
	-- farolas del color del mundo a lo largo del camino
	local lampCol = Config.Worlds[i].color:Lerp(Color3.new(1, 1, 1), 0.3)
	for z = z0 - 18, z0 - L + 18, -36 do
		for _, side in { -1, 1 } do
			local base = CFrame.new(side * (W / 2 - 4), y, z)
			part(f, Vector3.new(2.4, 1, 2.4), base * CFrame.new(0, 0.5, 0), t.wall[1])
			part(f, Vector3.new(0.9, 8, 0.9), base * CFrame.new(0, 5, 0), t.wall[2])
			part(f, Vector3.new(2.6, 0.5, 2.6), base * CFrame.new(0, 9.1, 0), t.wall[2])
			local bulb = part(f, Vector3.new(1.4, 1.8, 1.4), base * CFrame.new(0, 10.3, 0), lampCol, Enum.Material.Neon)
			for _, d in { Vector3.new(0.9, 0, 0.9), Vector3.new(-0.9, 0, 0.9), Vector3.new(0.9, 0, -0.9), Vector3.new(-0.9, 0, -0.9) } do
				part(f, Vector3.new(0.3, 2.2, 0.3), base * CFrame.new(d + Vector3.new(0, 10.3, 0)), t.wall[1])
			end
			part(f, Vector3.new(2.8, 0.6, 2.8), base * CFrame.new(0, 11.6, 0), t.lip, if t.lipMat == Enum.Material.Neon then Enum.Material.Neon else nil)
			glow(bulb, lampCol, 18, 1.2)
		end
	end
	-- detalles pequeños por el suelo: matas, piedras y flores del color del mundo
	for _ = 1, 46 do
		local side = if rng:NextNumber() < 0.5 then -1 else 1
		local x = side * rng:NextNumber(8, W / 2 - 3)
		local z = z0 - rng:NextNumber(6, L - 6)
		local r = rng:NextNumber()
		if r < 0.45 then
			-- mata: 3 bloques del borde
			for q = 1, 3 do
				part(f, Vector3.new(0.8, rng:NextNumber(1, 2.4), 0.8), CFrame.new(x + q * 0.7 - 1.4, y + 0.6, z + rng:NextNumber(-0.6, 0.6)) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)), t.lip, if t.lipMat == Enum.Material.Neon then Enum.Material.Neon else nil)
			end
		elseif r < 0.8 then
			-- piedra en dos capas
			local sz = rng:NextNumber(1.5, 3.2)
			part(f, Vector3.new(sz, sz * 0.6, sz * 0.9), CFrame.new(x, y + sz * 0.3, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), t.wall[2])
			part(f, Vector3.new(sz * 0.6, sz * 0.4, sz * 0.5), CFrame.new(x + 0.3, y + sz * 0.75, z) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), t.wall[3])
		else
			-- flor / brillo
			part(f, Vector3.new(0.3, 1.2, 0.3), CFrame.new(x, y + 0.6, z), t.wall[1])
			part(f, Vector3.new(1, 0.5, 1), CFrame.new(x, y + 1.4, z), Color3.fromHSV(rng:NextNumber(), 0.5, 1), Enum.Material.Neon)
		end
	end
end

-- Portal al FINAL del mundo i (lleva al i+1). El 1 es la entrada al mundo 1.
export type Gate = { model: Model, ring: { BasePart }, membrane: BasePart, cf: CFrame, color: Color3 }

local function buildGate(f: Instance, i: number): Gate
	local w = Config.Worlds[math.min(i, #Config.Worlds)]
	local color = w.color
	local R, CY = PortalWorlds.GATE_R, PortalWorlds.GATE_Y
	local cf = CFrame.new(PortalWorlds.offset(math.max(1, i - 1))) * CFrame.new(0, PortalWorlds.ORIGIN.Y + CY, PortalWorlds.gateZ(i))
	local portal = PortalModel.build(f, cf, R, color, { floor = CY, opaque = true })
	local m, ring, membrane = portal.model, portal.ring, portal.membrane
	m.Name = "Gate" .. i
	-- nombre del mundo al que lleva
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(320, 60)
	bb.StudsOffsetWorldSpace = Vector3.new(0, R + 10, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 400
	bb.LightInfluence = 0
	local tl = Instance.new("TextLabel")
	tl.Size = UDim2.fromScale(1, 1)
	tl.BackgroundTransparency = 1
	tl.TextScaled = true
	tl.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json")
	tl.Text = string.format("MUNDO %d · %s", i, w.name:upper())
	tl.TextColor3 = color:Lerp(WHITE, 0.4)
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Parent = tl
	tl.Parent = bb
	bb.Adornee = membrane
	bb.Parent = membrane
	return { model = m, ring = ring, membrane = membrane, cf = cf, color = color }
end

-- Altar del final (después del último mundo no hay más portales)
local function buildEnd(f: Instance)
	local z = PortalWorlds.gateZ(#Config.Worlds + 1)
	local y = PortalWorlds.ORIGIN.Y
	part(f, Vector3.new(W + 140, 90, 4), CFrame.new(0, y + 45, z - 2), hex("fff6ff"), Enum.Material.Marble)
	local sun = ball(f, 30, Vector3.new(0, y + 40, z - 6), hex("ffe8fa"), Enum.Material.Neon)
	glow(sun, hex("ffd0f6"), 60, 3)
end

----------------------------------------------------------------------
-- API
----------------------------------------------------------------------
local folder: Folder? = nil
local gates: { Gate } = {}
local visible = false
local pieces: { [string]: Instance } = {}

function PortalWorlds.gate(i: number): Gate?
	return gates[i]
end

function PortalWorlds.folder(): Folder?
	return folder
end

-- Construye todo en trozos para no congelar el juego
function PortalWorlds.build()
	if folder then
		return
	end
	local root = Instance.new("Folder")
	root.Name = "PortalWorlds"
	folder = root
	for i = 1, #Config.Worlds do
		local t = THEMES[i]
		local wf = Instance.new("Model")
		wf.Name = "World" .. i
		wf.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		buildFloor(wf, i, t)
		local heights = buildWalls(wf, i, t)
		task.wait()
		local df = Instance.new("Folder")
		df.Name = "Decor"
		buildDecor(df, i, t, heights)
		df.Parent = wf
		local y = PortalWorlds.ORIGIN.Y
		-- pared tras el portal de salida y pared de llegada: nada de otros mundos a la vista
		part(wf, Vector3.new(W + 150, 150, 4), CFrame.new(0, y + 75, PortalWorlds.gateZ(i + 1) - 8), t.wall[1])
		if i > 1 then
			part(wf, Vector3.new(W + 150, 150, 4), CFrame.new(0, y + 75, PortalWorlds.gateZ(i) + 40), t.wall[1])
			part(wf, Vector3.new(W, 2, 40), CFrame.new(0, y - 1, PortalWorlds.gateZ(i) + 20), t.floorA)
			for _, side in { -1, 1 } do
				part(wf, Vector3.new(60, 90, 40), CFrame.new(side * (W / 2 + 30), y + 45, PortalWorlds.gateZ(i) + 20), t.wall[2])
			end
		end
		wf:TranslateBy(PortalWorlds.offset(i))
		wf.Parent = root
		-- el portal de salida del mundo i-1 (el 1 es la entrada)
		local gm = Instance.new("Folder")
		gm.Name = "Gate" .. i
		gates[i] = buildGate(gm, i)
		gm.Parent = root
		task.wait()
	end
	local endModel = Instance.new("Model")
	endModel.Name = "End"
	buildEnd(endModel)
	endModel:TranslateBy(PortalWorlds.offset(#Config.Worlds))
	endModel.Parent = root
	-- plaza de entrada detrás del primer portal (para que al salir nunca se vea el vacío)
	local t = THEMES[1]
	local z0 = PortalWorlds.gateZ(1)
	local y = PortalWorlds.ORIGIN.Y
	local ent = Instance.new("Folder")
	ent.Name = "Entrance"
	for r = 0, 3 do
		for c = 0, 3 do
			part(ent, Vector3.new(W / 4, 2, 21), CFrame.new(-W / 2 + W / 4 * (c + 0.5), y - 1, z0 + 21 * (r + 0.5)), if (r + c) % 2 == 0 then t.floorA else t.floorB)
		end
	end
	for _, side in { -1, 1 } do
		for k = 1, 3 do
			local h = 14 + k * 14
			part(ent, Vector3.new(22, h, 84), CFrame.new(side * (W / 2 + (k - 1) * 22 + 11), y + h / 2, z0 + 42), t.wall[k])
			part(ent, Vector3.new(23.2, 2, 84.4), CFrame.new(side * (W / 2 + (k - 1) * 22 + 11), y + h + 0.6, z0 + 42), t.lip)
		end
	end
	part(ent, Vector3.new(W + 140, 80, 4), CFrame.new(0, y + 40, z0 + 86), t.wall[1])
	ent.Parent = root
	-- solo existen a la vista mientras viajas (PortalWorlds.show / reveal)
	for _, c in root:GetChildren() do
		pieces[c.Name] = c
	end
	PortalWorlds.show(visible)
end

-- Enseña u oculta los mundos: desde la base no se ve ninguno. Para que no dé un tirón, al
-- empezar solo se carga el primero; los demás se van cargando con reveal() según avanzas.
function PortalWorlds.show(on: boolean)
	visible = on
	local root = folder
	if not root or not pieces.Entrance then
		return
	end
	if on then
		for name, inst in pieces do
			local first = name == "Entrance" or name == "World1" or name == "Gate1" or name == "Gate2"
			inst.Parent = if first then root else nil
		end
		root.Parent = workspace
	else
		root.Parent = nil
	end
end

function PortalWorlds.reveal(i: number)
	local root = folder
	if not root then
		return
	end
	for _, name in { "World" .. i, "Gate" .. (i + 1), if i >= #Config.Worlds then "End" else "" } do
		local inst = pieces[name]
		if inst then
			inst.Parent = root
		end
	end
end

return PortalWorlds
