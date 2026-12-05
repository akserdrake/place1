--!strict
-- Abrir un huevo en su PROPIO ESCENARIO (como otra pantalla): la cámara corta a un escenario
-- con fondo del color de la rareza, el huevo (con sus multiplicadores ya visibles) tiembla cada
-- vez más y estalla; la criatura sale como silueta mientras su nombre aparece letra a letra y
-- toma color. Después, la RULETA DEL ENCANTAMIENTO: puede tocarte x2, x3, x4, x7, x10, x25, x50.
-- La probabilidad es el titular grande de arriba. El jugador no se puede mover mientras dura.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local EggModel = require(ReplicatedStorage.Shared.EggModel)
local ModelAnimator = require(ReplicatedStorage.Shared.ModelAnimator)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)

local Hatch = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local new, tween = Fx.new, Fx.tween
local WHITE = Color3.new(1, 1, 1)
local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local STAGE = Vector3.new(0, 6000, 0) -- lejos de todo (los mundos del portal están a 3000)

local gui: ScreenGui
local busy = false
local skip = false

local function swait(t: number)
	local t0 = os.clock()
	while os.clock() - t0 < t and not skip do
		task.wait()
	end
end

local function oddsText(odds: number?): string
	if not odds then
		return ""
	end
	if odds >= 0.5 then
		return string.format("%d %%", math.floor(odds * 100 + 0.5))
	end
	return "1 entre " .. Config.formatNumber(math.max(1, math.floor(1 / odds + 0.5)))
end

-- Nivel de espectáculo según rareza, multiplicadores totales y lo improbable de la tirada
local function levelOf(res: { [string]: any }, ench: string?): number
	local order = Config.Rarities[Config.Creatures[res.id].rarity].order
	local o = res.odds or 1
	local oddsTier = if o < 1 / 100000 then 7 elseif o < 1 / 10000 then 6 elseif o < 1 / 1000 then 5 elseif o < 1 / 150 then 4 elseif o < 1 / 25 then 3 else 1
	local m = Config.totalMult(res.size, res.mut, ench, res.shiny)
	local multTier = if m >= 500 then 7 elseif m >= 100 then 6 elseif m >= 25 then 5 elseif m >= 7 then 4 elseif m >= 3 then 3 else 1
	return math.clamp(math.max(order, oddsTier, multTier), 1, 7)
end

----------------------------------------------------------------------
-- Interfaz
----------------------------------------------------------------------
local function label(props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, TextScaled = true,
		FontFace = FONT, TextColor3 = WHITE, Text = "", Visible = false, ZIndex = 20,
	}, gui)
	for k, v in props do
		(l :: any)[k] = v
	end
	new("UIStroke", { Thickness = 4, Color = Color3.new(0, 0, 0), LineJoinMode = Enum.LineJoinMode.Round }, l)
	return l
end

