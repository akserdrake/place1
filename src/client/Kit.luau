--!strict
-- Piezas comunes de la interfaz (estilo minimalista: paneles gris oscuro semitransparentes,
-- borde fino, texto blanco con contorno).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local WandModel = require(ReplicatedStorage.Shared.WandModel)
local Sounds = require(script.Parent.Sounds)

local Kit = {}

local hex = Color3.fromHex
Kit.WHITE, Kit.BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
Kit.FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

Kit.COL = {
	panel = hex("272a36"), tile = hex("171a23"), line = hex("0b0d13"), soft = hex("b9c0d8"),
	green = hex("2fbf5a"), red = hex("e5485d"), violet = hex("7456e8"), teal = hex("22a6bd"),
	gold = hex("ffd23a"), money = hex("6dff5a"), mana = hex("c99bff"), gray = hex("5b6076"),
}

function Kit.new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

function Kit.corner(p: Instance, r: number?)
	Kit.new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p)
end

function Kit.stroke(p: Instance, t: number?, c: Color3?): UIStroke
	return Kit.new("UIStroke", { Thickness = t or 2, Color = c or Kit.COL.line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round }, p)
end

-- texto blanco con contorno. props.strokeT = grosor (0 = sin contorno)
function Kit.text(parent: Instance, props: { [string]: any }): TextLabel
	local z = if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2
	local l = Kit.new("TextLabel", {
		BackgroundTransparency = 1, TextScaled = true, FontFace = Kit.FONT, TextColor3 = Kit.WHITE,
		Size = UDim2.fromScale(1, 1), ZIndex = z,
	}, parent)
	for k, v in props do
		if k ~= "strokeT" then
			(l :: any)[k] = v
		end
	end
	local t = props.strokeT or 2
	if t > 0 then
		Kit.new("UIStroke", { Thickness = t, Color = Kit.COL.line, LineJoinMode = Enum.LineJoinMode.Round }, l)
	end
	return l
end

-- rebote suave al pasar y al pulsar
function Kit.pressable(b: GuiButton, fn: () -> ())
	local s = (b:FindFirstChild("Press") or Kit.new("UIScale", { Name = "Press" }, b)) :: UIScale
	local function to(v: number, t: number, style: Enum.EasingStyle?)
		TweenService:Create(s, TweenInfo.new(t, style or Enum.EasingStyle.Quad), { Scale = v }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.05, 0.12)
	end)
	b.MouseLeave:Connect(function()
		to(1, 0.12)
	end)
	b.MouseButton1Down:Connect(function()
		to(0.94, 0.06)
	end)
	b.MouseButton1Up:Connect(function()
		to(1.03, 0.18, Enum.EasingStyle.Back)
	end)
	b.Activated:Connect(function()
		Sounds.play("click", 0.5)
		fn()
	end)
end

-- botón plano de color con texto
function Kit.button(parent: Instance, label: string, color: Color3, size: UDim2, pos: UDim2, fn: () -> (), z: number?): (TextButton, TextLabel)
	local b = Kit.new("TextButton", { Text = "", AutoButtonColor = false, Size = size, Position = pos, BackgroundColor3 = color, ZIndex = z or 6 }, parent)
	Kit.corner(b, 8)
	Kit.stroke(b, 2)
	local t = Kit.text(b, { Text = label, Size = UDim2.new(1, -12, 1, -10), Position = UDim2.fromOffset(6, 5), ZIndex = (z or 6) + 1 })
	Kit.pressable(b, fn)
	return b, t
end

function Kit.panel(parent: Instance, props: { [string]: any }): Frame
	local f = Kit.new("Frame", { BackgroundColor3 = Kit.COL.panel, BackgroundTransparency = 0.12, ZIndex = 2 }, parent)
	for k, v in props do
		(f :: any)[k] = v
	end
	Kit.corner(f, 12)
	Kit.stroke(f, 2)
	return f
end

function Kit.fitScale(root: GuiObject, base: number)
	local fit = Kit.new("UIScale", { Name = "Fit" }, root)
	local function doFit()
		local v = workspace.CurrentCamera.ViewportSize
		fit.Scale = math.clamp(v.Y / base, 0.55, 1.15)
	end
	doFit()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
end

function Kit.fmt(n: number): string
	return Config.formatNumber(n)
end

function Kit.icon(parent: Instance, key: string, size: UDim2, pos: UDim2, z: number?, anchor: Vector2?): ImageLabel
	return Kit.new("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Image = Config.Icons[key] or "", Size = size, Position = pos,
		AnchorPoint = anchor or Vector2.zero, ScaleType = Enum.ScaleType.Fit,
		ZIndex = z or (if parent:IsA("GuiObject") then parent.ZIndex + 1 else 2),
	}, parent)
