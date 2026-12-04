--!strict
-- Botón CONJURAR y el viaje por los portales (cinemática local).
-- El servidor decide hasta qué mundo llegas; aquí solo se enseña:
-- la cámara entra en el portal de tu torre, cruza un portal por mundo
-- y, en el portal que no se abre, se queda y aparece la criatura.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CreatureModel = require(ReplicatedStorage.Shared.CreatureModel)
local State = require(script.Parent.State)
local Reveal = require(script.Parent.Reveal)

local PortalController = {}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local FONT = Enum.Font.FredokaOne

local ORIGIN = Vector3.new(0, 3000, 0) -- el túnel está lejos del mapa
local ZONE = 90 -- largo de cada mundo
local PORTAL_R = 12

local busy = false
local gui: ScreenGui
local conjureButton: TextButton
local manaLabel: TextLabel
local onToast: ((string, Color3?) -> ())? = nil

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------
local function new(class: string, props: { [string]: any }, parent: Instance?): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	if parent then
		o.Parent = parent
	end
	return o
end

local function tween(obj: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?): Tween
	local tw = TweenService:Create(obj, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	return new("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
	}, parent)
end

-- z del portal que lleva al mundo i (el túnel avanza hacia -Z)
local function portalZ(i: number): number
	return -(i - 1) * ZONE
end

local function portalCF(i: number): CFrame
	return CFrame.new(ORIGIN + Vector3.new(0, 0, portalZ(i)))
end

----------------------------------------------------------------------
-- Construcción del túnel (se crea en cada tirada y se borra al acabar)
----------------------------------------------------------------------
type Portal = { ring: { BasePart }, membrane: BasePart }

local function buildPortal(parent: Instance, cf: CFrame, color: Color3): Portal
	local ring = {}
	local n = 24
	for k = 1, n do
		local a = k / n * math.pi * 2
		local p = part(parent, Vector3.new(3.6, 3.6, 2.4), cf * CFrame.new(math.cos(a) * PORTAL_R, math.sin(a) * PORTAL_R, 0) * CFrame.Angles(0, 0, a), color, Enum.Material.Neon)
		table.insert(ring, p)
	end
	local membrane = part(parent, Vector3.new(0.4, PORTAL_R * 2, PORTAL_R * 2), cf * CFrame.Angles(0, math.rad(90), 0), color, Enum.Material.Neon)
	membrane.Shape = Enum.PartType.Cylinder
	membrane.Transparency = 0.45
	return { ring = ring, membrane = membrane }
end

local function buildZone(parent: Instance, i: number)
	local w = Config.Worlds[i]
	local zStart = portalZ(i)
	local mid = CFrame.new(ORIGIN + Vector3.new(0, 0, zStart - ZONE / 2))
	local W, H = 70, 50
	-- Paredes del mundo (color del cielo de ese mundo)
	part(parent, Vector3.new(W, 2, ZONE), mid * CFrame.new(0, -H / 2, 0), w.sky)
	part(parent, Vector3.new(W, 2, ZONE), mid * CFrame.new(0, H / 2, 0), w.sky:Lerp(Color3.new(0, 0, 0), 0.3))
	part(parent, Vector3.new(2, H, ZONE), mid * CFrame.new(-W / 2, 0, 0), w.sky:Lerp(w.color, 0.15))
	part(parent, Vector3.new(2, H, ZONE), mid * CFrame.new(W / 2, 0, 0), w.sky:Lerp(w.color, 0.15))
	-- Cristales / decoración flotante del color del mundo
	local rng = Random.new(i * 77)
	for _ = 1, 14 do
		local s = rng:NextNumber(1.5, 4.5)
		local pos = Vector3.new(rng:NextNumber(-W / 2 + 6, W / 2 - 6), rng:NextNumber(-H / 2 + 4, H / 2 - 4), rng:NextNumber(-ZONE / 2 + 4, ZONE / 2 - 4))
		if math.abs(pos.X) > PORTAL_R + 4 or math.abs(pos.Y) > PORTAL_R + 4 then
			local p = part(parent, Vector3.one * s, mid * CFrame.new(pos) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), w.color, Enum.Material.Neon)
			p.Transparency = 0.15
		end
	end
	-- Isla donde aparece la criatura
	local island = part(parent, Vector3.new(4, 20, 20), mid * CFrame.new(0, -12, -8) * CFrame.Angles(0, 0, math.rad(90)), w.color:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon)
	island.Shape = Enum.PartType.Cylinder
	island.Name = "Island" .. i
	local light = new("PointLight", { Color = w.color, Range = 60, Brightness = 2 }, island)
	local _ = light
