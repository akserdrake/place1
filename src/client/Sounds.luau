--!strict
-- Todo el audio del juego en un sitio (música y efectos de la biblioteca de Roblox:
-- APM Music, Pro Sound Effects y efectos públicos de la tienda de creadores).
-- Estructura copiada del vídeo de referencia:
--   · música tranquila de fondo en la base
--   · viento fuerte + ticks que suben durante el vuelo
--   · golpes graves al lanzar y al caer
--   · en la revelación: la música baja, zumbido de suspense, tic por letra, campana y destello

local SoundService = game:GetService("SoundService")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local TweenService = game:GetService("TweenService")

local Sounds = {}

local IDS = {
	music = {}, -- se rellena con Config.MusicId (APM "Fun and Games")
	whoosh = 9120733267, -- subida de aire (entrar al portal, transiciones)
	swish = 9126046056, -- golpe de aire corto
	wind = 9114239378, -- ráfaga larga (vuelo)
	energy = 9114336179, -- paso de energía (portal que se carga)
	boom = 9125484367, -- golpe grave con cola
	crack = 9113959343, -- cáscara de huevo
	pop = 109359226723492, -- burbuja
	coin = 1169806635, -- moneda
	levelup = 91714740388595, -- subir de nivel / mejora
	chime = 85343009717356, -- campana de rareza
	excellent = 73774648241042, -- fanfarria corta
	egg = 126452360116772, -- coger huevo
	tick = 95891216201554, -- tic (letras, contador)
	drone = 9125976685, -- zumbido de suspense
	click = 72467819049463, -- clic de interfaz
	star = 139330213484352, -- destello / estrella
}

local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "Music"
musicGroup.Volume = 0.35
musicGroup.Parent = SoundService
local sfxGroup = Instance.new("SoundGroup")
sfxGroup.Name = "SFX"
sfxGroup.Volume = 0.8
sfxGroup.Parent = SoundService

local function make(id: number, group: SoundGroup, volume: number?, pitch: number?): Sound
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume or 0.6
	s.PlaybackSpeed = pitch or 1
	s.SoundGroup = group
	s.Parent = SoundService
	return s
end

-- Efecto de un golpe (se borra solo al acabar)
function Sounds.play(name: string, volume: number?, pitch: number?): Sound?
	local id = IDS[name]
	if typeof(id) ~= "number" then
		return nil
	end
	local s = make(id, sfxGroup, volume, pitch)
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	task.delay(12, function()
		if s.Parent then
			s:Destroy()
		end
	end)
	return s
end

-- Efecto en bucle (devuelve una función para pararlo con fundido)
function Sounds.loop(name: string, volume: number?, pitch: number?): (Sound?, (number?) -> ())
	local id = IDS[name]
	if typeof(id) ~= "number" then
		return nil, function() end
	end
	local s = make(id, sfxGroup, 0, pitch)
	s.Looped = true
	s:Play()
	TweenService:Create(s, TweenInfo.new(0.4), { Volume = volume or 0.6 }):Play()
	return s, function(fade: number?)
		local tw = TweenService:Create(s, TweenInfo.new(fade or 0.4), { Volume = 0 })
		tw:Play()
		tw.Completed:Once(function()
			s:Destroy()
		end)
	end
end

-- Baja o sube la música (para los momentos de suspense)
function Sounds.duck(level: number, t: number?)
	TweenService:Create(musicGroup, TweenInfo.new(t or 0.5), { Volume = 0.35 * level }):Play()
end

function Sounds.init()
	-- lista de música que se repite
	task.spawn(function()
		local list = { Config.MusicId }
		local i = 1
		while true do
			local s = make(list[i], musicGroup, 0.8)
			s:Play()
			s.Ended:Wait()
			s:Destroy()
			i = (i % #list) + 1
		end
	end)
	for _, k in { "click", "pop", "tick", "coin", "whoosh", "boom", "chime", "crack" } do
		local s = make(IDS[k] :: number, sfxGroup, 0)
		task.delay(3, function()
			s:Destroy()
		end)
	end
end

return Sounds