local function pop(l: GuiObject, from: number, t: number?)
	local s = l:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, l)
	;(s :: UIScale).Scale = from
	tween(s :: UIScale, t or 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

local flash: Frame
local oddsL: TextLabel
local oddsSub: TextLabel
local tagL: TextLabel
local rarityL: TextLabel
local nameL: TextLabel
local incomeL: TextLabel
local tapL: TextLabel
local reel: Frame
local reelText: TextLabel
local reelTitle: TextLabel

local function buildGui()
	gui = new("ScreenGui", { Name = "Hatch", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
	flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50 }, gui)
	-- LA PROBABILIDAD, en grande arriba
	oddsSub = label({ Size = UDim2.new(0.5, 0, 0, 26), Position = UDim2.fromScale(0.5, 0.06), Text = "PROBABILIDAD" })
	new("UISizeConstraint", { MaxSize = Vector2.new(400, 26) }, oddsSub)
	oddsL = label({ Size = UDim2.new(0.8, 0, 0, 70), Position = UDim2.fromScale(0.5, 0.13), TextColor3 = Color3.fromHex("ffe14a") })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 70) }, oddsL)
	tagL = label({ Size = UDim2.new(0.8, 0, 0, 34), Position = UDim2.fromScale(0.5, 0.21) })
	new("UISizeConstraint", { MaxSize = Vector2.new(800, 34) }, tagL)
	rarityL = label({ Size = UDim2.new(0.6, 0, 0, 34), Position = UDim2.fromScale(0.5, 0.71) })
	new("UISizeConstraint", { MaxSize = Vector2.new(500, 34) }, rarityL)
	nameL = label({ Size = UDim2.new(0.9, 0, 0, 70), Position = UDim2.fromScale(0.5, 0.78) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 70) }, nameL)
	incomeL = label({ Size = UDim2.new(0.6, 0, 0, 40), Position = UDim2.fromScale(0.5, 0.86), TextColor3 = Color3.fromHex("8cff6a") })
	new("UISizeConstraint", { MaxSize = Vector2.new(600, 40) }, incomeL)
	tapL = label({ Size = UDim2.new(0.5, 0, 0, 20), Position = UDim2.fromScale(0.5, 0.95), TextColor3 = Color3.fromRGB(220, 220, 230) })
	new("UISizeConstraint", { MaxSize = Vector2.new(400, 20) }, tapL)
	-- ruleta del encantamiento (a la derecha)
	reel = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -40, 0.45, 0), Size = UDim2.fromOffset(280, 150),
		BackgroundColor3 = Color3.fromHex("1c1e2e"), Visible = false, ZIndex = 20,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 16) }, reel)
	new("UIStroke", { Thickness = 4, Color = Color3.new(0, 0, 0) }, reel)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromHex("3a2a66"), Color3.fromHex("1c1e2e")), Rotation = 90 }, reel)
	reelTitle = new("TextLabel", { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 10), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = Color3.fromHex("d6b8ff"), Text = "✨ ENCANTAMIENTO", ZIndex = 21 }, reel)
	new("UIStroke", { Thickness = 2.5 }, reelTitle)
	reelText = new("TextLabel", { Size = UDim2.new(1, -20, 0, 80), Position = UDim2.fromOffset(10, 52), BackgroundTransparency = 1, TextScaled = true, FontFace = FONT, TextColor3 = WHITE, Text = "", ZIndex = 21 }, reel)
	new("UIStroke", { Thickness = 4 }, reelText)
	local fit = new("UIScale", {}, reel)
	local function doFit()
		fit.Scale = math.clamp(camera.ViewportSize.Y / 900, 0.6, 1.1)
	end
	doFit()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(doFit)
end

local function doFlash(t: number, color: Color3?)
	flash.BackgroundColor3 = color or WHITE
	flash.BackgroundTransparency = 0
	tween(flash, t, { BackgroundTransparency = 1 })
end

----------------------------------------------------------------------
-- El escenario (se construye una vez)
----------------------------------------------------------------------
type Stage = { folder: Folder, panels: { BasePart }, floor: BasePart, rays: { Beam }, motes: ParticleEmitter, light: PointLight }
local stage: Stage

