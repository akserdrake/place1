--!strict
-- Varitas de cuadritos (como los animales): cada una es un mango por capas y una cabeza
-- dibujada en píxeles. Se usan en la mano al conjurar, en la tienda VARITAS y en el catálogo.
-- La varita apunta a +Y; el punto de agarre es la pieza invisible "Grip" (PrimaryPart) y la
-- punta, la pieza invisible "Tip".

local WandModel = {}

type Design = {
	layers: { { any } }, -- {y0, y1, ancho, "color", dx?}
	extras: { { any } }?, -- {x, y, z, sx, sy, sz, "color", neon?} (centro)
	head: { string },
	pal: { [string]: { any } }, -- letra -> {"color", fondo, neon?}
}

local D: { Design } = {
	-- 1 · Varita de Roble: madera con garra que sujeta un ámbar
	{
		layers = {
			{ 0, 1, 3, "5a3a1e" }, { 1, 6, 2, "7a4a22" }, { 2, 3, 2.6, "c98a40" }, { 4, 5, 2.6, "c98a40" },
			{ 6, 15, 2, "b97c46" }, { 15, 16, 3, "5a3a1e" },
		},
		extras = { { 1.3, 10.5, 0, 0.8, 1, 0.8, "5a3a1e" }, { 1.6, 12, 0, 1, 0.6, 0.6, "4fc93a" }, { 2.2, 12.6, 0, 0.6, 0.6, 0.6, "72e04a" } },
		head = {
			"..aAa..",
			".daAad.",
			"d.aaa.d",
			"d..a..d",
			".d...d.",
			"..ddd..",
		},
		pal = { d = { "5a3a1e", 2 }, a = { "ff9a1f", 2.4, true }, A = { "ffd36a", 2.6, true } },
	},
	-- 2 · Rama Encantada: rama torcida con lianas y un brote brillante
	{
		layers = {
			{ 0, 1, 3, "4a3018" }, { 1, 6, 2, "6b4a2a" }, { 6, 9, 2, "7c5a32", 0.5 }, { 9, 12, 2, "7c5a32", -0.5 },
			{ 12, 15, 2, "7c5a32", 0.5 }, { 15, 16, 2.6, "4a3018" },
		},
		extras = {
			{ 1.1, 7, 0.6, 0.5, 1, 0.5, "3fbf3a" }, { -1.1, 9.5, -0.6, 0.5, 1, 0.5, "3fbf3a" }, { 1.3, 12.5, 0.4, 0.5, 1, 0.5, "3fbf3a" },
			{ 1.7, 8, 0.6, 0.8, 0.5, 0.8, "72e04a" }, { -1.6, 10.5, -0.6, 0.8, 0.5, 0.8, "72e04a" },
		},
		head = {
			"...L...",
			"..LlL..",
			".gLlLg.",
			"g..L..g",
			".g.b.g.",
			"...b...",
		},
		pal = { L = { "7dff5a", 2.2, true }, l = { "e8ffd0", 2.4, true }, g = { "3fbf3a", 1.6 }, b = { "4a3018", 2 } },
	},
	-- 3 · Varita de Cristal: plata y azul con un racimo de cristales
	{
		layers = {
			{ 0, 1, 3, "c9d2e0" }, { 1, 2, 2.6, "ffc83c" }, { 2, 5, 2, "2a5bd7" }, { 5, 6, 2.6, "ffc83c" },
			{ 6, 15, 2, "dfe6f0" }, { 9, 10, 2.4, "9fb0c8" }, { 15, 16, 3, "ffc83c" },
		},
		head = {
			"...C...",
			"..CcC..",
			"..CcC..",
			"c.CcC.c",
			"CcCcCcC",
			".CcCcC.",
			"..sSs..",
		},
		pal = { C = { "9ff0ff", 2.2, true }, c = { "3aa0ff", 2.4 }, s = { "c9d2e0", 2.6 }, S = { "ffffff", 2.8 } },
	},
	-- 4 · Varita de Brasa: carbón con grietas de lava y una llama en un cuenco
	{
		layers = {
			{ 0, 1, 3, "1c1c20" }, { 1, 6, 2, "3a2a24" }, { 3, 4, 2.6, "ff6a1f" }, { 6, 15, 2, "2b2b30" }, { 15, 16, 3, "1c1c20" },
		},
		extras = {
			{ 1.02, 8, 0.3, 0.1, 1.4, 0.4, "ff6a1f", true }, { -1.02, 11, -0.2, 0.1, 1.8, 0.4, "ff8a2a", true },
			{ 0.3, 13, 1.02, 0.4, 1.2, 0.1, "ff6a1f", true }, { -0.4, 9.5, -1.02, 0.4, 1, 0.1, "ffb03a", true },
		},
		head = {
			"...y...",
			"..yYy..",
			"..oYo..",
			".oyYyo.",
			".ooyoo.",
			"kkooook",
			"KkkkkkK",
			".KkkkK.",
		},
		pal = { Y = { "fff2a0", 1.6, true }, y = { "ffc83c", 2, true }, o = { "ff6a1f", 2.2, true }, k = { "1c1c20", 3 }, K = { "3a3a40", 3 } },
	},
	-- 5 · Varita Abisal: azul marino con un tridente y una perla
	{
		layers = {
			{ 0, 1, 3, "0f2a5a" }, { 1, 6, 2, "163c8c" }, { 1, 2, 2.6, "ffc83c" }, { 5, 6, 2.6, "ffc83c" },
			{ 6, 15, 2, "1f4fae" }, { 10, 11, 2.4, "2fd0c0" }, { 15, 16, 3, "ffc83c" },
		},
		head = {
			"t..p..t",
			"t.pPp.t",
			"t.pPp.t",
			"tt.p.tt",
			".ttttt.",
			"..ggg..",
		},
		pal = { t = { "2fd0c0", 1.6 }, p = { "bfeaff", 2.2, true }, P = { "ffffff", 2.4, true }, g = { "ffc83c", 2.4 } },
	},
	-- 6 · Varita Celestial: blanca y oro con una estrella
	{
		layers = {
			{ 0, 1, 3, "ffc83c" }, { 1, 6, 2, "f4f1ea" }, { 3, 4, 2.6, "ffc83c" }, { 6, 15, 2, "fffaf0" },
			{ 8, 9, 2.4, "ffc83c" }, { 11, 12, 2.4, "ffc83c" }, { 15, 16, 3, "ffc83c" },
		},
		head = {
			"....g....",
			"...gYg...",
			"gggYYYggg",
			".gYYwYYg.",
			"..gYYYg..",
			".gYYgYYg.",
			".gg.g.gg.",
			"....g....",
		},
		pal = { g = { "ffc83c", 1.6 }, Y = { "ffe66e", 1.8, true }, w = { "ffffff", 2.2, true } },
	},
	-- 7 · Varita del Vacío: negra y violeta con una luna que abraza un orbe
	{
		layers = {
			{ 0, 1, 3, "1a0f2a" }, { 1, 6, 2, "2d1a4a" }, { 2, 3, 2.6, "7a3cff" }, { 4, 5, 2.6, "7a3cff" },
			{ 6, 15, 2, "140d1f" }, { 15, 16, 3, "7a3cff" },
		},
		head = {
			"..mmm...",
			".mm.....",
			"mm..vV..",
			"m..vVVv.",
			"m..vVVv.",
			"mm..vV..",
			".mm.....",
			"..mmm...",
			"...p....",
		},
		pal = { m = { "7a3cff", 1.6 }, v = { "6a1fff", 2, true }, V = { "d07bff", 2.2, true }, p = { "2d1a4a", 2 } },
	},
	-- 8 · Varita del Origen: arcoíris con alas y un corazón
	{
		layers = {
			{ 0, 1, 3, "ffc83c" }, { 1, 6, 2, "ffffff" }, { 2, 3, 2.6, "ffc83c" }, { 4, 5, 2.6, "ffc83c" },
			{ 6, 7, 2, "ff5a6e" }, { 7, 8, 2, "ffb03a" }, { 8, 9, 2, "ffe14a" }, { 9, 10, 2, "5cff8a" },
			{ 10, 11, 2, "4fb6ff" }, { 11, 12, 2, "a35cff" }, { 12, 13, 2, "ff5a6e" }, { 13, 14, 2, "ffb03a" },
			{ 14, 15, 2, "ffe14a" }, { 15, 16, 3, "ffc83c" },
		},
		head = {
			"w..hh.hh..w",
			"ww.hHhhh.ww",
			"www.hhh.www",
			".ww..h..ww.",
			"..w.ggg.w..",
		},
		pal = { w = { "ffffff", 1.4 }, h = { "ff6ad5", 2.2, true }, H = { "ffffff", 2.4, true }, g = { "ffc83c", 2.4 } },
	},
}

