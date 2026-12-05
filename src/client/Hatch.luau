--!strict
-- Abrir un huevo, en el mundo (como en los juegos de prado): la cámara baja junto al huevo,
-- el huevo tiembla cada vez más y brilla, estalla en pedazos y la criatura aparece como una
-- SILUETA negra mientras su nombre se descubre letra a letra. Al completarse toma color y
-- luego van saliendo sus variantes: el TAMAÑO la hace crecer de golpe (con temblor) y la
-- MUTACIÓN la tiñe. Todo escala con la rareza y lo improbable de la tirada.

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

local gui: ScreenGui
local busy = false
local skip = false

local function swait(t: number)
	local t0 = os.clock()
	while os.clock() - t0 < t and not skip do
		task.wait()
	end
end

local function levelOf(res: { [string]: any }): number
	local order = Config.Rarities[Config.Creatures[res.id].rarity].order
	local o = res.odds or 1
	local oddsTier = if o < 1 / 10000 then 6 elseif o < 1 / 1000 then 5 elseif o < 1 / 150 then 4 elseif o < 1 / 25 then 3 else 1
	local lvl = math.max(order, oddsTier)
	if res.shiny then
		lvl += 1
	end
	if Config.size(res.size).mult >= 6 or Config.mutation(res.mut).mult >= 8 then
		lvl += 1
	end
	return math.clamp(lvl, 1, 7)
end

local function oddsText(odds: number?): string
	if not odds then
		return ""
	end
	if odds >= 0.5 then
		return string.format("Probabilidad: %d %%", math.floor(odds * 100 + 0.5))
	end
	return "Probabilidad: 1 entre " .. Config.formatNumber(math.max(1, math.floor(1 / odds + 0.5)))
end

----------------------------------------------------------------------
-- Interfaz (texto grande abajo, como en el vídeo de referencia)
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
local edges: Frame
local nameL: TextLabel
local incomeL: TextLabel
local rarityL: TextLabel
local tagL: TextLabel
local oddsL: TextLabel
local tapL: TextLabel

local function setEdges(color: Color3, strength: number)
	for _, e in edges:GetChildren() do
		if e:IsA("Frame") then
			e.BackgroundColor3 = color
			local g = e:FindFirstChildOfClass("UIGradient") :: UIGradient
			g.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - strength), NumberSequenceKeypoint.new(0.2, 1),
				NumberSequenceKeypoint.new(0.8, 1), NumberSequenceKeypoint.new(1, 1 - strength),
			})
		end
	end
end

local function buildGui()
	gui = new("ScreenGui", { Name = "Hatch", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 40, Enabled = false }, player:WaitForChild("PlayerGui"))
	edges = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, gui)
	for _, rot in { 0, 90 } do
		local e = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5 }, edges)
		new("UIGradient", { Rotation = rot }, e)
	end
	flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 50 }, gui)
	tagL = label({ Size = UDim2.new(0.9, 0, 0, 60), Position = UDim2.fromScale(0.5, 0.17) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 60) }, tagL)
	rarityL = label({ Size = UDim2.new(0.6, 0, 0, 34), Position = UDim2.fromScale(0.5, 0.71) })
	new("UISizeConstraint", { MaxSize = Vector2.new(500, 34) }, rarityL)
	nameL = label({ Size = UDim2.new(0.9, 0, 0, 74), Position = UDim2.fromScale(0.5, 0.79) })
	new("UISizeConstraint", { MaxSize = Vector2.new(900, 74) }, nameL)
	incomeL = label({ Size = UDim2.new(0.6, 0, 0, 40), Position = UDim2.fromScale(0.5, 0.865), TextColor3 = Color3.fromHex("8cff6a") })
	new("UISizeConstraint", { MaxSize = Vector2.new(600, 40) }, incomeL)
	oddsL = label({ Size = UDim2.new(0.6, 0, 0, 24), Position = UDim2.fromScale(0.5, 0.915) })
	new("UISizeConstraint", { MaxSize = Vector2.new(500, 24) }, oddsL)
	tapL = label({ Size = UDim2.new(0.5, 0, 0, 20), Position = UDim2.fromScale(0.5, 0.955), TextColor3 = Color3.fromRGB(220, 220, 230) })
	new("UISizeConstraint", { MaxSize = Vector2.new(400, 20) }, tapL)
