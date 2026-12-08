--!strict
-- Burbujas de multiplicador mientras lees: bolas de cristal en 3D que flotan junto a ti.
-- Tocas una, revienta (gotas, anillo y "pop") y el maná va x2 o x3 durante unos segundos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local World = require(script.Parent.World)
local Sounds = require(script.Parent.Sounds)
local Fx = require(script.Parent.Fx)
local Kit = require(script.Parent.Kit)

local new, text, corner, stroke = Kit.new, Kit.text, Kit.corner, Kit.stroke
local hex = Color3.fromHex
local WHITE = Color3.new(1, 1, 1)

local Bubbles = {}

local player = Players.LocalPlayer

local LOOK = {
	[2] = { main = hex("6fd6ff"), deep = hex("2f7bff"), size = 2.6 },
	[3] = { main = hex("ff9ae6"), deep = hex("b53cff"), size = 3.3 },
}

type Bubble = {
	id: string, mult: number, born: number, life: number, offset: Vector3, phase: number,
	model: Model, shell: Part, bits: { { p: Part, rel: Vector3 } }, gui: BillboardGui, popped: boolean,
}
local live: { Bubble } = {}

local boostFrame: Frame
local boostLabel: TextLabel
local boostSub: TextLabel
local boostBar: Frame
local lastMult = 1

local function ball(parent: Instance, d: number, color: Color3, mat: Enum.Material, transp: number): Part
	return new("Part", {
		Shape = Enum.PartType.Ball, Size = Vector3.one * d, Color = color, Material = mat, Transparency = transp,
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
	}, parent)
end

local function holder(): Folder
	local cam = workspace.CurrentCamera
	local f = cam:FindFirstChild("Bubbles")
	if not f then
		f = new("Folder", { Name = "Bubbles" }, cam)
	end
	return f :: Folder
end

-- posición de una burbuja: delante de la cámara, a un lado del personaje
local function placeAt(b: Bubble, t: number): CFrame
	local cam = workspace.CurrentCamera.CFrame
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local depth = if root then math.clamp((root.Position - cam.Position).Magnitude - 3, 9, 22) else 14
	local k = depth / 14
	local rise = math.min(t, b.life) * 0.22
	local wob = Vector3.new(math.sin(t * 1.9 + b.phase) * 0.35, math.sin(t * 2.7 + b.phase) * 0.25 + rise, 0)
	return CFrame.new((cam * CFrame.new((b.offset.X + wob.X) * k, (b.offset.Y + wob.Y) * k, -depth)).Position) * cam.Rotation
end

local function spawnBubble(info: { [string]: any })
	if player:GetAttribute("Reading") ~= true then
		return
	end
	local look = LOOK[info.mult] or LOOK[2]
	local d = look.size
	local model = new("Model", { Name = "Bubble" }, holder())
	local shell = ball(model, d, look.main, Enum.Material.Glass, 0.45)
	local bits = {}
	local function bit(size: number, color: Color3, mat: Enum.Material, tr: number, rel: Vector3)
		table.insert(bits, { p = ball(model, size, color, mat, tr), rel = rel })
	end
	bit(d * 0.72, look.deep, Enum.Material.Neon, 0.72, Vector3.new(0, 0, 0)) -- corazón de luz
	bit(d * 0.2, WHITE, Enum.Material.Neon, 0.05, Vector3.new(-d * 0.24, d * 0.27, d * 0.34)) -- reflejo
	bit(d * 0.1, WHITE, Enum.Material.Neon, 0.25, Vector3.new(-d * 0.35, d * 0.08, d * 0.34))
	bit(d * 0.14, look.main:Lerp(WHITE, 0.6), Enum.Material.Neon, 0.35, Vector3.new(d * 0.25, -d * 0.27, d * 0.33))
	new("Highlight", { Adornee = shell, FillTransparency = 1, OutlineColor = look.main:Lerp(WHITE, 0.55), OutlineTransparency = 0.15, DepthMode = Enum.HighlightDepthMode.Occluded }, shell)
	local gui = new("BillboardGui", { Size = UDim2.fromScale(d * 0.9, d * 0.55), AlwaysOnTop = true, LightInfluence = 0, Adornee = shell }, shell)
	text(gui, { Text = "x" .. info.mult, strokeT = 2.5 })

	local side = if math.random() < 0.5 then -1 else 1
	local b: Bubble = {
		id = info.id, mult = info.mult, born = os.clock(), life = info.life or 5, phase = math.random() * 6,
		offset = Vector3.new(side * (3.2 + math.random() * 3.2), -0.6 + math.random() * 3, 0),
		model = model, shell = shell, bits = bits, gui = gui, popped = false,
	}
	table.insert(live, b)
	Sounds.play("star", 0.18, 1.6)