local function buildStage()
	local folder = new("Folder", { Name = "HatchStage" }, workspace)
	local function part(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
		local p = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic,
		}, folder)
		if shape then
			p.Shape = shape
		end
		return p
	end
	-- suelo: tarima redonda con borde dorado
	local floor = part(Vector3.new(2, 40, 40), CFrame.new(STAGE + Vector3.new(0, -1, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromHex("2a2440"), Enum.Material.Plastic, Enum.PartType.Cylinder)
	part(Vector3.new(1.4, 14, 14), CFrame.new(STAGE + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromHex("ffd23a"), Enum.Material.Plastic, Enum.PartType.Cylinder)
	part(Vector3.new(1.6, 11.5, 11.5), CFrame.new(STAGE + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromHex("3a3458"), Enum.Material.Plastic, Enum.PartType.Cylinder)
	-- fondo: media cúpula de paneles detrás del huevo (se tiñe con la rareza)
	local panels = {}
	for k = 0, 22 do
		local a = math.rad(-110 + k * (220 / 22))
		local pos = STAGE + Vector3.new(math.sin(a) * 70, 30, -math.cos(a) * 70)
		table.insert(panels, part(Vector3.new(21, 90, 2), CFrame.lookAt(pos, Vector3.new(STAGE.X, pos.Y, STAGE.Z)), Color3.fromHex("3a2a66")))
	end
	part(Vector3.new(220, 2, 160), CFrame.new(STAGE + Vector3.new(0, -2.2, -40)), Color3.fromHex("1a1530"))
	-- rayos de luz detrás (abanico) que giran
	local center = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(STAGE + Vector3.new(0, 6, -50)) }, folder)
	local c0 = new("Attachment", {}, center)
	local rays = {}
	for k = 1, 12 do
		local a = k / 12 * math.pi * 2
		local tip = new("Attachment", { Position = Vector3.new(math.cos(a) * 80, math.sin(a) * 80, 0) }, center)
		table.insert(rays, new("Beam", {
			Attachment0 = c0, Attachment1 = tip, Width0 = 2, Width1 = 26, FaceCamera = false, LightEmission = 0.6,
			LightInfluence = 0, Segments = 1, Color = ColorSequence.new(WHITE), Transparency = NumberSequence.new(0.55, 1),
		}, center))
	end
	-- motas flotando
	local moteHolder = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.new(60, 30, 20), CFrame = CFrame.new(STAGE + Vector3.new(0, 12, -20)) }, folder)
	local motes = new("ParticleEmitter", {
		Texture = Fx.SPARK, Rate = 25, Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 180), Shape = Enum.ParticleEmitterShape.Box, LightEmission = 0.6,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 0) }),
	}, moteHolder)
	local light = new("PointLight", { Range = 40, Brightness = 1.5, Color = WHITE }, new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one,
		CFrame = CFrame.new(STAGE + Vector3.new(0, 14, 12)),
	}, folder))
	stage = { folder = folder, panels = panels, floor = floor, rays = rays, motes = motes, light = light }
	RunService.RenderStepped:Connect(function(dt)
		if busy then
			center.CFrame = center.CFrame * CFrame.Angles(0, 0, dt * 0.25)
		end
	end)
end

local function tintStage(color: Color3, t: number?)
	for k, p in stage.panels do
		tween(p, t or 0.6, { Color = color:Lerp(Color3.new(0, 0, 0), 0.55 + (k % 2) * 0.08) })
	end
	tween(stage.floor, t or 0.6, { Color = color:Lerp(Color3.new(0, 0, 0), 0.7) })
	for _, r in stage.rays do
		r.Color = ColorSequence.new(color:Lerp(WHITE, 0.4))
	end
	stage.motes.Color = ColorSequence.new(color:Lerp(WHITE, 0.5))
	stage.light.Color = color:Lerp(WHITE, 0.6)
end

----------------------------------------------------------------------
-- La cinemática
----------------------------------------------------------------------
local function snapshot(model: Model): { [BasePart]: Color3 }
	local out = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			out[p] = p.Color
		end
	end
	return out
end

