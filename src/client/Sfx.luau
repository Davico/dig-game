--!strict
-- Every sound effect, by its name in Config.SOUNDS. An unknown name or an empty id is silent, never an error.
-- Each name has a few reusable voices (2D for our own actions, 3D at a place for the world);
-- all of them go through one SoundGroup, so the sound button can mute everything at once.
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local SfxRules = require(script.Parent.SfxRules)

local Sfx = {}
local DEFAULT_VOICES = 2
local ROLLOFF_MIN, ROLLOFF_MAX = 8, 70

local group = Instance.new("SoundGroup")
group.Name = "Sfx"
group.Volume = 1
group.Parent = SoundService

type Voices = { list: { Sound }, next: number }
local flat: { [string]: Voices } = {} -- 2D
local placed: { [string]: Voices } = {} -- 3D, each Sound in its own Attachment

local function newSound(name: string, id: string, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.SoundGroup = group
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = ROLLOFF_MIN
	s.RollOffMaxDistance = ROLLOFF_MAX
	s.Parent = parent
	return s
end

-- the next voice for this name, made the first time it is needed and reused after that
local function voice(name: string, def: Config.SoundDef, id: string, at: Vector3?): Sound
	local pools = if at then placed else flat
	local vs: Voices = pools[name] or { list = {}, next = 1 }
	pools[name] = vs
	local max = def.voices or DEFAULT_VOICES
	local s = vs.list[vs.next]
	if not s then
		if at then
			local a = Instance.new("Attachment")
			a.Name = "Sfx_" .. name
			a.Parent = workspace.Terrain
			s = newSound(name, id, a)
		else
			s = newSound(name, id, SoundService)
		end
		vs.list[vs.next] = s
	end
	vs.next = vs.next % max + 1
	local sound = s :: Sound
	if at then ((sound.Parent :: Attachment)).WorldPosition = at :: Vector3 end
	return sound
end

export type PlayOpts = { at: Vector3?, pitch: number?, volume: number? }

-- play once. at: a world position (3D); without it the sound is heard the same everywhere (2D)
function Sfx.play(name: string, opts: PlayOpts?)
	local def = Config.SOUNDS[name]
	if not def then return end
	local id = SfxRules.normalize(def.id)
	if not id then return end
	local o: PlayOpts = opts or {}
	local s = voice(name, def, id :: string, o.at)
	s.Volume = def.volume * (o.volume or 1)
	s.PlaybackSpeed = (def.pitch or 1) * (o.pitch or 1)
	s.TimePosition = 0
	s:Play()
end

-- a looping sound on a part (snoring); call the returned function to stop it
function Sfx.loop(name: string, parent: Instance): () -> ()
	local def = Config.SOUNDS[name]
	local id = def and SfxRules.normalize(def.id)
	if not def or not id then return function() end end
	local s = newSound(name, id :: string, parent)
	s.Looped = true
	s.Volume = def.volume
	s.PlaybackSpeed = def.pitch or 1
	s:Play()
	return function() s:Destroy() end
end

function Sfx.setMuted(muted: boolean)
	group.Volume = if muted then 0 else 1
end

function Sfx.isMuted(): boolean
	return group.Volume == 0
end

-- load every sound in the background, so the first hit is not silent
function Sfx.start()
	task.spawn(function()
		local list: { Instance } = {}
		for name, def in Config.SOUNDS do
			local id = SfxRules.normalize(def.id)
			if id then
				local s = Instance.new("Sound")
				s.Name = name
				s.SoundId = id :: string
				table.insert(list, s)
			end
		end
		pcall(function() ContentProvider:PreloadAsync(list) end)
		for _, s in list do s:Destroy() end
	end)
end

return Sfx