end

local function burst(b: Bubble)
	local look = LOOK[b.mult] or LOOK[2]
	local c = b.shell.Position
	local f = holder()
	-- la película se hincha y desaparece
	for _, p in b.model:GetDescendants() do
		if p:IsA("BasePart") then
			TweenService:Create(p, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Size = p.Size * 1.55, Transparency = 1 }):Play()
		elseif p:IsA("Highlight") then
			TweenService:Create(p, TweenInfo.new(0.14), { OutlineTransparency = 1 }):Play()
		end
	end
	b.gui.Enabled = false
	-- gotas que salen disparadas y caen
	local cam = workspace.CurrentCamera.CFrame
	for k = 1, 16 do
		local a = k / 16 * math.pi * 2 + math.random() * 0.3
		local drop = ball(f, 0.18 + math.random() * 0.3, look.main:Lerp(WHITE, math.random() * 0.7), Enum.Material.Glass, 0.15)
		drop.CFrame = CFrame.new(c)
		local dir = cam.RightVector * math.cos(a) + cam.UpVector * math.sin(a)
		local out = c + dir * (b.shell.Size.X * (0.9 + math.random() * 0.7))
		TweenService:Create(drop, TweenInfo.new(0.22, Enum.EasingStyle.Quad), { CFrame = CFrame.new(out) }):Play()
		task.delay(0.22, function()
			TweenService:Create(drop, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { CFrame = CFrame.new(out - Vector3.new(0, 1.6, 0)), Size = Vector3.one * 0.05, Transparency = 1 }):Play()
		end)
		task.delay(0.6, function()
			drop:Destroy()
		end)
	end
	-- anillo de la onda
	local ghost = ball(f, 0.2, WHITE, Enum.Material.SmoothPlastic, 1)
	ghost.CFrame = CFrame.new(c)
	local bb = new("BillboardGui", { Size = UDim2.fromScale(1, 1), AlwaysOnTop = true, LightInfluence = 0, Adornee = ghost }, ghost)
	local ring = new("Frame", { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1 }, bb)
	corner(ring, 999)
	local st = stroke(ring, 5, look.main:Lerp(WHITE, 0.5))
	TweenService:Create(bb, TweenInfo.new(0.3, Enum.EasingStyle.Quart), { Size = UDim2.fromScale(b.shell.Size.X * 2.6, b.shell.Size.X * 2.6) }):Play()
	TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 1, Thickness = 1 }):Play()
	task.delay(0.32, function()
		ghost:Destroy()
	end)
	task.delay(0.16, function()
		b.model:Destroy()
	end)
end

local function pop(b: Bubble)
	b.popped = true
	Sounds.play("pop", 0.9, if b.mult >= 3 then 0.85 else 1.1)
	burst(b)
	task.spawn(function()
		local res = Remotes.func("Pop"):InvokeServer(b.id)
		if res and res.ok then
			World.pulseAura()
			if b.mult >= 3 then
				Sounds.play("chime", 0.5, 1.2)
				Fx.shakePlayer(0.35, 0.3)
			end
		end
	end)
end

-- ¿qué burbuja hay en ese punto de la pantalla?
local function hit(pos: Vector2): Bubble?
	local cam = workspace.CurrentCamera
	local best: Bubble? = nil
	local bestD = math.huge
	for _, b in live do
		if b.popped then
			continue
		end
		local sp, on = cam:WorldToViewportPoint(b.shell.Position)
		if not on then
			continue
		end
		local edge = cam:WorldToViewportPoint(b.shell.Position + cam.CFrame.RightVector * b.shell.Size.X / 2)
		local r = math.abs(edge.X - sp.X) * 1.35
		local d = (Vector2.new(sp.X, sp.Y) - pos).Magnitude
		if d <= r and d < bestD then
			best, bestD = b, d
		end
	end
	return best