end

local function doFlash(t: number, color: Color3?)
	flash.BackgroundColor3 = color or WHITE
	flash.BackgroundTransparency = 0
	tween(flash, t, { BackgroundTransparency = 1 })
end

----------------------------------------------------------------------
-- Modelo: colores originales / silueta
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

local function silhouette(colors: { [BasePart]: Color3 })
	for p in colors do
		p.Color = Color3.fromRGB(12, 10, 18)
	end
end

local function recolor(colors: { [BasePart]: Color3 }, t: number)
	for p, c in colors do
		if p.Parent then
			tween(p, t, { Color = c })
		end
	end
end

----------------------------------------------------------------------
-- La cinemática
----------------------------------------------------------------------
function Hatch.play(eggCF: CFrame, res: { [string]: any }, inside: Vector3?)
	if busy then
		return
	end
	busy = true
	local ok, err = pcall(function()
		local info = Config.Creatures[res.id]
		local rarity = Config.Rarities[info.rarity]
		local rc = rarity.color
		local level = levelOf(res)
		local size = Config.size(res.size)
		local mut = Config.mutation(res.mut)
		local folder = new("Folder", { Name = "HatchFx" }, workspace)
		skip = false
		gui.Enabled = true
		for _, l in { nameL, incomeL, rarityL, tagL, oddsL, tapL } do
			l.Visible = false
		end
		setEdges(rc, 0)

		-- ocultar el resto de la interfaz
		local hidden = {}
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled and g.Name ~= "Reveal" then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end

		-- huevo local (el del servidor ya se ha quitado)
		local eggScale = 1.2 * math.sqrt(size.scale or 1)
		local egg = EggModel.build(res.world or 1, eggScale, res.mut)
		egg:PivotTo(eggCF)
		egg.Parent = folder
		local h = egg:GetAttribute("Height") :: number
		local ground = eggCF.Position
		local center = ground + Vector3.new(0, h * 0.5, 0)

		-- cámara: baja junto al huevo y gira despacio
		Fx.startCamera()
		-- la cámara se pone del lado de DENTRO del recinto (no detrás de la valla)
		local look = ((inside or camera.CFrame.Position) - ground) * Vector3.new(1, 0, 1)
		local ang = math.atan2(look.Z, look.X)
		local orbit = { a = ang, a0 = ang, r = 24, h = 12, rGoal = 12 + h, hGoal = 4 + h * 0.4, speed = 0.12, look = center }
		local t00 = os.clock()
		local orbitConn = RunService.RenderStepped:Connect(function(dt)
			-- balanceo suave a un lado y a otro en vez de dar la vuelta entera
			orbit.a = orbit.a0 + math.sin((os.clock() - t00) * 0.35) * 0.45
			orbit.r += (orbit.rGoal - orbit.r) * math.min(1, dt * 2.2)
			orbit.h += (orbit.hGoal - orbit.h) * math.min(1, dt * 2.2)
			Fx.cam.base = CFrame.lookAt(ground + Vector3.new(math.cos(orbit.a) * orbit.r, orbit.h, math.sin(orbit.a) * orbit.r), orbit.look)
		end)
		tween(camera, 0.6, { FieldOfView = 60 })

		-- 1) el huevo tiembla cada vez más, brilla y suelta chispas
		local glowBall = Fx.ball(folder, center, h * 1.2, rc, Enum.Material.ForceField, 1)
		local light = new("PointLight", { Color = rc, Range = 20, Brightness = 0 }, glowBall)
		local sparkA = Fx.anchor(folder, CFrame.new(center), Vector3.one * h)
		local sparks = new("ParticleEmitter", {
			Texture = Fx.SPARK, Rate = 10, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(4, 10),
			SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) }),
			Color = ColorSequence.new(WHITE, rc), Shape = Enum.ParticleEmitterShape.Sphere,
		}, sparkA)
		local halo = Fx.ring(folder, CFrame.new(ground + Vector3.new(0, 0.3, 0)), h * 0.9, 0.6, rc)
		Sounds.duck(0.15, 0.5)
		local _, stopDrone = Sounds.loop("drone", 0.4)
		local duration = 1.6 + level * 0.35
		local t0 = os.clock()
		local nextTick = 0
		while os.clock() - t0 < duration and not skip do
			local k = (os.clock() - t0) / duration
			local t = os.clock()
			local amp = math.rad(3 + k * k * 22)
			local freq = 10 + k * 26
			egg:PivotTo(eggCF * CFrame.Angles(math.sin(t * freq) * amp * 0.6, math.sin(t * 2) * 0.2, math.sin(t * freq * 1.1) * amp) + Vector3.new(0, k * k * 0.8, 0))
			glowBall.Transparency = 1 - k * 0.55
			light.Brightness = k * 6
			sparks.Rate = 10 + k * 120
			Fx.setRingRadius(halo, h * (0.9 + k * 0.6))
			Fx.shake(k * k * (0.25 + level * 0.06))
			if k > nextTick then
				nextTick += 0.18 - k * 0.1
				Sounds.play("tick", 0.3, 0.8 + k * 0.8)
			end
			setEdges(rc, k * 0.22)
			RunService.RenderStepped:Wait()
		end

		-- 2) estalla: los trozos del huevo salen volando
		doFlash(0.5, WHITE:Lerp(rc, 0.3))
		Fx.shake(1 + level * 0.15)
		stopDrone(0.1)
		Sounds.play("crack", 1)
		Sounds.play("boom", 0.7, 1.2)
		Fx.shockwave(folder, center, rc, 30 + level * 8, 0.8)
		Fx.groundWave(folder, ground + Vector3.new(0, 0.3, 0), rc, 22 + level * 4, 0.9)
		Fx.burst(folder, center, { WHITE, rc }, 60 + level * 25, 45)
		for _, p in egg:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				p.Anchored = false
				p.CanCollide = true
				local dir = (p.Position - center)
				dir = if dir.Magnitude < 0.1 then Vector3.yAxis else dir.Unit
				p.AssemblyLinearVelocity = dir * math.random(25, 45) + Vector3.new(0, math.random(20, 35), 0)
				p.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), math.random(-20, 20))
				task.delay(1.6, function()
					if p.Parent then
						tween(p, 0.5, { Transparency = 1 })
					end
				end)
			end
		end
		sparks.Enabled = false
		tween(glowBall, 0.5, { Transparency = 1 })
		halo:Destroy()

		-- 3) la criatura aparece como silueta negra, creciendo con rebote
		local baseScale = 1.15
		local creature = CreatureModel.build(res.id, false, baseScale, nil)
		local colors = snapshot(creature)
		silhouette(colors)
		local unit = creature:GetScale()
		local _, ext0 = creature:GetBoundingBox()
		creature:ScaleTo(unit * 0.05)
		local facing = CFrame.lookAt(ground, ground + (Fx.cam.base.Position - ground) * Vector3.new(1, 0, 1))
		creature:PivotTo(facing)
		creature.Parent = folder
		local anim
		pcall(function()
			anim = ModelAnimator.new(creature, CreatureModel.data(res.id), CreatureModel.clips(res.id))
			anim:Play("Idle", true, 0)
		end)
		local scaleV = new("NumberValue", { Value = 0.05 })
		local targetScale = 1
		tween(scaleV, 0.7, { Value = targetScale }, Enum.EasingStyle.Back)
		local spin = new("NumberValue", { Value = math.pi * 4 })
		tween(spin, 1, { Value = 0 }, Enum.EasingStyle.Quart)
		local animConn = RunService.RenderStepped:Connect(function(dt)
			creature:ScaleTo(unit * math.max(0.05, scaleV.Value))
			creature:PivotTo(facing * CFrame.Angles(0, spin.Value, 0))
			if anim then
				anim:Step(dt)
			end
		end)
		orbit.look = ground + Vector3.new(0, ext0.Y * 0.45, 0)
		orbit.rGoal = 12 + ext0.Y * 1.2
		orbit.hGoal = 3 + ext0.Y * 0.5
		orbit.speed = 0.08

		-- 4) el nombre se descubre letra a letra (huecos "_")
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
		tapL.Text = "Toca para saltar"
		tapL.Visible = true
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
		local per = (0.9 + level * 0.2) / math.max(1, #order)
		for k, idx in order do
			if k == #order then
				swait(0.3 + level * 0.1) -- la última letra se hace esperar
			else
				swait(per)
			end
			shown[idx] = true
			render()
			Sounds.play("tick", 0.4, 1 + k * 0.04)
			pop(nameL, 1.12, 0.15)
		end
		skip = false

		-- 5) ¡revelado! toma color, rareza y dinero
		doFlash(0.45)
		recolor(colors, 0.35)
		nameL.Text = info.name
		nameL.TextColor3 = rc:Lerp(WHITE, 0.15)
		pop(nameL, 1.5)
		rarityL.Text = string.upper(rarity.name)
		rarityL.TextColor3 = rc
		rarityL.Visible = true
		pop(rarityL, 0.3)
		setEdges(rc, 0.28)
		Fx.shake(0.4 + level * 0.12)
		Sounds.play(if level >= 4 then "excellent" else "chime", 0.9)
		Fx.burst(folder, orbit.look, { rc, WHITE }, 40, 30)
		local income = Config.creatureIncome(res.id, false, nil, nil)
		incomeL.Text = "$" .. Config.formatNumber(income) .. "/s"
		incomeL.Visible = true
		pop(incomeL, 0.3)
		if level >= 5 then
			for k = 1, 4 do
				Fx.lightning(folder, orbit.look + Vector3.new(math.random(-20, 20), 30, math.random(-20, 20)), orbit.look, rc)
				task.wait(0.12)
				local _ = k
			end
		end
		swait(0.9)
		skip = false

		-- 6) variantes: cada una con su golpe
		local tagParts = {}
		local function showTag(text: string, color: Color3)
			table.insert(tagParts, text)
			tagL.Text = table.concat(tagParts, "  ·  ")
			tagL.TextColor3 = color
			tagL.Visible = true
			pop(tagL, 2.2, 0.4)
		end
		local function bumpIncome(newIncome: number)
			local from = income
			income = newIncome
			local v = new("NumberValue", { Value = from })
			v.Changed:Connect(function(x)
				incomeL.Text = "$" .. Config.formatNumber(x) .. "/s"
			end)
			tween(v, 0.6, { Value = newIncome }, Enum.EasingStyle.Quart)
			task.delay(0.7, function()
				v:Destroy()
			end)
			pop(incomeL, 1.6, 0.4)
		end
		if size.mult > 1 then
			-- ¡crece de golpe!
			Sounds.play("boom", 0.8, 1.3)
			showTag("¡" .. size.name .. "! x" .. size.mult, Color3.fromHex("ffe14a"))
			tween(scaleV, 0.6, { Value = size.scale or 1 }, Enum.EasingStyle.Elastic)
			Fx.shake(1.2 + size.mult * 0.05)
			Fx.shockwave(folder, orbit.look, Color3.fromHex("ffe14a"), 26 * (size.scale or 1), 0.7)
			Fx.groundWave(folder, ground + Vector3.new(0, 0.3, 0), Color3.fromHex("ffe14a"), 30, 0.8)
			tween(camera, 0.15, { FieldOfView = 75 })
			task.delay(0.2, function()
				tween(camera, 0.8, { FieldOfView = 60 })
			end)
			orbit.rGoal *= (size.scale or 1) * 0.8
			orbit.hGoal *= (size.scale or 1) * 0.8
			orbit.look = ground + Vector3.new(0, ext0.Y * 0.45 * (size.scale or 1), 0)
			bumpIncome(income * size.mult)
			swait(1.1)
			skip = false
		end
		if mut.color then
			-- se tiñe con un estallido del color de la mutación
			Sounds.play("star", 0.9)
			showTag("¡" .. mut.name .. "! x" .. mut.mult, mut.color)
			-- mismo modelo con la mutación: copiamos sus colores pieza a pieza (mismo orden)
			local m2 = CreatureModel.build(res.id, false, baseScale, res.mut)
			local list2 = {}
			for _, p in m2:GetDescendants() do
				if p:IsA("BasePart") then
					table.insert(list2, p.Color)
				end
			end
			m2:Destroy()
			local k2 = 0
			for _, p in creature:GetDescendants() do
				if p:IsA("BasePart") then
					k2 += 1
					if list2[k2] then
						tween(p, 0.5, { Color = list2[k2] })
					end
				end
			end
			doFlash(0.4, mut.color)
			Fx.shake(1 + mut.mult * 0.02)
			Fx.burst(folder, orbit.look, { mut.color, WHITE }, 80, 40)
			Fx.shockwave(folder, orbit.look, mut.color, 34, 0.8)
			local pe = new("ParticleEmitter", {
				Texture = Fx.SPARK, Rate = 14, Lifetime = NumberRange.new(0.8, 1.4), Speed = NumberRange.new(1, 3),
				SpreadAngle = Vector2.new(180, 180), LightEmission = 1, Color = ColorSequence.new(mut.color),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) }),
			}, creature.PrimaryPart)
			local _ = pe
			setEdges(mut.color, 0.3)
			bumpIncome(income * mut.mult)
			swait(1.1)
			skip = false
		end
		if res.shiny then
			Sounds.play("star", 0.8, 1.3)
			showTag("¡BRILLANTE! x" .. Config.ShinyMultiplier, Color3.fromHex("fff27a"))
			Fx.burst(folder, orbit.look, { Color3.fromHex("fff27a"), WHITE }, 60, 30)
			Fx.shake(0.8)
			bumpIncome(income * Config.ShinyMultiplier)
			swait(1)
			skip = false
		end
		oddsL.Text = oddsText(res.odds)
		oddsL.Visible = res.odds ~= nil
		pop(oddsL, 0.3)

		-- 7) espera a que toques (o se cierra sola)
		tapL.Text = "Toca para continuar"
		local hold = 2.5 + level * 0.4
		local h0 = os.clock()
		while os.clock() - h0 < hold and not skip do
			task.wait()
		end

		doFlash(0.6)
		Sounds.play("whoosh", 0.6)
		Sounds.duck(1, 1.5)
		task.wait(0.15)
		orbitConn:Disconnect()
		animConn:Disconnect()
		scaleV:Destroy()
		spin:Destroy()
		folder:Destroy()
		Fx.stopCamera()
		camera.FieldOfView = 70
		gui.Enabled = false
		for _, g in hidden do
			g.Enabled = true
		end
	end)
	if not ok then
		warn("[Hatch] " .. tostring(err))
		Fx.stopCamera()
		gui.Enabled = false
		local f = workspace:FindFirstChild("HatchFx")
		if f then
			f:Destroy()
		end
		for _, g in player.PlayerGui:GetChildren() do
			if g:IsA("ScreenGui") and (g.Name == "TopBar" or g.Name == "HUD" or g.Name == "Action" or g.Name == "Hotbar") then
				g.Enabled = true
			end
		end
	end
	busy = false
end

function Hatch.isBusy(): boolean
	return busy
end

function Hatch.init()
	buildGui()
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
