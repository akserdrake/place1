--!strict
-- Campanas AFK: el jugador se sienta y la campana baja y sube sola,
-- atrapando criaturas de las primeras zonas. Sentarse reinicia la racha.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DataService = require(script.Parent.DataService)
local DiveService = require(script.Parent.DiveService)
local Luck = require(script.Parent.Luck)

local BellService = {}

local function zoneDepth(): number
	local maxZone = 1
	for _, z in Config.Bell.zones do
		maxZone = math.max(maxZone, z)
	end
	return Config.Zones[maxZone].bottom - 20
end

local function playerFromSeat(seat: Seat): Player?
	local hum = seat.Occupant
	if not hum then
		return nil
	end
	return Players:GetPlayerFromCharacter(hum.Parent)
end

local function runBell(bell: Model)
	local seat = bell:FindFirstChild("Seat") :: Seat
	local home = bell:GetAttribute("Home") :: CFrame
	local depth = zoneDepth()
	local half = Config.Bell.cycle / 2

	local current: Player? = nil
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local p = playerFromSeat(seat)
		if current and current ~= p then
			DataService.session(current).inBell = false
			current:SetAttribute("InBell", false)
			DataService.push(current)
		end
		current = p
		if p then
			local s = DataService.session(p)
			s.inBell = true
			p:SetAttribute("InBell", true)
			DiveService.resetStreak(p)
			DataService.push(p)
		end
	end)

	local offset = 0 -- profundidad actual de la campana
	local phase = "idle" -- idle | down | up
	local caughtThisCycle = false

	RunService.Heartbeat:Connect(function(dt)
		if phase == "idle" then
			if current then
				phase = "down"
				caughtThisCycle = false
			end
		elseif phase == "down" then
			offset = math.min(offset + depth / half * dt, depth)
			if not current then
				-- Se bajó a mitad de camino: la campana vuelve a subir
				phase = "up"
			elseif offset >= depth then
				phase = "up"
				-- Captura en el fondo
				if current and not caughtThisCycle then
					caughtThisCycle = true
					local p = current
					if Luck.chance(Config.Bell.catchChance) then
						local zone = Luck.pick(Config.Bell.zones)
						local id = Luck.creatureFromZone(zone)
						local shiny = Luck.shiny(1, 0.5)
						task.spawn(DiveService.grantCreature, p, id, shiny, "bell")
					end
				end
			end
		elseif phase == "up" then
			offset = math.max(offset - depth / half * dt, 0)
			if offset <= 0 then
				phase = "idle"
			end
		end
		bell:PivotTo(home * CFrame.new(0, -offset, 0))
	end)
end

function BellService.init(bells: { Model })
	for _, bell in bells do
		task.spawn(runBell, bell)
	end
end

return BellService
