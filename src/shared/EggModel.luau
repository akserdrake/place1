--!strict
-- Huevo voxel con studs: capas escalonadas (ancho en el centro, fino arriba),
-- color del mundo con manchas del color de acento. Brilla más cuanto más raro es el mundo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local EggModel = {}

local STUDS = { "TopSurface", "BottomSurface", "FrontSurface", "BackSurface", "LeftSurface", "RightSurface" }
-- ancho de cada capa (de abajo a arriba)
local LAYERS = { 2.4, 3.6, 4.2, 4.4, 4.4, 4.2, 3.8, 3.2, 2.4, 1.4 }
local LAYER_H = 0.6

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, neon: boolean?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	if neon then
		p.Material = Enum.Material.Neon
	else
		p.Material = Enum.Material.Plastic
		for _, f in STUDS do
			(p :: any)[f] = Enum.SurfaceType.Studs
		end
	end
	p.Parent = parent
	return p
end

-- world: índice del mundo; scale: tamaño; mut: mutación (tiñe el huevo)
function EggModel.build(world: number, scale: number?, mut: string?): Model
	local s = scale or 1
	local w = Config.Worlds[world] or Config.Worlds[1]
	local base, accent = w.egg[1], w.egg[2]
	local mv = Config.mutation(mut)
	if mv.color then
		base = mv.color
		accent = mv.color:Lerp(Color3.new(1, 1, 1), 0.55)
	end
	local m = Instance.new("Model")
	m.Name = "Egg"
	local root = part(m, Vector3.one * 0.2, CFrame.new(), base)
	root.Name = "Root"
	root.Transparency = 1
	m.PrimaryPart = root
	local y = 0
	for i, width in LAYERS do
		local col = base
		-- manchas: algunas capas llevan una franja con el color de acento
		local stripe = i == 4 or i == 7
		local layer = part(m, Vector3.new(width, LAYER_H, width) * s, CFrame.new(0, (y + LAYER_H / 2) * s, 0), if stripe then accent else col)
		layer.Name = "Layer" .. i
		-- lunares en la cara frontal y trasera
		if i == 5 or i == 8 then
			for _, dz in { -1, 1 } do
				part(m, Vector3.new(0.8, LAYER_H, 0.3) * s, CFrame.new(0.6 * dz, (y + LAYER_H / 2) * s, dz * (width / 2 + 0.1) * s), accent).Name = "Dot"
			end
		end
		y += LAYER_H
	end
	m:SetAttribute("Height", y * s)
	-- brillo según el mundo
	if world >= 3 then
		local glow = part(m, Vector3.new(0.6, 0.6, 0.6) * s, CFrame.new(0, y * s * 0.5, 0), accent, true)
		glow.Name = "Core"
		glow.Transparency = 1
		local l = Instance.new("PointLight")
		l.Color = accent
		l.Range = 6 + world * 2
		l.Brightness = 1 + world * 0.3
		l.Parent = glow
	end
	return m
end

return EggModel