end

----------------------------------------------------------------------
-- Overlay: flash, título del mundo y barra de progreso
----------------------------------------------------------------------
local flash: Frame
local worldTitle: TextLabel
local recordTitle: TextLabel
local progress: Frame
local dots: { Frame } = {}

local function buildOverlay()
	flash = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, ZIndex = 50 }, gui)
	worldTitle = new("TextLabel", {
		Size = UDim2.new(0.9, 0, 0, 70),
		Position = UDim2.fromScale(0.5, 0.2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = FONT,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0,
		Text = "",
		Visible = false,
		ZIndex = 40,
	}, gui)
	new("UISizeConstraint", { MaxSize = Vector2.new(800, 70) }, worldTitle)
	recordTitle = new("TextLabel", {
		Size = UDim2.new(0.7, 0, 0, 40),
		Position = UDim2.fromScale(0.5, 0.29),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		TextScaled = true,
		Font = FONT,
		TextColor3 = Color3.fromRGB(255, 220, 60),
		TextStrokeTransparency = 0,
		Text = "🏁 ¡NUEVO RÉCORD!",
		Visible = false,
		ZIndex = 40,
	}, gui)
	-- Barra de mundos: un punto por mundo, se iluminan al pasar
	progress = new("Frame", {
		Size = UDim2.fromOffset(#Config.Worlds * 44, 40),
		Position = UDim2.new(0.5, 0, 0, 96),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 40,
	}, gui)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, Padding = UDim.new(0, 8) }, progress)
	for i, w in Config.Worlds do
		local d = new("Frame", { Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromRGB(40, 40, 60), LayoutOrder = i, ZIndex = 40 }, progress)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, d)
		new("UIStroke", { Thickness = 3, Color = Color3.new(0, 0, 0) }, d)
		new("TextLabel", {
			Name = "Num",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = tostring(i),
			TextScaled = true,
			Font = FONT,
			TextColor3 = Color3.new(1, 1, 1),
			ZIndex = 41,
		}, d)
		d:SetAttribute("Color", w.color)
		dots[i] = d
	end
end

local function resetDots(best: number)
	for i, d in dots do
		d.BackgroundColor3 = Color3.fromRGB(40, 40, 60)
		local num = d:FindFirstChild("Num") :: TextLabel
		num.Text = if i == best then "🏁" else tostring(i)
		d.Size = UDim2.fromOffset(36, 36)
	end
end

local function lightDot(i: number)
	local d = dots[i]
	if not d then
		return
	end
	d.BackgroundColor3 = Config.Worlds[i].color
	d.Size = UDim2.fromOffset(46, 46)
	tween(d, 0.3, { Size = UDim2.fromOffset(36, 36) }, Enum.EasingStyle.Back)
end

local function doFlash(t: number)
	flash.BackgroundTransparency = 0
	tween(flash, t, { BackgroundTransparency = 1 })
end

