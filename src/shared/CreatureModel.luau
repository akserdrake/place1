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

-- Tamaño base: un critter mide ~7 studs; la escala de la criatura y la del llamador se multiplican
function CreatureModel.build(id: string, shiny: boolean?, scale: number?): Model
	local info = Config.Creatures[id]
	local model = ModelBuild(CreatureModel.data(id), CFrame.new(), info.name)
	local s = info.scale * (scale or 1) * 0.6
	if math.abs(s - 1) > 1e-3 then
		model:ScaleTo(s)
	end
	model:SetAttribute("CreatureId", id)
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
