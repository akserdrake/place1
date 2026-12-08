--!strict
-- Animación de lanzar el hechizo, de cuerpo entero y hecha por código (no hay que subir nada):
-- apuntar mientras se carga → impulso (giro de torso, brazo atrás) → golpe con paso adelante →
-- retroceso. Cada parte llega un poco más tarde que la de arriba (cadera, pecho, brazo,
-- antebrazo, muñeca) para que no parezca un robot. La varita va soldada a la mano.
-- Se usa para tu personaje y para el de los demás (el servidor avisa con atributos).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local WandModel = require(ReplicatedStorage.Shared.WandModel)
local Fx = require(script.Parent.Fx)
local Sounds = require(script.Parent.Sounds)

local CastAnim = {}

local WHITE = Color3.new(1, 1, 1)
local rad = math.rad

-- parte que cuelga de la articulación, nombre de la articulación y retraso (s)
local JOINTS = {
	{ "LowerTorso", "Root", 0 },
	{ "UpperTorso", "Waist", 0.025 },
	{ "Head", "Neck", 0.04 },
	{ "RightUpperArm", "RightShoulder", 0.05 },
	{ "RightLowerArm", "RightElbow", 0.075 },
	{ "RightHand", "RightWrist", 0.1 },
	{ "LeftUpperArm", "LeftShoulder", 0.05 },
	{ "LeftLowerArm", "LeftElbow", 0.08 },
	{ "RightUpperLeg", "RightHip", 0 },
	{ "RightLowerLeg", "RightKnee", 0.02 },
	{ "LeftUpperLeg", "LeftHip", 0 },
	{ "LeftLowerLeg", "LeftKnee", 0.02 },
}

-- posturas: grados {x, y, z} y, opcional, desplazamiento {px, py, pz}
-- (+x levanta brazos y piernas hacia delante; en la cintura -x inclina adelante, -y gira a la derecha)
type Pose = { [string]: { number } }
local REST: Pose = {}
local AIM: Pose = {
	Root = { 0, 0, 0, 0, -0.18, 0 }, Waist = { -4, -12, 0 }, Neck = { 2, 12, 0 },
	RightShoulder = { 82, 0, 12 }, RightElbow = { 22, 0, 0 }, RightWrist = { -6, 0, 0 },
	LeftShoulder = { 18, 0, -24 }, LeftElbow = { 46, 0, 0 },
	RightHip = { -12, 0, 4 }, RightKnee = { -14, 0, 0 }, LeftHip = { 16, 0, -3 }, LeftKnee = { -18, 0, 0 },
}
local WINDUP: Pose = {
	Root = { 0, -14, 0, 0, -0.42, 0.25 }, Waist = { 12, -36, -4 }, Neck = { -8, 34, 0 },
	RightShoulder = { 172, 0, 34 }, RightElbow = { 74, 0, 0 }, RightWrist = { -34, 0, 0 },
	LeftShoulder = { 78, 0, -16 }, LeftElbow = { 18, 0, 0 },
	RightHip = { -18, 0, 6 }, RightKnee = { -40, 0, 0 }, LeftHip = { 30, 0, -4 }, LeftKnee = { -22, 0, 0 },
}
local STRIKE: Pose = {
	Root = { 0, 16, 0, 0, -0.55, -0.65 }, Waist = { -24, 30, 4 }, Neck = { 18, -26, 0 },
	RightShoulder = { 72, 0, -10 }, RightElbow = { 4, 0, 0 }, RightWrist = { 28, 0, 0 },
	LeftShoulder = { -46, 0, -48 }, LeftElbow = { 34, 0, 0 },
	RightHip = { -30, 0, 6 }, RightKnee = { -8, 0, 0 }, LeftHip = { 44, 0, -4 }, LeftKnee = { -50, 0, 0 },
}
local FOLLOW: Pose = {
	Root = { 0, 8, 0, 0, -0.3, -0.35 }, Waist = { -10, 16, 2 }, Neck = { 8, -12, 0 },
	RightShoulder = { 54, 0, 4 }, RightElbow = { 26, 0, 0 }, RightWrist = { 8, 0, 0 },
	LeftShoulder = { -14, 0, -26 }, LeftElbow = { 30, 0, 0 },
	RightHip = { -16, 0, 4 }, RightKnee = { -10, 0, 0 }, LeftHip = { 24, 0, -3 }, LeftKnee = { -26, 0, 0 },
}

