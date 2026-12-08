--!strict
-- Ventana de la ruleta: la rueda que gira, el botón, las probabilidades y las tiradas de pago.

local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local State = require(script.Parent.State)
local Sounds = require(script.Parent.Sounds)
local Fx = require(script.Parent.Fx)
local Kit = require(script.Parent.Kit)

local new, corner, stroke, text, COL = Kit.new, Kit.corner, Kit.stroke, Kit.text, Kit.COL
local hex = Color3.fromHex

local Wheel = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local disc: ImageLabel
local spinText: TextLabel
local spinButton: TextButton
local oddsList: Frame
local resultLabel: TextLabel
local oddsLabels: { TextLabel } = {}
local spinning = false
local toast: (string, Color3?, string?) -> () = function() end

local function spinsLeft(): number
	return (State.data and State.data.spins) or 0
end

local function refresh()
	if not gui.Enabled then
		return
	end
	local n = spinsLeft()
	spinText.Text = if spinning then "…" else "GIRAR (" .. n .. ")"
	spinButton.BackgroundColor3 = if n > 0 and not spinning then hex("12c9a0") else COL.gray
	local mana = (player:GetAttribute("Mana") :: number?) or 0
	local total = 0
	for _, p in Config.Wheel.prizes do
		total += p.weight
	end
	for i, p in Config.Wheel.prizes do
		local l = oddsLabels[i]
		l.Text = string.format("%d%%  %s  ·  %s", math.floor(p.weight / total * 100 + 0.5), p.name, Config.prizeText(p.key, mana))
	end
end

local function spin()
	if spinning then
		return
	end
	if spinsLeft() < 1 then
		toast("No tienes tiradas. A veces toca una al conjurar", COL.red)
		return
	end
	spinning = true
	resultLabel.Text = ""
	local res = Remotes.func("Spin"):InvokeServer()
	if not res or not res.ok then
		spinning = false
		if res and res.msg then
			toast(res.msg, COL.red)
		end
		refresh()
		return
	end
	spinText.Text = "…"
	spinButton.BackgroundColor3 = COL.gray
	-- gira 6 vueltas y para con la porción del premio arriba
	local from = disc.Rotation % 360
	disc.Rotation = from
	local goal = 360 * 6 - (res.index - 1) * 45 + math.random(-16, 16)
	local lastSeg = 0
	local conn = RunService.RenderStepped:Connect(function()
		local seg = math.floor((disc.Rotation + 22.5) / 45)
		if seg ~= lastSeg then
			lastSeg = seg
			Sounds.play("tick", 0.5, 1.1)
		end
	end)
	local tw = TweenService:Create(disc, TweenInfo.new(4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Rotation = goal })
	tw:Play()
	tw.Completed:Wait()
	conn:Disconnect()
	local key = Config.Wheel.prizes[res.index].key
	resultLabel.Text = "¡" .. res.text .. "!"
	local s = (resultLabel:FindFirstChild("Pop") or new("UIScale", { Name = "Pop" }, resultLabel)) :: UIScale
	s.Scale = 2
	TweenService:Create(s, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Scale = 1 }):Play()
	Sounds.play(if key == "jackpot" or key == "egg" then "excellent" else "chime", 0.9)
	Sounds.play("coin", 0.6)
	Fx.shakePlayer(if key == "jackpot" or key == "egg" then 0.9 else 0.35, 0.4)
	spinning = false
	task.wait(0.4)
	refresh()
end

function Wheel.open()
	gui.Enabled = true
	resultLabel.Text = ""
	refresh()
end

function Wheel.toggle()
	if gui.Enabled and not spinning then
		gui.Enabled = false
	else
		Wheel.open()
	end
end

function Wheel.close()
	if not spinning then
		gui.Enabled = false
	end
end

function Wheel.init(toastFn: (string, Color3?, string?) -> ())
	toast = toastFn
	gui = new("ScreenGui", { Name = "Wheel", ResetOnSpawn = false, DisplayOrder = 22, Enabled = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local root = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(720, 540), BackgroundTransparency = 1 }, gui)
	Kit.fitScale(root, 820)
	local back = Kit.panel(root, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("33206b"), BackgroundTransparency = 0.08 })

	disc = new("ImageLabel", { BackgroundTransparency = 1, Image = Config.Wheel.image, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(222, 236), Size = UDim2.fromOffset(400, 400), ZIndex = 4 }, back)
	new("ImageLabel", { BackgroundTransparency = 1, Image = Config.Wheel.pointer, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(222, 12), Size = UDim2.fromOffset(66, 66), ZIndex = 6 }, back)
	spinButton = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(200, 58), Position = UDim2.fromOffset(122, 448), BackgroundColor3 = hex("12c9a0"), ZIndex = 5 }, back)
	corner(spinButton, 10)
	stroke(spinButton, 3)
	spinText = text(spinButton, { Text = "GIRAR (0)", Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), ZIndex = 6, strokeT = 2.6 })
	Kit.pressable(spinButton, function()
		task.spawn(spin)
	end)

	text(back, { Text = "RULETA", Size = UDim2.fromOffset(240, 36), Position = UDim2.fromOffset(448, 14), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.gold, strokeT = 3 })
	text(back, { Text = "Probabilidad · premio para tu nivel", Size = UDim2.fromOffset(250, 16), Position = UDim2.fromOffset(448, 54), TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COL.soft, strokeT = 1.5 })
	oddsList = new("Frame", { Size = UDim2.fromOffset(256, 280), Position = UDim2.fromOffset(448, 78), BackgroundColor3 = COL.tile, BackgroundTransparency = 0.25, ZIndex = 4 }, back)
	corner(oddsList, 10)
	for i = 1, #Config.Wheel.prizes do
		oddsLabels[i] = text(oddsList, { Text = "", Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 6 + (i - 1) * 34), TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, strokeT = 1.5 })
	end
	resultLabel = text(back, { Text = "", Size = UDim2.fromOffset(256, 44), Position = UDim2.fromOffset(448, 364), TextColor3 = COL.money, strokeT = 3 })

	-- tiradas de pago: solo donde Roblox permite los premios al azar de pago
	local buyButtons = {}
	for i, b in Config.Wheel.buy do
		local ready = b.productId > 0
		local btn = Kit.button(back, b.spins .. " tiradas  ·  " .. (if ready then "R$ " .. b.robux else "pronto"), if ready then hex("f0a22c") else COL.gray, UDim2.fromOffset(256, 40), UDim2.fromOffset(448, 414 + (i - 1) * 48), function()
			if ready then
				game:GetService("MarketplaceService"):PromptProductPurchase(player, b.productId)
			end
		end)
		table.insert(buyButtons, btn)
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if ok and info.ArePaidRandomItemsRestricted then
			for _, b in buyButtons do
				b.Visible = false
			end
		end
	end)

	local close = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -30, 0, -14), BackgroundColor3 = COL.red, ZIndex = 9 }, root)
	corner(close, 8)
	stroke(close, 2.5)
	text(close, { Text = "X", Size = UDim2.fromScale(0.6, 0.6), Position = UDim2.fromScale(0.2, 0.2), ZIndex = 10 })
	Kit.pressable(close, Wheel.close)

	State.Changed:Connect(refresh)
end

return Wheel
