--!strict
-- Every sound effect, by its name in Config.SOUNDS. An unknown name or an empty id is silent, never an error.
-- Each name has a few reusable voices (2D for our own actions, 3D at a place for the world; fewer on phones);
-- all of them go through one SoundGroup at Config.SFX_VOLUME, so the sound button can mute everything at once.
-- World sounds farther than Config.FX.soundRadius from the camera are not played at all.
-- A name with `cut` fades out its other voices when a new one starts, so long hits do not pile up.
-- A name with `slide` slides its pitch (a slide whistle).
local ContentProvider = game:GetService("ContentProvider")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local SfxRules = require(script.Parent.SfxRules)
local FxBudget = require(script.Parent.FxBudget)
local Layout = require(script.Parent.Layout)

local Sfx = {}
local ROLLOFF_MIN = 8
local phone = false

local group = Instance.new("SoundGroup")
group.Name = "Sfx"
group.Volume = Config.SFX_VOLUME
group.Parent = SoundService

type Voices = { list: { Sound }, next: number }
local flat: { [string]: Voices } = {} -- 2D
local placed: { [string]: Voices } = {} -- 3D, each Sound in its own Attachment
local fading: { [Sound]: Tween } = {}
local sliding: { [Sound]: Tween } = {}

local function newSound(name: string, id: string, parent: Instance): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.SoundGroup = group
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = ROLLOFF_MIN
	s.RollOffMaxDistance = Config.FX.soundRadius
	s.Parent = parent
	return s
end

-- the next voice for this name, made the first time it is needed and reused after that
local function voice(name: string, def: Config.SoundDef, id: string, at: Vector3?): (Sound, Voices)
	local pools = if at then placed else flat
	local vs: Voices = pools[name] or { list = {}, next = 1 }
	pools[name] = vs
	local max = FxBudget.count(Config.FX, def.voices or Config.FX.voices, phone)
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
	return sound, vs
end

local function stopFade(s: Sound)
	local t = fading[s]
	if not t then return end
	fading[s] = nil
	t:Cancel()
end

-- turn down every other voice still playing in `time` seconds, then stop it
local function cutOthers(vs: Voices, keep: Sound, time: number)
	for _, s in vs.list do
		if s ~= keep and s.IsPlaying and not fading[s] then
			local t = TweenService:Create(s, TweenInfo.new(time, Enum.EasingStyle.Linear), { Volume = 0 })
			fading[s] = t
			t.Completed:Connect(function(state: Enum.PlaybackState)
				if fading[s] ~= t then return end
				fading[s] = nil
				if state == Enum.PlaybackState.Completed then s:Stop() end
			end)
			t:Play()
		end
	end
end

export type PlayOpts = { at: Vector3?, pitch: number?, volume: number? }

-- play once. at: a world position (3D); without it the sound is heard the same everywhere (2D)
function Sfx.play(name: string, opts: PlayOpts?)
	local def = Config.SOUNDS[name]
	if not def then return end
	local id = SfxRules.normalize(def.id)
	if not id then return end
	local o: PlayOpts = opts or {}
	local at = o.at
	local camera = workspace.CurrentCamera
	if at and camera and not FxBudget.near((camera.CFrame.Position - at).Magnitude, Config.FX.soundRadius) then return end
	local s, vs = voice(name, def, id :: string, at)
	stopFade(s)
	s.Volume = def.volume * (o.volume or 1)
	s.PlaybackSpeed = (def.pitch or 1) * (o.pitch or 1)
	s.TimePosition = 0
	local slide = sliding[s]
	if slide then slide:Cancel() end
	sliding[s] = nil
	s:Play()
	if def.cut then cutOthers(vs, s, def.cut) end
	if def.slide then
		local t = TweenService:Create(s, TweenInfo.new(def.slideTime or 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = s.PlaybackSpeed * def.slide })
		sliding[s] = t
		t:Play()
	end
end

-- a looping sound; stop() ends it, setVolume(k) plays it at k x its Config volume (0..1: quieter)
export type Loop = { stop: () -> (), setVolume: (k: number) -> () }

-- a looping sound on a part (3D: snoring), or heard the same everywhere without one (2D: a chase you feel, music).
-- start: the first setVolume (default 1; 0 = silent until the first frame turns it up).
-- An unknown name or an empty id gives a silent loop that does nothing.
function Sfx.loop(name: string, parent: Instance?, start: number?): Loop
	local def = Config.SOUNDS[name]
	local id = def and SfxRules.normalize(def.id)
	if not def or not id then return { stop = function() end, setVolume = function(_k: number) end } end
	local s = newSound(name, id :: string, parent or SoundService)
	s.Looped = true
	s.Volume = def.volume * math.clamp(start or 1, 0, 1)
	s.PlaybackSpeed = def.pitch or 1
	s:Play()
	return {
		stop = function() s:Destroy() end,
		setVolume = function(k: number) s.Volume = def.volume * math.clamp(k, 0, 1) end,
	}
end

function Sfx.setMuted(muted: boolean)
	group.Volume = if muted then 0 else Config.SFX_VOLUME
end

function Sfx.isMuted(): boolean
	return group.Volume == 0
end

-- load every sound in the background, so the first hit is not silent
function Sfx.start()
	local camera = workspace.CurrentCamera
	phone = camera ~= nil and Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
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