local function showWorld(i: number)
	local w = Config.Worlds[i]
	worldTitle.Text = string.format("MUNDO %d · %s", i, w.name:upper())
	worldTitle.TextColor3 = w.color:Lerp(Color3.new(1, 1, 1), 0.35)
	worldTitle.Visible = true
	local s = worldTitle:FindFirstChild("Pop") :: UIScale? or new("UIScale", { Name = "Pop" }, worldTitle)
	;(s :: UIScale).Scale = 1.4
	tween(s :: UIScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
end

----------------------------------------------------------------------
-- La cinemática
----------------------------------------------------------------------
local function moveCamera(to: CFrame, t: number, style: Enum.EasingStyle?)
	local value = new("CFrameValue", { Value = camera.CFrame })
	local conn = value.Changed:Connect(function(v)
		camera.CFrame = v
	end)
	local tw = tween(value, t, { Value = to }, style or Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	tw.Completed:Wait()
	conn:Disconnect()
	value:Destroy()
end

local function tint(color: Color3?)
	local cc = Lighting:FindFirstChild("PortalTint") :: ColorCorrectionEffect?
	if not cc then
		cc = new("ColorCorrectionEffect", { Name = "PortalTint" }, Lighting)
	end
	if color then
		tween(cc :: ColorCorrectionEffect, 0.3, { TintColor = Color3.new(1, 1, 1):Lerp(color, 0.25), Saturation = 0.25 })
	else
		tween(cc :: ColorCorrectionEffect, 0.4, { TintColor = Color3.new(1, 1, 1), Saturation = 0 })
	end
end

local function playJourney(result: { [string]: any })
	local depth = result.depth :: number
	local folder = new("Folder", { Name = "PortalJourney" }, workspace)
	local portals: { Portal } = {}
	local last = math.min(depth + 1, #Config.Worlds)
	for i = 1, last do
		portals[i] = buildPortal(folder, portalCF(i), Config.Worlds[i].color)
		if i <= depth then
			buildZone(folder, i)
		end
	end
	-- Zona previa: un vacío oscuro antes del primer portal
	part(folder, Vector3.new(70, 2, 40), CFrame.new(ORIGIN + Vector3.new(0, -25, 20)), Color3.fromRGB(20, 10, 40))

	local oldType = camera.CameraType
	local oldFov = camera.FieldOfView
	local data = State.data
	resetDots(if data then data.bestWorld or 0 else 0)
	progress.Visible = true

	-- 1) La cámara entra en el portal de tu torre
	camera.CameraType = Enum.CameraType.Scriptable
	local plot = workspace:FindFirstChild("Map") and (workspace :: any).Map.Plots:FindFirstChild("Plot" .. tostring(player:GetAttribute("PlotIndex")))
	local home = plot and plot:FindFirstChild("Portal") and (plot.Portal :: Model).PrimaryPart
	if home then
		-- El portal de la torre mira hacia +Z (hacia la entrada)
		local p = (home :: BasePart).Position
		moveCamera(CFrame.lookAt(p + Vector3.new(0, 0, 4), p - Vector3.new(0, 0, 10)), 0.55, Enum.EasingStyle.Quad)
	end
	doFlash(0.5)
	camera.FieldOfView = 80
	tint(Config.Worlds[1].color)

	-- 2) Cruzar el portal del mundo 1 y los que se abran
	camera.CFrame = CFrame.lookAt(ORIGIN + Vector3.new(0, 0, 24), ORIGIN)
	for i = 1, depth do
		local through = portalCF(i) * CFrame.new(0, 0, -6)
		moveCamera(through, if i == 1 then 0.45 else 0.4, Enum.EasingStyle.Quad)
		doFlash(0.25)
		tint(Config.Worlds[i].color)
		lightDot(i)
		showWorld(i)
		if i < depth then
			moveCamera(portalCF(i + 1) * CFrame.new(0, 0, 16), 0.32, Enum.EasingStyle.Linear)
		end
	end

	-- 3) El portal siguiente no se abre: tensión ("¡casi!") y se cierra
	if depth < #Config.Worlds then
		local nextPortal = portals[depth + 1]
		moveCamera(portalCF(depth + 1) * CFrame.new(0, 0, 22), 0.55, Enum.EasingStyle.Quad)
		for _, p in nextPortal.ring do
			tween(p, 0.25, { Color = Color3.fromRGB(80, 80, 90) })
		end
		local shakeStart = os.clock()
		local base = camera.CFrame
		local conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - shakeStart
			local k = math.max(0, 1 - t / 0.5)
			camera.CFrame = base * CFrame.new(math.sin(t * 60) * 0.4 * k, math.cos(t * 55) * 0.4 * k, 0)
		end)
		tween(nextPortal.membrane, 0.45, { Size = Vector3.new(0.4, 0.5, 0.5), Transparency = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		task.wait(0.5)
		conn:Disconnect()
	else
		task.wait(0.3)
	end
	worldTitle.Visible = false
	if result.record and depth > 1 then
		recordTitle.Visible = true
	end

	-- 4) La criatura aparece en la isla del mundo
	local island = folder:FindFirstChild("Island" .. depth) :: BasePart?
	local model = CreatureModel.build(result.id, result.shiny, 1.8)
	local spin = 0
	local spot = if island then island.Position + Vector3.new(0, 6, 0) else camera.CFrame.Position + camera.CFrame.LookVector * 20
	model:PivotTo(CFrame.new(spot - Vector3.new(0, 8, 0)))
	model.Parent = folder
	camera.CFrame = CFrame.lookAt(spot + Vector3.new(0, 4, 22), spot)
	local riseStart = os.clock()
	local spinConn = RunService.RenderStepped:Connect(function(dt)
		spin += dt * 1.2
		local up = math.min(1, (os.clock() - riseStart) / 0.6)
		local y = -8 * (1 - up) ^ 3 + math.sin(os.clock() * 2) * 0.4
		model:PivotTo(CFrame.new(spot + Vector3.new(0, y, 0)) * CFrame.Angles(0, spin + math.pi, 0))
	end)
	doFlash(0.4)
	task.wait(0.5)
	Reveal.show(result.id, result.shiny, "portal")
	task.wait(0.9)
	while Reveal.isBusy() do
		task.wait(0.1)
	end

	-- 5) Vuelta a la torre
	spinConn:Disconnect()
	doFlash(0.4)
	tint(nil)
	folder:Destroy()
	progress.Visible = false
	recordTitle.Visible = false
	camera.FieldOfView = oldFov
	camera.CameraType = if oldType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else oldType
	if result.stored == false and onToast then
		onToast("Inventario lleno: vendida automáticamente", Color3.fromRGB(255, 200, 120))
	end