function Hatch.play(_eggCF: CFrame, res: { [string]: any }, _inside: Vector3?)
	if busy then
		return
	end
	busy = true
	local folder = new("Folder", { Name = "HatchFx" }, workspace)
	local hidden = {}
	local ok, err = pcall(function()
		local info = Config.Creatures[res.id]
		local rarity = Config.Rarities[info.rarity]
		local rc = rarity.color
		local size = Config.size(res.size)
		local level0 = levelOf(res, nil)
		skip = false

		-- todo preparado ANTES del corte (sin tirones)
		local eggScale = 1.4 * math.sqrt(size.scale or 1)
		local egg = EggModel.build(res.world or 1, eggScale, res.mut)
		local h = egg:GetAttribute("Height") :: number
		local eggCF = CFrame.new(STAGE + Vector3.new(0, 0.9, 0))
		egg:PivotTo(eggCF)
		egg.Parent = folder
		local creature = CreatureModel.build(res.id, false, 1.3 * (size.scale or 1), res.mut)
		local colors = snapshot(creature)
		local unit = creature:GetScale()
		local _, ext0 = creature:GetBoundingBox()
		for p in colors do
			p.Color = Color3.fromRGB(12, 10, 18)
		end
		creature:ScaleTo(unit * 0.05)
		creature:PivotTo(CFrame.new(STAGE + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.pi, 0))
		creature.Parent = folder
		local anim
		pcall(function()
			anim = ModelAnimator.new(creature, CreatureModel.data(res.id), CreatureModel.clips(res.id))
			anim:Play("Idle", true, 0)
		end)

		-- corte al escenario
		Fx.freeze(true)
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "Reveal" then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
		gui.Enabled = true
		for _, l in { oddsL, oddsSub, tagL, rarityL, nameL, incomeL, tapL } do
			l.Visible = false
		end
		reel.Visible = false
		doFlash(0.5)
		Sounds.play("whoosh", 0.6)
		Sounds.duck(0.15, 0.4)
		tintStage(rc, 0)
		Fx.startCamera()
		local camDist = 14 + h * 1.2
		Fx.cam.base = CFrame.lookAt(STAGE + Vector3.new(0, h * 0.55 + 2, camDist + 6), STAGE + Vector3.new(0, h * 0.5, 0))
		camera.FieldOfView = 55
		local camV = new("CFrameValue", { Value = Fx.cam.base })
		camV.Changed:Connect(function(v)
			Fx.cam.base = v
		end)
		tween(camV, 4, { Value = CFrame.lookAt(STAGE + Vector3.new(0, h * 0.5 + 1.5, camDist), STAGE + Vector3.new(0, h * 0.5, 0)) }, Enum.EasingStyle.Sine)

		-- titular: probabilidad y multiplicadores del huevo
		oddsSub.Visible = true
		oddsL.Text = oddsText((res.odds or 1) / math.max(res.enchOdds or 1, 1e-9))
		oddsL.Visible = true
		pop(oddsL, 0.3)
		local eggTag = Config.variantTag(res.size, res.mut, res.shiny, nil)
		if eggTag ~= "" then
			tagL.Text = eggTag .. "  ·  x" .. Config.formatNumber(Config.totalMult(res.size, res.mut, nil, res.shiny))
			tagL.TextColor3 = Config.mutation(res.mut).color or Color3.fromHex("ffe14a")
			tagL.Visible = true
			pop(tagL, 0.3)
		end
		tapL.Text = "Toca para saltar"
		tapL.Visible = true

		-- 1) el huevo tiembla cada vez más y brilla
		local _, stopDrone = Sounds.loop("drone", 0.35)
		local glowA = Fx.anchor(folder, CFrame.new(STAGE + Vector3.new(0, h * 0.5 + 0.9, 0)), Vector3.one * h)
		local sparks = new("ParticleEmitter", {
			Texture = Fx.SPARK, Rate = 8, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(3, 8),
			SpreadAngle = Vector2.new(180, 180), LightEmission = 0.7, Shape = Enum.ParticleEmitterShape.Sphere,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
			Color = ColorSequence.new(WHITE, rc),
		}, glowA)
		local halo = Fx.ring(folder, CFrame.new(STAGE + Vector3.new(0, 0.9, 0)), h * 0.8, 0.5, rc)
		local duration = 1.8 + level0 * 0.3
		local t0 = os.clock()
		local nextTick = 0
		while os.clock() - t0 < duration and not skip do
			local k = (os.clock() - t0) / duration
			local t = os.clock()
			local amp = math.rad(3 + k * k * 20)
			local freq = 9 + k * 24
			egg:PivotTo(eggCF * CFrame.Angles(math.sin(t * freq) * amp * 0.6, math.sin(t * 1.5) * 0.3, math.sin(t * freq * 1.1) * amp) + Vector3.new(0, k * k * 0.8, 0))
			sparks.Rate = 8 + k * 90
			Fx.setRingRadius(halo, h * (0.8 + k * 0.5))
			Fx.shake(k * k * (0.2 + level0 * 0.05))
			if k > nextTick then
				nextTick += 0.2 - k * 0.12
				Sounds.play("tick", 0.3, 0.8 + k * 0.8)
			end
			RunService.RenderStepped:Wait()
		end
		skip = false

		-- 2) estalla
		stopDrone(0.1)
		doFlash(0.45, WHITE:Lerp(rc, 0.3))
		Fx.shake(1 + level0 * 0.12)
		Sounds.play("crack", 1)
		Sounds.play("boom", 0.6, 1.2)
		local center = STAGE + Vector3.new(0, h * 0.5 + 0.9, 0)
		Fx.shockwave(folder, center, rc, 26 + level0 * 6, 0.7)
		Fx.burst(folder, center, { WHITE, rc }, 50 + level0 * 20, 40)
		for _, p in egg:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				p.Anchored = false
				p.CanCollide = false
				local dir = (p.Position - center)
				dir = if dir.Magnitude < 0.1 then Vector3.yAxis else dir.Unit
				p.AssemblyLinearVelocity = dir * math.random(20, 40) + Vector3.new(0, math.random(15, 30), 0)
				p.AssemblyAngularVelocity = Vector3.new(math.random(-15, 15), math.random(-15, 15), math.random(-15, 15))
				task.delay(1.2, function()
					if p.Parent then
						p:Destroy()
					end
				end)
			end
		end
		sparks.Enabled = false
		halo:Destroy()

		-- 3) la criatura sale como silueta, creciendo con rebote
		local scaleV = new("NumberValue", { Value = 0.05 })
		tween(scaleV, 0.7, { Value = 1 }, Enum.EasingStyle.Back)
		local spin = new("NumberValue", { Value = math.pi * 4 })
		tween(spin, 1, { Value = 0 }, Enum.EasingStyle.Quart)
		local animConn = RunService.RenderStepped:Connect(function(dt)
			creature:ScaleTo(unit * math.max(0.05, scaleV.Value))
			creature:PivotTo(CFrame.new(STAGE + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, math.pi + spin.Value, 0))
			if anim then
				anim:Step(dt)
			end
		end)
		local look = STAGE + Vector3.new(0, ext0.Y * 0.45, 0)
		tween(camV, 1.2, { Value = CFrame.lookAt(look + Vector3.new(0, ext0.Y * 0.15, 10 + ext0.Y * 1.3), look) }, Enum.EasingStyle.Quart)

		-- 4) el nombre letra a letra
		local letters = {}
		for _, cp in utf8.codes(info.name) do
			table.insert(letters, utf8.char(cp))
		end
		local shown = {}
		local function render()
			local out = {}
			for k, ch in letters do
				if ch == " " then
					table.insert(out, "   ")
				else
					table.insert(out, if shown[k] then ch else "_")
				end
			end
			nameL.Text = table.concat(out, "")
		end
		nameL.TextColor3 = WHITE
		render()
		nameL.Visible = true
		pop(nameL, 0.4)
		local order = {}
		for k, ch in letters do
			if ch ~= " " then
				table.insert(order, k)
			end
		end
		for k = #order, 2, -1 do
			local j = math.random(1, k)
			order[k], order[j] = order[j], order[k]
		end
		local per = (0.8 + level0 * 0.15) / math.max(1, #order)
		for k, idx in order do
			if k == #order then
				swait(0.3 + level0 * 0.08)
			else
				swait(per)
			end
			shown[idx] = true
			render()
			Sounds.play("tick", 0.4, 1 + k * 0.04)
			pop(nameL, 1.12, 0.15)
		end
		skip = false

		-- 5) revelado
		doFlash(0.4)
		for p, c in colors do
			if p.Parent then
				tween(p, 0.35, { Color = c })
			end
		end
		nameL.Text = info.name
		nameL.TextColor3 = rc:Lerp(WHITE, 0.15)
		pop(nameL, 1.5)
		rarityL.Text = string.upper(rarity.name)
		rarityL.TextColor3 = rc
		rarityL.Visible = true
		pop(rarityL, 0.3)
		Fx.shake(0.4 + level0 * 0.1)
		Sounds.play(if level0 >= 4 then "excellent" else "chime", 0.9)
		Fx.burst(folder, look, { rc, WHITE }, 40, 28)
		local income = Config.creatureIncome(res.id, res.shiny, res.size, res.mut, nil)
		incomeL.Text = "$" .. Config.formatNumber(income) .. "/s"
		incomeL.Visible = true
		pop(incomeL, 0.3)
		swait(0.8)
		skip = false

		-- 6) RULETA DEL ENCANTAMIENTO: gira y se va frenando
		local list = Config.Enchants
		local result = Config.enchant(res.ench)
		reel.Visible = true
		pop(reel, 0.4)
		reelText.Text = ""
		local spins = 18 + level0 * 2
		local idx = 1
		for k = 1, spins do
			if k == spins then
				for i, e in list do
					if e.key == result.key then
						idx = i
					end
				end
			else
				idx = (idx % #list) + 1
			end
			local e = list[idx]
			reelText.Text = if e.mult == 1 then "—" else "x" .. e.mult
			reelText.TextColor3 = e.color or Color3.fromRGB(200, 200, 210)
			pop(reelText, 1.18, 0.08)
			Sounds.play("click", 0.45, 0.8 + (k / spins) * 0.6)
			task.wait(if skip then 0.01 else 0.04 + (k / spins) ^ 3 * 0.38)
		end
		skip = false
		local finalLevel = levelOf(res, res.ench)
		if result.mult > 1 then
			local ec = result.color or Color3.fromHex("c080ff")
			reelText.Text = "x" .. result.mult .. "!"
			reelTitle.Text = "✨ ¡ENCANTADO!"
			pop(reel, 1.4, 0.4)
			doFlash(0.45, ec)
			Fx.shake(0.8 + result.mult * 0.03)
			Fx.burst(folder, look, { ec, WHITE }, 60 + result.mult * 2, 40)
			Fx.shockwave(folder, look, ec, 30, 0.7)
			Sounds.play("star", 0.9)
			Sounds.play("excellent", 0.7, 1.1)
			tintStage(ec, 0.5)
			new("ParticleEmitter", {
				Texture = Fx.SPARK, Rate = 20, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 3),
				SpreadAngle = Vector2.new(180, 180), LightEmission = 0.7, Color = ColorSequence.new(ec, WHITE),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 0) }),
			}, creature.PrimaryPart)
			new("Highlight", { FillColor = ec, FillTransparency = 0.75, OutlineColor = ec, OutlineTransparency = 0.2 }, creature)
			local v = new("NumberValue", { Value = income })
			v.Changed:Connect(function(x)
				incomeL.Text = "$" .. Config.formatNumber(x) .. "/s"
			end)
			tween(v, 0.7, { Value = income * result.mult }, Enum.EasingStyle.Quart)
			pop(incomeL, 1.6, 0.4)
			task.delay(0.8, function()
				v:Destroy()
			end)
		else
			reelText.Text = "Sin encantamiento"
			reelText.TextColor3 = Color3.fromRGB(180, 180, 190)
			Sounds.play("swish", 0.5)
		end
		-- la probabilidad final (huevo x encantamiento)
		oddsL.Text = oddsText(res.odds)
		pop(oddsL, 1.4)
		if finalLevel >= 5 then
			for _ = 1, 3 do
				Fx.lightning(folder, look + Vector3.new(math.random(-18, 18), 30, math.random(-14, -4)), look, rc)
				task.wait(0.12)
			end
		end

		-- 7) espera a que toques (o se cierra sola)
		tapL.Text = "Toca para continuar"
		local hold = 2.6 + finalLevel * 0.35
		local h0 = os.clock()
		while os.clock() - h0 < hold and not skip do
			task.wait()
		end

		doFlash(0.6)
		Sounds.play("whoosh", 0.6)
		Sounds.duck(1, 1.5)
		task.wait(0.15)
		animConn:Disconnect()
		scaleV:Destroy()
		spin:Destroy()
		camV:Destroy()
		reelTitle.Text = "✨ ENCANTAMIENTO"
	end)
	if not ok then
		warn("[Hatch] " .. tostring(err))
	end
	folder:Destroy()
	Fx.stopCamera()
	camera.FieldOfView = 70
	gui.Enabled = false
	reel.Visible = false
	for _, g in hidden do
		g.Enabled = true
	end
	Fx.freeze(false)
	busy = false
end

function Hatch.isBusy(): boolean
	return busy
end

function Hatch.init()
	buildGui()
	buildStage()
	UserInputService.InputBegan:Connect(function(input)
		if not busy then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space then
			skip = true
		end
	end)
end

return Hatch
