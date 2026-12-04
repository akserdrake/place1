--!strict
-- Construye el modelo visual de una criatura con piezas primitivas.
-- Todas las piezas van ancladas y sin colisión; se mueven con Model:PivotTo.

local Config = require(script.Parent.Config)

local CreatureModel = {}

local function part(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, mesh: Enum.MeshType?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = mesh
		m.Parent = p
	end
	p.Parent = model
	return p
end

local function eyes(model: Model, origin: CFrame, spread: number, forward: number, up: number, size: number)
	for _, side in { -1, 1 } do
		local eyeCf = origin * CFrame.new(side * spread, up, -forward)
		part(model, "Eye", Vector3.one * size, eyeCf, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
		part(model, "Pupil", Vector3.one * size * 0.55, eyeCf * CFrame.new(0, 0, -size * 0.3), Color3.new(0.05, 0.05, 0.08), Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
	end
end

local builders: { [string]: (Model, CFrame, number, Color3, Color3, Enum.Material) -> BasePart } = {}

builders.pez = function(model, cf, s, color, accent, accentMat)
	local body = part(model, "Body", Vector3.new(s * 0.8, s * 0.9, s * 1.4), cf, color, Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
	local tail = part(model, "Tail", Vector3.new(s * 0.15, s * 0.8, s * 0.6), cf * CFrame.new(0, 0, s * 0.85), accent, accentMat)
	local tm = Instance.new("SpecialMesh")
	tm.MeshType = Enum.MeshType.Wedge
	tm.Parent = tail
	part(model, "Fin", Vector3.new(s * 0.1, s * 0.4, s * 0.5), cf * CFrame.new(0, s * 0.5, 0), accent, accentMat)
	eyes(model, cf, s * 0.25, s * 0.55, s * 0.15, s * 0.28)
	return body
end

builders.medusa = function(model, cf, s, color, accent, accentMat)
	local body = part(model, "Body", Vector3.new(s, s * 0.8, s), cf, color, Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
	for i = 1, 6 do
		local a = (i / 6) * math.pi * 2
		local off = Vector3.new(math.cos(a) * s * 0.3, -s * 0.7, math.sin(a) * s * 0.3)
		part(model, "Tentacle", Vector3.new(s * 0.1, s * 0.9, s * 0.1), cf * CFrame.new(off), accent, accentMat, Enum.MeshType.Sphere)
	end
	eyes(model, cf, s * 0.22, s * 0.4, s * 0.05, s * 0.26)
	return body
end

builders.plana = function(model, cf, s, color, accent, accentMat)
	local body = part(model, "Body", Vector3.new(s * 1.8, s * 0.35, s * 1.2), cf, color, Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
	part(model, "Tail", Vector3.new(s * 0.08, s * 0.08, s * 1.2), cf * CFrame.new(0, 0, s * 1.0), accent, accentMat)
	for _, side in { -1, 1 } do
		part(model, "Wing", Vector3.new(s * 0.5, s * 0.1, s * 0.5), cf * CFrame.new(side * s * 0.8, 0, s * 0.1), accent, accentMat, Enum.MeshType.Sphere)
	end
	eyes(model, cf, s * 0.3, s * 0.45, s * 0.15, s * 0.24)
	return body
end

builders.anguila = function(model, cf, s, color, accent, accentMat)
	local body = part(model, "Body", Vector3.new(s * 0.6, s * 0.6, s * 0.8), cf, color, Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
	for i = 1, 4 do
		local k = 1 - i * 0.15
		local segCf = cf * CFrame.new(math.sin(i) * s * 0.15, 0, i * s * 0.55)
		local seg = part(model, "Segment", Vector3.new(s * 0.55 * k, s * 0.55 * k, s * 0.75 * k), segCf, if i % 2 == 0 then accent else color, if i % 2 == 0 then accentMat else Enum.Material.SmoothPlastic, Enum.MeshType.Sphere)
		seg.Name = "Segment" .. i
	end
	eyes(model, cf, s * 0.17, s * 0.3, s * 0.12, s * 0.2)
	return body
end

-- Devuelve un Model con PrimaryPart "Body", centrado en el origen.
function CreatureModel.build(id: string, shiny: boolean?, scale: number?): Model
	local data = Config.Creatures[id]
	assert(data, "Criatura desconocida: " .. tostring(id))
	local rarity = Config.Rarities[data.rarity]
	local s = data.size * (scale or 1)

	local model = Instance.new("Model")
	model.Name = id

	local color = data.color
	if shiny then
		color = color:Lerp(Color3.fromRGB(255, 230, 120), 0.45)
	end
	local accentMat = if rarity.order >= 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic

	local builder = builders[data.shape] or builders.pez
	local body = builder(model, CFrame.new(), s, color, data.accent, accentMat)
	model.PrimaryPart = body

	-- Efectos por rareza
	if rarity.order >= 2 then
		local light = Instance.new("PointLight")
		light.Color = rarity.color
		light.Range = 6 + rarity.order * 3
		light.Brightness = 1 + rarity.order * 0.4
		light.Parent = body
	end
	if rarity.order >= 3 then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Aura"
		pe.Color = ColorSequence.new(rarity.color)
		pe.LightEmission = 1
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, s * 0.25), NumberSequenceKeypoint.new(1, 0) })
		pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Rate = 6 + rarity.order * 4
		pe.Speed = NumberRange.new(1, 3)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Parent = body
	end
	if rarity.order >= 5 then
		-- Anillo orbital para míticas y secretas
		local ring = part(model, "Ring", Vector3.new(s * 2.4, s * 0.06, s * 2.4), CFrame.new(), rarity.color, Enum.Material.Neon, Enum.MeshType.Sphere)
		ring.Transparency = 0.4
	end
	if shiny then
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Shiny"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 230, 100))
		pe.LightEmission = 1
		pe.Size = NumberSequence.new(s * 0.15, 0)
		pe.Lifetime = NumberRange.new(0.6, 1)
		pe.Rate = 12
		pe.Speed = NumberRange.new(2, 4)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Parent = body
	end

	return model
end

return CreatureModel
