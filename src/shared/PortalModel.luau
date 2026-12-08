--!strict
-- Portal de cuadritos: aro de bloques (como los animales y las varitas), franja de runas que
-- se puede encender en orden (la carga del portal), remolino de píxeles dentro, columnas con
-- cristal, piedra clave y tarima. Se usa en el mapa (servidor) y en los mundos (cliente).
-- `cf` es el centro del aro; el portal mira a +Z de cf.

local PortalModel = {}

export type Portal = { model: Model, ring: { BasePart }, membrane: BasePart, cf: CFrame, color: Color3 }

local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local STONE_A, STONE_B, STONE_D = Color3.fromHex("4a4278"), Color3.fromHex("5a5190"), Color3.fromHex("2e2850")
local GOLD = Color3.fromHex("ffc94a")
local FACES = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }

local function cube(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, neon: boolean?, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.CanTouch = false
	p.CanCollide = solid == true
	p.CanQuery = solid == true
	if neon then
		p.Material = Enum.Material.Neon
		p.CastShadow = false
	else
		p.Material = Enum.Material.Plastic
		for _, f in FACES do
			(p :: any)[f] = Enum.SurfaceType.Studs
		end
	end
	p.Parent = parent
	return p
end

-- opts.floor: cuántos studs hay del centro del aro al suelo (no se construye por debajo)
-- opts.opaque: el remolino no deja ver lo que hay detrás (puertas entre mundos)
function PortalModel.build(parent: Instance, cf: CFrame, radius: number, color: Color3, opts: { floor: number, opaque: boolean?, pillars: boolean? }): Portal
	local R = radius
	local floor = opts.floor
	local m = Instance.new("Model")
	m.Name = "Portal"

	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end

	-- aro: rejilla de cubos de 2 studs
	local S = 2
	local n = math.ceil((R + 7) / S)
	local runes: { { a: number, p: BasePart } } = {}
	for gx = -n, n do
		for gy = -n, n do
			local x, y = gx * S, gy * S
			if y < -floor + 1 then
				continue
			end
			local d = math.sqrt(x * x + y * y)
			if d >= R - 0.9 and d < R + 1.3 then
				local p = cube(m, "Rune", Vector3.new(S, S, 4.4), at(x, y, 0), color, true)
				local a = math.atan2(x, y) -- 0 arriba, crece en sentido horario
				table.insert(runes, { a = if a < 0 then a + math.pi * 2 else a, p = p })
			elseif d >= R + 1.3 and d < R + 5.6 then
				local ang = math.deg(math.atan2(y, x)) % 45
				local boss = (ang < 7 or ang > 38) and d > R + 3.2 -- relieves cada 45°
				local tone = if (gx * 7 + gy * 13) % 5 == 0 then STONE_D elseif (gx + gy) % 2 == 0 then STONE_A else STONE_B
				cube(m, "Arch", Vector3.new(S, S, if boss then 7 else 5), at(x, y, 0), if boss then GOLD else tone, false, true)
			elseif d >= R + 5.6 and d < R + 7 and (gx + gy) % 3 == 0 then
				cube(m, "Spike", Vector3.new(S, S, 3), at(x, y, 0), STONE_D)
			end
		end
	end
	table.sort(runes, function(a, b)
		return a.a < b.a
	end)
	local ring: { BasePart } = {}
	for _, r in runes do
		table.insert(ring, r.p)
	end

	-- remolino de píxeles (tres brazos en espiral)
	local M = 2.6
	local mn = math.ceil(R / M)
	local shades = { color:Lerp(WHITE, 0.55), color, color:Lerp(BLACK, 0.35), color:Lerp(BLACK, 0.55) }
	for gx = -mn, mn do
		for gy = -mn, mn do
			local x, y = gx * M, gy * M
			local d = math.sqrt(x * x + y * y)
			if d > R - 1.2 or y < -floor + 1 then
				continue
			end
			local v = (math.atan2(y, x) / (math.pi * 2) * 3 + d / R * 1.6) % 1
			local idx = math.clamp(math.floor(v * 4) + 1, 1, 4)
			if d < R * 0.22 then
				idx = 1
			end
			local p = cube(m, "Swirl", Vector3.new(M, M, if idx == 1 then 1.4 else 0.8), at(x, y, 0), shades[idx], true)
			p.Transparency = if opts.opaque then 0 else 0.18
		end
	end

	-- disco central (para efectos y como PrimaryPart): invisible, lo que se ve es el remolino
	local membrane = cube(m, "Membrane", Vector3.new(0.4, R * 2 - 2, R * 2 - 2), cf * CFrame.Angles(0, math.rad(90), 0), color, true)
	membrane.Shape = Enum.PartType.Cylinder
	membrane.Transparency = 1
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = 36
	l.Brightness = 1.6
	l.Parent = membrane

	-- piedra clave: rombo escalonado con gema
	local ky = R + 6
	for k, w in { 3, 5, 7, 5, 3 } do
		cube(m, "Keystone", Vector3.new(w * S * 0.8, S, 6), at(0, ky + (k - 1) * S - 1, 0), if k == 3 then GOLD else STONE_D)
	end
	for k, w in { 1, 3, 1 } do
		cube(m, "KeyGem", Vector3.new(w * S * 0.8, S, 6.8), at(0, ky + k * S - 1, 0), color:Lerp(WHITE, 0.4), true)
	end

	-- columnas escalonadas con cristal flotante
	if opts.pillars ~= false then
		for _, sx in { -1, 1 } do
			local px = sx * (R + 9)
			cube(m, "PillarBase", Vector3.new(8, 2, 8), at(px, -floor + 1, 0), STONE_D, false, true)
			cube(m, "PillarBase", Vector3.new(6, 2, 6), at(px, -floor + 3, 0), STONE_A, false, true)
			for k = 0, 6 do
				cube(m, "Pillar", Vector3.new(4, 3, 4), at(px, -floor + 5.5 + k * 3, 0), if k % 2 == 0 then STONE_B else STONE_A, false, true)
				if k % 3 == 1 then
					cube(m, "PillarRune", Vector3.new(1.4, 1.4, 4.3), at(px, -floor + 5.5 + k * 3, 0), color, true)
				end
			end
			cube(m, "PillarCap", Vector3.new(6.4, 1.4, 6.4), at(px, -floor + 26.7, 0), GOLD)
			for k, w in { 1.2, 2.4, 3.2, 2.4, 1.2 } do
				cube(m, "Crystal", Vector3.new(w, 1.2, w), at(px, -floor + 29 + (k - 1) * 1.2, 0), color:Lerp(WHITE, 0.2 + k * 0.08), true)
			end
		end
	end

	-- tarima escalonada delante
	for k = 0, 2 do
		cube(m, "Step", Vector3.new(R * 2 + 14 - k * 6, 0.8, 10 - k * 2.4), at(0, -floor + 0.4 + k * 0.8, 3.2 - k * 1.1), if k % 2 == 0 then STONE_D else STONE_A, false, true)
	end

	m.PrimaryPart = membrane
	m.Parent = parent
	return { model = m, ring = ring, membrane = membrane, cf = cf, color = color }
end

return PortalModel