end

local function conjure()
	if busy then
		return
	end
	busy = true
	local result = Remotes.func("Conjure"):InvokeServer()
	if result and result.ok then
		local ok, err = pcall(playJourney, result)
		if not ok then
			warn("[Portal] Error en el viaje:", err)
			camera.CameraType = Enum.CameraType.Custom
			tint(nil)
			local leftover = workspace:FindFirstChild("PortalJourney")
			if leftover then
				leftover:Destroy()
			end
		end
	elseif result and result.msg and onToast then
		onToast(result.msg, Color3.fromRGB(150, 200, 255))
	end
	busy = false
end

----------------------------------------------------------------------
-- Botón
----------------------------------------------------------------------
local function buildButton()
	conjureButton = new("TextButton", {
		Size = UDim2.fromOffset(260, 86),
		Position = UDim2.new(0.5, 0, 1, -150),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Color3.fromRGB(150, 60, 255),
		Text = "🔮 CONJURAR",
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = FONT,
		AutoButtonColor = true,
		ZIndex = 20,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 20) }, conjureButton)
	new("UIStroke", { Thickness = 4, Color = Color3.new(0, 0, 0), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, conjureButton)
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 26), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, conjureButton)
	new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 160, 255)), Rotation = 90 }, conjureButton)
	manaLabel = new("TextLabel", {
		Size = UDim2.new(1, 0, 0, 22),
		Position = UDim2.new(0, 0, 1, 2),
		BackgroundTransparency = 1,
		Text = "",
		TextScaled = true,
		Font = FONT,
		TextColor3 = Color3.fromRGB(220, 240, 255),
		ZIndex = 21,
	}, conjureButton)
	local scale = new("UIScale", {}, conjureButton)
	conjureButton.MouseButton1Click:Connect(function()
		scale.Scale = 0.9
		tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
		task.spawn(conjure)
	end)
	ContextActionService:BindAction("Conjurar", function(_, state)
		if state == Enum.UserInputState.Begin then
			task.spawn(conjure)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonA)

	RunService.Heartbeat:Connect(function()
		local mana = (player:GetAttribute("Mana") :: number?) or (State.data and State.data.mana) or 0
		manaLabel.Text = string.format("Coste: 1 🔮 · Tienes %d", mana)
		conjureButton.Visible = not busy
		conjureButton.BackgroundColor3 = if mana >= 1 then Color3.fromRGB(150, 60, 255) else Color3.fromRGB(90, 80, 110)
	end)
end

PortalController.conjure = conjure

function PortalController.isBusy(): boolean
	return busy
end

function PortalController.setToast(fn: (string, Color3?) -> ())
	onToast = fn
end

function PortalController.init()
	gui = new("ScreenGui", {
		Name = "Portal",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 12,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, player:WaitForChild("PlayerGui"))
	buildOverlay()
	buildButton()
end

return PortalController
