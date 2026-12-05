--!strict
-- Construye una criatura voxel (studs) a partir de su módulo de datos exportado desde Blender.
-- El pivote está en los pies. Las brillantes llevan destellos dorados.

local Config = require(script.Parent.Config)
local ModelBuild = require(script.Parent.ModelBuild)
local Models = script.Parent.Models

local CreatureModel = {}

local dataCache: { [string]: any } = {}

function CreatureModel.data(id: string): any
	local name = Config.Creatures[id].model
	if not dataCache[name] then
		dataCache[name] = require(Models:WaitForChild(name .. "Data") :: ModuleScript)
	end
	return dataCache[name]
end

function CreatureModel.clips(id: string): any
	local name = Config.Creatures[id].model
	return require(Models:WaitForChild(name .. "Clips") :: ModuleScript)
end

-- Mutaciones: tiñen el cuerpo (no los ojos ni los brillos) y añaden destellos de su color
local function applyMutation(model: Model, mutKey: string?, s: number)
	local mut = Config.mutation(mutKey)
	if not mut.color then
		return
	end
	local _, size = model:GetBoundingBox()
	local base = model:GetPivot().Position
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local h, sat, v = p.Color:ToHSV()
			local _ = h
			if v > 0.12 and not (sat < 0.12 and v > 0.9) then
				if mut.key == "Arcoiris" then
					local k = ((p.Position.Y - base.Y) / math.max(size.Y, 0.1) + (p.Position.X - base.X) * 0.05) % 1
					p.Color = Color3.fromHSV(k, 0.65, math.clamp(v * 1.15, 0.55, 1))
				else
					local mh, ms, mv = mut.color:ToHSV()
					p.Color = Color3.fromHSV(mh, ms * (0.7 + sat * 0.3), math.clamp(mv * (0.55 + v * 0.55), 0.25, 1))
				end
				if mut.key == "Diamante" then
					p.Reflectance = 0.25
				elseif mut.key == "Oro" then
					p.Reflectance = 0.12
				end
			end
		end
	end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, 2.5 * s, 0)
	att.Parent = model.PrimaryPart
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = 8
	pe.Lifetime = NumberRange.new(0.8, 1.4)
	pe.Speed = NumberRange.new(0.5, 1.5)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * s), NumberSequenceKeypoint.new(1, 0) })
	pe.Color = ColorSequence.new(mut.color)
	pe.LightEmission = 1
	pe.Parent = att
end

-- Tamaño base: un critter mide ~7 studs; la escala de la criatura y la del llamador se multiplican
function CreatureModel.build(id: string, shiny: boolean?, scale: number?, mut: string?): Model
	local info = Config.Creatures[id]
	local model = ModelBuild(CreatureModel.data(id), CFrame.new(), info.name)
	local s = info.scale * (scale or 1) * 0.6
	if math.abs(s - 1) > 1e-3 then
		model:ScaleTo(s)
	end
	model:SetAttribute("CreatureId", id)
	model:SetAttribute("Mutation", mut)
	applyMutation(model, mut, s)
	model:SetAttribute("Shiny", shiny == true)
	if shiny then
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 3 * s, 0)
		att.Parent = model.PrimaryPart
		local pe = Instance.new("ParticleEmitter")
		pe.Rate = 12
		pe.Lifetime = NumberRange.new(0.8, 1.4)
		pe.Speed = NumberRange.new(1, 2)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 * s), NumberSequenceKeypoint.new(1, 0) })
		pe.Color = ColorSequence.new(Color3.fromHex("ffe600"))
		pe.LightEmission = 1
		pe.Parent = att
	end
	return model
end

return CreatureModel
