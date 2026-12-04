--!strict
-- Último snapshot de datos recibido del servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local State = {}

State.data = nil :: { [string]: any }?
local changed = Instance.new("BindableEvent")
State.Changed = changed.Event

-- Diferencia entre el reloj del servidor y el local
State.timeOffset = 0

function State.serverNow(): number
	return workspace:GetServerTimeNow()
end

function State.init()
	Remotes.event("State").OnClientEvent:Connect(function(snapshot)
		State.data = snapshot
		changed:Fire(snapshot)
	end)
end

return State