end

local function frameModel(vf: ViewportFrame, model: Model, yaw: number, dist: number, lift: number)
	local cam = Kit.new("Camera", { FieldOfView = 30 }, vf)
	vf.CurrentCamera = cam
	model:PivotTo(CFrame.Angles(0, math.rad(yaw), 0) * model:GetPivot().Rotation)
	model.Parent = vf
	local cf, ext = model:GetBoundingBox()
	local d = math.max(ext.X, ext.Y, ext.Z) * dist
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, ext.Y * lift, -d), cf.Position)
end

local function newViewport(parent: GuiObject, silhouette: boolean?): ViewportFrame
	return Kit.new("ViewportFrame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		Ambient = if silhouette then Kit.BLACK else Color3.fromRGB(215, 215, 225),
		LightColor = if silhouette then Kit.BLACK else Kit.WHITE,
		LightDirection = Vector3.new(-1, -1, 1), ZIndex = parent.ZIndex + 1,
	}, parent)
end

function Kit.creatureView(parent: GuiObject, id: string, shiny: boolean, mut: string?, silhouette: boolean?): ViewportFrame
	local vf = newViewport(parent, silhouette)
	local model = CreatureModel.build(id, shiny and not silhouette, 1, if silhouette then nil else mut)
	frameModel(vf, model, -35, 2, 0.15)
	return vf
end

function Kit.eggView(parent: GuiObject, world: number, mut: string?): ViewportFrame
	local vf = newViewport(parent)
	frameModel(vf, EggModel.build(world, 1, mut), 0, 2.2, 0.05)
	return vf
end

function Kit.wandView(parent: GuiObject, idx: number): ViewportFrame
	local vf = newViewport(parent)
	local m = WandModel.build(idx, 0.2, CFrame.Angles(0, math.rad(20), math.rad(-38)))
	m.Parent = vf
	local cam = Kit.new("Camera", { FieldOfView = 30 }, vf)
	vf.CurrentCamera = cam
	local cf, ext = m:GetBoundingBox()
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0, 0, -math.max(ext.X, ext.Y) * 1.6), cf.Position)
	return vf
end

-- criaturas ordenadas de más a menos dinero
function Kit.sortedCreatures(data: { [string]: any }): { any }
	local list = table.clone(data.creatures or {})
	table.sort(list, function(a, b)
		return Config.creatureIncome(a.id, a.shiny, a.size, a.mut, a.ench) > Config.creatureIncome(b.id, b.shiny, b.size, b.mut, b.ench)
	end)
	return list
end

-- ficha de criatura: vista 3D, nombre abajo y dinero arriba
function Kit.creatureTile(parent: Instance, size: number, c: { [string]: any }, found: boolean?): Frame
	local info = Config.Creatures[c.id]
	local rarity = Config.Rarities[info.rarity]
	local isFound = found ~= false
	local f = Kit.new("Frame", { Size = UDim2.fromOffset(size, size), BackgroundColor3 = Kit.COL.tile, BackgroundTransparency = 0.1, ZIndex = 4 }, parent)
	Kit.corner(f, 10)
	Kit.stroke(f, 2, if isFound then rarity.color:Lerp(Kit.COL.line, 0.35) else Kit.COL.line)
	local vp = Kit.new("Frame", { Size = UDim2.new(1, -8, 1, -18), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, ZIndex = 5 }, f)
	Kit.creatureView(vp, c.id, c.shiny == true, c.mut, not isFound)
	if isFound then
		local income = Config.creatureIncome(c.id, c.shiny, c.size, c.mut, c.ench)
		Kit.text(f, { Text = "$" .. Kit.fmt(income) .. "/s", Size = UDim2.new(1, -6, 0, 14), Position = UDim2.fromOffset(3, 3), TextColor3 = Kit.COL.money, ZIndex = 8 })
		local tag = Config.variantTag(c.size, c.mut, c.shiny, c.ench)
		if tag ~= "" then
			local mut = Config.mutation(c.mut)
			Kit.text(f, { Text = tag, Size = UDim2.new(1, -6, 0, 12), Position = UDim2.new(0, 3, 1, -28), TextColor3 = mut.color or Kit.COL.gold, ZIndex = 8, strokeT = 1.5 })
		end
	end
	Kit.text(f, { Text = if isFound then info.name else "???", Size = UDim2.new(1, -6, 0, 15), Position = UDim2.new(0, 3, 1, -16), ZIndex = 8, strokeT = 1.5 })
	return f
end

function Kit.hex(s: string): Color3
	return hex(s)
end

return Kit