end

local function updateBoost()
	local reading = player:GetAttribute("Reading") == true
	boostFrame.Visible = reading
	if not reading then
		lastMult = 1
		return
	end
	local data = State.data
	local m = (player:GetAttribute("ManaMult") :: number?) or 1
	local left = math.max(0, ((player:GetAttribute("ManaBoostEnd") :: number?) or 0) - workspace:GetServerTimeNow())
	boostLabel.Text = if m > 1 then "x" .. math.floor(m + 0.5) else "Leyendo"
	boostLabel.TextColor3 = if m >= 3 then hex("ff9ae6") elseif m >= 2 then hex("8fe0ff") else WHITE
	boostSub.Text = string.format("+%s maná/s", Kit.fmt((data and data.manaRate or 1) * m))
	local barBg = boostBar.Parent :: Frame
	barBg.Visible = m > 1
	boostBar.Size = UDim2.fromScale(math.clamp(left / Config.Book.boostSeconds, 0, 1), 1)
	if m > lastMult + 0.01 then
		local s = (boostLabel:FindFirstChild("Pop") or new("UIScale", { Name = "Pop" }, boostLabel)) :: UIScale
		s.Scale = 1.7
		TweenService:Create(s, TweenInfo.new(0.45, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
	end
	lastMult = m
end

function Bubbles.init()
	local gui = new("ScreenGui", { Name = "Reading", ResetOnSpawn = false, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	boostFrame = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 52), Size = UDim2.fromOffset(240, 92), BackgroundTransparency = 1, Visible = false }, gui)
	Kit.fitScale(boostFrame, 820)
	boostLabel = text(boostFrame, { Text = "x2", Size = UDim2.fromOffset(240, 50), strokeT = 3 })
	boostSub = text(boostFrame, { Text = "", Size = UDim2.fromOffset(240, 22), Position = UDim2.fromOffset(0, 50), TextColor3 = Kit.COL.mana })
	local barBg = new("Frame", { Size = UDim2.fromOffset(160, 8), Position = UDim2.fromOffset(40, 78), BackgroundColor3 = Kit.COL.tile }, boostFrame)
	corner(barBg, 4)
	stroke(barBg, 2)
	boostBar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("8fe0ff") }, barBg)
	corner(boostBar, 4)

	Remotes.event("Bubble").OnClientEvent:Connect(spawnBubble)

	UserInputService.InputBegan:Connect(function(io, processed)
		if processed then
			return
		end
		if io.UserInputType == Enum.UserInputType.MouseButton1 or io.UserInputType == Enum.UserInputType.Touch then
			local p = if io.UserInputType == Enum.UserInputType.Touch then Vector2.new(io.Position.X, io.Position.Y) else UserInputService:GetMouseLocation()
			-- el toque llega sin el hueco de la barra superior; la cámara trabaja en píxeles de ventana
			if io.UserInputType == Enum.UserInputType.Touch then
				p += game:GetService("GuiService"):GetGuiInset()
			end
			local b = hit(p)
			if b then
				pop(b)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local reading = player:GetAttribute("Reading") == true
		for i = #live, 1, -1 do
			local b = live[i]
			if b.popped or not b.model.Parent then
				table.remove(live, i)
				continue
			end
			local t = now - b.born
			local cf = placeAt(b, t)
			b.shell.CFrame = cf
			for _, s in b.bits do
				s.p.CFrame = cf * CFrame.new(s.rel)
			end
			-- aparece creciendo; al acabar su tiempo se desinfla sin hacer ruido
			local grow = math.clamp(t / 0.35, 0, 1)
			local fade = math.clamp((b.life - t) / 0.4, 0, 1)
			local k = (1 - (1 - grow) ^ 3) * fade
			b.shell.Size = Vector3.one * (LOOK[b.mult] or LOOK[2]).size * math.max(0.05, k * (1 + math.sin(t * 5 + b.phase) * 0.025))
			if t > b.life or not reading then
				b.model:Destroy()
				table.remove(live, i)
			end
		end
		updateBoost()
	end)
end

return Bubbles
