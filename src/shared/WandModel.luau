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

-- Cuántas varitas hay
function WandModel.count(): number
	return #D
end

return WandModel