type Key = { t: number, pose: Pose, ease: string }

local function ease(kind: string, k: number): number
	if kind == "out" then
		return 1 - (1 - k) ^ 3
	elseif kind == "in" then
		return k ^ 3
	elseif kind == "back" then
		local c = 1.9
		return 1 + (c + 1) * (k - 1) ^ 3 + c * (k - 1) ^ 2
	end
	return k * k * (3 - 2 * k)
end

local function sample(keys: { Key }, joint: string, t: number): CFrame
	local a, b = keys[1], keys[1]
	for i = 1, #keys do
		if keys[i].t <= t then
			a = keys[i]
			b = keys[i + 1] or keys[i]
		end
	end
	local k = if b.t > a.t then math.clamp((t - a.t) / (b.t - a.t), 0, 1) else 1
	k = ease(b.ease, k)
	local pa, pb = a.pose[joint], b.pose[joint]
	local function v(p: { number }?, i: number): number
		return if p then p[i] or 0 else 0
	end
	local function mix(i: number): number
		return v(pa, i) + (v(pb, i) - v(pa, i)) * k
	end
	return CFrame.new(mix(4), mix(5), mix(6)) * CFrame.Angles(rad(mix(1)), rad(mix(2)), rad(mix(3)))
end

export type Cast = {
	tip: BasePart,
	fire: (Cast) -> (),
	stop: (Cast) -> (),
	strikeAt: number, -- segundos desde fire() hasta que sale el hechizo
	color: Color3,
}

local active: { [Model]: Cast } = {}