local function part(model: Model, size: Vector3, cf: CFrame, color: string, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = Color3.fromHex(color)
	p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	p.CastShadow = not neon
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.Parent = model
	return p
end

-- Construye la varita `index` (1..8). `u` = tamaño de un cuadrito en studs (0.2 en la mano).
function WandModel.build(index: number, u: number?, place: CFrame?): Model
	local d = D[math.clamp(index, 1, #D)]
	local s = u or 0.2
	local base = place or CFrame.new()
	local model = Instance.new("Model")
	model.Name = "Wand"
	for _, l in d.layers do
		local y0, y1, w, col, dx = l[1], l[2], l[3], l[4], l[5] or 0
		part(model, Vector3.new(w, y1 - y0, w) * s, base * CFrame.new(dx * s, (y0 + y1) / 2 * s, 0), col)
	end
	for _, e in d.extras or {} do
		part(model, Vector3.new(e[4], e[5], e[6]) * s, base * CFrame.new(e[1] * s, e[2] * s, e[3] * s), e[7], e[8])
	end
	-- cabeza en píxeles: la última fila se apoya en el remate (y = 16); tramos seguidos se unen
	local rows = #d.head
	local top = 16
	for r, row in d.head do
		local y = top + (rows - r) + 0.5
		local w = #row
		local c = 1
		while c <= w do
			local ch = string.sub(row, c, c)
			if ch == "." then
				c += 1
				continue
			end
			local e = c
			while e < w and string.sub(row, e + 1, e + 1) == ch do
				e += 1
			end
			local info = d.pal[ch]
			if info then
				local x = ((c + e) / 2 - (w + 1) / 2)
				part(model, Vector3.new(e - c + 1, 1, info[2]) * s, base * CFrame.new(x * s, y * s, 0), info[1], info[3])
			end
			c = e + 1
		end
	end
	local grip = part(model, Vector3.one * s, base * CFrame.new(0, 3 * s, 0), "ffffff")
	grip.Name = "Grip"
	grip.Transparency = 1
	local tip = part(model, Vector3.one * s, base * CFrame.new(0, (top + rows / 2) * s, 0), "ffffff")
	tip.Name = "Tip"
	tip.Transparency = 1
	model.PrimaryPart = grip
	model:SetAttribute("Length", (top + rows) * s)
	return model
end

-- Suelda todas las piezas a "Grip" y las suelta (para llevarla en la mano)
function WandModel.weldAll(model: Model)
	local grip = model.PrimaryPart :: BasePart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= grip then
			local w = Instance.new("WeldConstraint")
			w.Part0 = grip
			w.Part1 = p
			w.Parent = p
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
		end
	end
end

----------------------------------------------------------------------
-- El proyectil de cada varita (de cuadritos). Se construye mirando a -Z; las piezas dentro de
-- "SpinA" y "SpinB" giran solas con WandModel.pose.
----------------------------------------------------------------------
local function group(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	local c = part(m, Vector3.one * 0.1, CFrame.new(), "ffffff")
	c.Transparency = 1
	c.Name = "Center"
	m.PrimaryPart = c
	m.Parent = parent
	return m
end

-- bola de cubos: tonos de dentro a fuera
local function voxBall(m: Model, r: number, s: number, tones: { string }, neonInner: boolean?, offset: Vector3?)
	local n = math.ceil(r)
	local off = offset or Vector3.zero
	for x = -n, n do
		for y = -n, n do
			for z = -n, n do
				local d = math.sqrt(x * x + y * y + z * z)
				if d <= r and d > r - 1.25 then
					local i = ((x * 3 + y * 5 + z * 7) % #tones) + 1
					part(m, Vector3.one * s, CFrame.new(off + Vector3.new(x, y, z) * s), tones[i], false)
				end
			end
		end
	end
	if neonInner then
		part(m, Vector3.one * (r * 1.4) * s, CFrame.new(off), tones[1], true)
	end
end

-- dibujo plano de píxeles centrado (plano XY)
local function pixels(m: Model, rows: { string }, pal: { [string]: { any } }, s: number, cf: CFrame)
	local h = #rows
	for r, line in rows do
		for c = 1, #line do
			local info = pal[string.sub(line, c, c)]
			if info then
				part(m, Vector3.new(1, 1, info[2] or 1) * s, cf * CFrame.new((c - (#line + 1) / 2) * s, ((h + 1) / 2 - r) * s, 0), info[1], info[3])
			end
		end
	end
end

function WandModel.projectile(index: number): Model
	local m = Instance.new("Model")
	m.Name = "Projectile"
	local core = part(m, Vector3.one * 0.2, CFrame.new(), "ffffff")
	core.Transparency = 1
	core.Name = "Core"
	m.PrimaryPart = core
	local i = math.clamp(index, 1, #D)
	local a, b = group(m, "SpinA"), group(m, "SpinB")
	if i == 1 then -- ámbar con hojas
		voxBall(a, 2, 0.45, { "ffb02e", "ff8f1f", "ffd36a" }, true)
		for k = 0, 2 do
			local ang = k / 3 * math.pi * 2
			local p = CFrame.new(math.cos(ang) * 1.9, math.sin(ang) * 1.9, 0) * CFrame.Angles(0, 0, ang)
			part(b, Vector3.new(0.9, 0.4, 0.3), p, "4fc93a")
			part(b, Vector3.new(0.4, 0.4, 0.3), p * CFrame.new(0.55, 0.35, 0), "8ee86a")
		end
	elseif i == 2 then -- semilla con espiral de hojas
		voxBall(a, 1.4, 0.45, { "d8ffb0", "9dff6a" }, true)
		for k = 0, 11 do
			local ang = k * 0.85
			local r = 0.9 + k * 0.1
			part(b, Vector3.new(0.6, 0.28, 0.6), CFrame.new(math.cos(ang) * r, math.sin(ang) * r, k * 0.26) * CFrame.Angles(0, 0, ang), if k % 2 == 0 then "3fbf3a" else "7dff5a")
		end
	elseif i == 3 then -- lanza de cristal con esquirlas
		for k = -4, 4 do
			local w = math.max(0.3, 1.8 - math.abs(k) * 0.36)
			part(a, Vector3.new(w, w, 0.55), CFrame.new(0, 0, k * 0.55) * CFrame.Angles(0, 0, math.rad(45)), if k % 2 == 0 then "9ff0ff" else "3aa0ff", k == 0 or k == -4)
		end
		for k = 0, 3 do
			local ang = k / 4 * math.pi * 2
			part(b, Vector3.new(0.35, 0.35, 1.2), CFrame.new(math.cos(ang) * 1.7, math.sin(ang) * 1.7, 0.4), "dffbff", true)
		end
	elseif i == 4 then -- bola de fuego con cola de llamas
		voxBall(a, 2.2, 0.45, { "ff6a1f", "ff8a2a", "ffc83c" }, true)
		for k = 1, 6 do
			local s = 1.2 - k * 0.15
			part(b, Vector3.one * s, CFrame.new(math.sin(k * 2.1) * 0.5, math.cos(k * 1.7) * 0.5, 0.9 + k * 0.62) * CFrame.Angles(k, k * 2, 0), if k < 3 then "ffc83c" elseif k < 5 then "ff6a1f" else "7a2a14", k < 5)
		end
	elseif i == 5 then -- gota abisal con anillo de espuma
		voxBall(a, 2.2, 0.45, { "163c8c", "1f4fae", "2fd0c0" }, false)
		part(a, Vector3.one * 1.1, CFrame.new(), "bfeaff", true)
		for k = 0, 9 do
			local ang = k / 10 * math.pi * 2
			part(b, Vector3.one * (0.3 + (k % 3) * 0.14), CFrame.new(math.cos(ang) * 2, math.sin(ang) * 2, 0), if k % 2 == 0 then "ffffff" else "9ff0e8", k % 2 == 0)
		end
	elseif i == 6 then -- estrella celestial
		pixels(a, {
			"....g....",
			"...gYg...",
			"gggYYYggg",
			".gYYwYYg.",
			"..gYYYg..",
			".gYYgYYg.",
			".gg...gg.",
		}, { g = { "ffc83c", 1 }, Y = { "ffe66e", 1.4, true }, w = { "ffffff", 1.8, true } }, 0.42, CFrame.new())
		for k = 0, 4 do
			local ang = k / 5 * math.pi * 2
			part(b, Vector3.one * 0.3, CFrame.new(math.cos(ang) * 2.4, math.sin(ang) * 2.4, 0.3) * CFrame.Angles(0, 0, math.rad(45)), "fffbe0", true)
		end
	elseif i == 7 then -- esfera del vacío con dos aros
		voxBall(a, 2, 0.45, { "140d1f", "2d1a4a", "140d1f" }, false)
		part(a, Vector3.one * 0.9, CFrame.new(), "d07bff", true)
		for ring, tilt in { 0.5, -0.9 } do
			for k = 0, 13 do
				local ang = k / 14 * math.pi * 2
				local p = CFrame.Angles(tilt, tilt * 0.6, 0) * CFrame.new(math.cos(ang) * (1.8 + ring * 0.35), 0, math.sin(ang) * (1.8 + ring * 0.35))
				part(if ring == 1 then b else a, Vector3.one * 0.3, p, if k % 2 == 0 then "7a3cff" else "d07bff", true)
			end
		end
	else -- corazón del origen con alas
		pixels(a, {
			".hh.hh.",
			"hHhhhhh",
			"hhhhhhh",
			".hhhhh.",
			"..hhh..",
			"...h...",
		}, { h = { "ff6ad5", 1.6, true }, H = { "ffffff", 1.8, true } }, 0.45, CFrame.new())
		for _, sx in { -1, 1 } do
			pixels(a, { "w..", "ww.", "www", ".ww", "..w" }, { w = { "ffffff", 0.6 } }, 0.42, CFrame.new(sx * 2.2, 0.2, 0.3) * CFrame.Angles(0, if sx > 0 then math.pi else 0, 0))
		end
		for k = 0, 6 do
			local ang = k / 7 * math.pi * 2
			part(b, Vector3.one * 0.32, CFrame.new(math.cos(ang) * 2.7, math.sin(ang) * 2.7, 0), Color3.fromHSV(k / 7, 0.7, 1):ToHex(), true)
		end
	end
	return m
end

-- Coloca el proyectil mirando en la dirección de cf y hace girar sus piezas (t en segundos)
function WandModel.pose(model: Model, cf: CFrame, t: number)
	model:PivotTo(cf)
	local a = model:FindFirstChild("SpinA") :: Model?
	local b = model:FindFirstChild("SpinB") :: Model?
	if a then
		a:PivotTo(cf * CFrame.Angles(0, math.sin(t * 3) * 0.25, t * 3))
	end
	if b then
		b:PivotTo(cf * CFrame.Angles(0, 0, -t * 7))
	end
end

-- Cuántas varitas hay
function WandModel.count(): number
	return #D
end

return WandModel