function CastAnim.start(char: Model, wandIndex: number, mine: boolean): Cast?
	local hand = char:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return nil
	end
	if active[char] then
		active[char]:stop()
	end
	local wcfg = Config.Wands[wandIndex] or Config.Wands[1]

	-- la varita en la mano
	local wand = WandModel.build(wandIndex, 0.21)
	wand.Name = "CastWand"
	local grip = wand.PrimaryPart :: BasePart
	local tip = wand:FindFirstChild("Tip") :: BasePart
	wand:PivotTo(hand.CFrame * CFrame.new(0, -0.25, 0) * CFrame.Angles(rad(-112), 0, 0) * CFrame.new(0, -0.6, 0))
	WandModel.weldAll(wand)
	local w = Instance.new("WeldConstraint")
	w.Part0 = hand
	w.Part1 = grip
	w.Parent = grip
	wand.Parent = char

	local charge = Instance.new("ParticleEmitter")
	charge.Texture = Fx.SPARK
	charge.Rate = 16
	charge.Lifetime = NumberRange.new(0.3, 0.6)
	charge.Speed = NumberRange.new(0.5, 2)
	charge.SpreadAngle = Vector2.new(180, 180)
	charge.LightEmission = 0.8
	charge.Color = ColorSequence.new(WHITE, wcfg.color)
	charge.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0) })
	charge.Parent = tip
	local glow = Instance.new("PointLight")
	glow.Color = wcfg.color
	glow.Range = 8
	glow.Brightness = 1.2
	glow.Parent = tip
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = tip
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = tip
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.22
	trail.LightEmission = 0.9
	trail.FaceCamera = true
	trail.Color = ColorSequence.new(WHITE, wcfg.color)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Enabled = false
	trail.Parent = tip
	Fx.burst(workspace.Terrain, tip.Position, { WHITE, wcfg.color }, 12, 5, 0.5)

	-- sin las animaciones de andar o estar quieto mientras lanza
	local animate = char:FindFirstChild("Animate")
	if mine then
		if animate and animate:IsA("LocalScript") then
			animate.Enabled = false
		end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			for _, tr in animator:GetPlayingAnimationTracks() do
				tr:Stop(0.15)
			end
		end
	end

	local joints: { { j: any, name: string, lag: number } } = {}
	for _, spec in JOINTS do
		local p = char:FindFirstChild(spec[1] :: string)
		local j = p and p:FindFirstChild(spec[2] :: string)
		if j and (j:IsA("Motor6D") or j.ClassName == "AnimationConstraint") then
			table.insert(joints, { j = j, name = spec[2] :: string, lag = spec[3] :: number })
		end
	end

	local keys: { Key } = { { t = 0, pose = REST, ease = "" }, { t = 0.42, pose = AIM, ease = "back" } }
	local t0 = os.clock()
	local firedAt: number? = nil
	local conn: RBXScriptConnection

	local cast: Cast
	local function stop()
		if conn.Connected then
			conn:Disconnect()
		end
		for _, e in joints do
			if e.j.Parent then
				e.j.Transform = CFrame.identity
			end
		end
		wand:Destroy()
		if mine and animate and animate:IsA("LocalScript") then
			animate.Enabled = true
		end
		if active[char] == cast then
			active[char] = nil
		end
	end

	conn = RunService.Stepped:Connect(function()
		if not char.Parent then
			stop()
			return
		end
		local now = os.clock() - t0
		-- temblor de la mano mientras carga
		local tremble = if firedAt == nil and now > 0.4 then math.sin(now * 34) * math.min(1, (now - 0.4) / 2) else 0
		local breathe = if firedAt == nil and now > 0.4 then math.sin(now * 3.2) else 0
		for _, e in joints do
			local cf = sample(keys, e.name, now - e.lag)
			if e.name == "RightShoulder" then
				cf *= CFrame.Angles(rad(tremble * 1.6 + breathe * 3), 0, 0)
			elseif e.name == "Waist" then
				cf *= CFrame.Angles(rad(breathe * 1.4), 0, 0)
			end
			e.j.Transform = cf
		end
	end)

	local function fire()
		if firedAt then
			return
		end
		local now = os.clock() - t0
		firedAt = now
		keys = {
			{ t = now, pose = AIM, ease = "" },
			{ t = now + 0.34, pose = WINDUP, ease = "out" },
			{ t = now + 0.48, pose = WINDUP, ease = "" },
			{ t = now + 0.58, pose = STRIKE, ease = "in" },
			{ t = now + 0.86, pose = STRIKE, ease = "" },
			{ t = now + 1.2, pose = FOLLOW, ease = "smooth" },
			{ t = now + 1.75, pose = REST, ease = "smooth" },
		}
		charge.Rate = 70
		Sounds.play("energy", 0.45, 1.4)
		task.delay(0.46, function()
			trail.Enabled = true
		end)
		task.delay(0.6, function()
			if wand.Parent then
				charge.Rate = 8
				Sounds.play("whoosh", 0.8, 1.2)
				Fx.burst(workspace.Terrain, tip.Position, { WHITE, wcfg.color }, 26, 14, 0.9)
			end
		end)
		task.delay(0.9, function()
			trail.Enabled = false
		end)
	end

	cast = {
		tip = tip,
		fire = function(_)
			fire()
		end,
		stop = function(_)
			stop()
		end,
		strikeAt = 0.6,
		color = wcfg.color,
	}
	active[char] = cast
	return cast
end

----------------------------------------------------------------------
-- Los demás jugadores: el servidor pone atributos en su personaje
----------------------------------------------------------------------
local seen: { [Model]: { start: number, fire: number } } = {}

function CastAnim.init()
	local me = Players.LocalPlayer
	RunService.Heartbeat:Connect(function()
		for _, p in Players:GetPlayers() do
			local char = p.Character
			if p == me or not char then
				continue
			end
			local start = (char:GetAttribute("CastStart") :: number?) or 0
			local fireT = (char:GetAttribute("CastFire") :: number?) or 0
			local s = seen[char]
			if not s then
				s = { start = 0, fire = 0 }
				seen[char] = s
			end
			if start ~= s.start then
				s.start = start
				if start > 0 and workspace:GetServerTimeNow() - start < 8 then
					CastAnim.start(char, (char:GetAttribute("CastWand") :: number?) or 1, false)
				end
			end
			if fireT ~= s.fire then
				s.fire = fireT
				local cast = active[char]
				if fireT > 0 and cast then
					cast:fire()
					task.delay(2, function()
						cast:stop()
					end)
				end
			end
			-- si nunca llega a disparar (canceló), se quita solo
			if active[char] and s.fire < s.start and workspace:GetServerTimeNow() - s.start > 10 then
				active[char]:stop()
			end
		end
		for char in seen do
			if not char.Parent then
				seen[char] = nil
			end
		end
	end)
end

return CastAnim
