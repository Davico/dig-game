--!strict
-- Sounds of things that happen in the world (not our shovel): taking an egg, buying, getting caught,
-- the badger snoring and waking up, the mole gate's notes and its cage opening, Echo's bells, sniffs and chirps.
-- The server only sets attributes and sends short cues.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Sfx = require(script.Parent.Sfx)
local SfxRules = require(script.Parent.SfxRules)
local BadgerCue = require(script.Parent.BadgerCue)
local EchoCue = require(script.Parent.EchoCue)

local player = Players.LocalPlayer
local WorldSounds = {}

-- cues from Net "Fx" -> sound name
local CUES: { [string]: string } = { buy = "buy", caught = "badger_caught", wrong = "mole_wrong", echo_boop = "echo_boop", echo_caught = "echo_boop" }

local function watchPad(pad: BasePart)
	if pad.Name == "Bell" then
		-- Echo's bells: a chime each time one rings
		pad:GetAttributeChangedSignal("Rung"):Connect(function() Sfx.play("echo_bell", { at = pad.Position }) end)
		return
	end
	local note = pad:GetAttribute("Note") :: number?
	if not note then return end
	pad:GetAttributeChangedSignal("Lit"):Connect(function()
		if pad:GetAttribute("Lit") == true then
			Sfx.play("mole_note", { at = pad.Position, pitch = SfxRules.moleNote(note :: number, Config.MOLE.notes) })
		end
	end)
end

local function watchNest(folder: Instance)
	if not folder:IsA("Folder") or not string.match(folder.Name, "^Nest%d+$") then return end
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") then watchPad(c) end
	end
	folder.ChildAdded:Connect(function(c)
		if c:IsA("BasePart") then watchPad(c) end
	end)
	-- the badger: snores while asleep, wakes up with a sound before its eyes open
	local state: string? = nil
	local snore: Sfx.Loop? = nil
	local function onBadger()
		local next = folder:GetAttribute("Badger") :: string?
		local cue = BadgerCue.cue(state, next)
		state = next
		local badger = folder:FindFirstChild("Badger") :: Model?
		local body = badger and badger.PrimaryPart
		if cue.snore == "stop" and snore then
			snore.stop()
			snore = nil
		elseif cue.snore == "start" and body and not snore then
			snore = Sfx.loop("badger_snore", body)
		end
		-- only as a world sound, never 2D for the whole server; the mound that rumbles under the ground is heard where it is
		local at = (if next == "rumble" then folder:GetAttribute("RumbleAt") :: Vector3? else nil) or (body and body.Position)
		if cue.play and at then Sfx.play(cue.play, { at = at }) end
	end
	-- Echo: a sniff at each bell, a chirp when its egg is gone
	local echoState: string? = nil
	folder:GetAttributeChangedSignal("Echo"):Connect(function()
		local next = folder:GetAttribute("Echo") :: string?
		local name = EchoCue.cue(echoState, next)
		echoState = next
		local echo = folder:FindFirstChild("Echo") :: Model?
		local body = echo and echo.PrimaryPart
		if name and body then Sfx.play(name, { at = body.Position }) end
	end)
	folder:GetAttributeChangedSignal("Badger"):Connect(onBadger)
	if folder:GetAttribute("Badger") ~= nil then onBadger() end
	folder:GetAttributeChangedSignal("Open"):Connect(function()
		local egg = folder:FindFirstChild("Egg") :: Model?
		local at = egg and egg.PrimaryPart and egg.PrimaryPart.Position
		if at and folder:GetAttribute("Open") == true then Sfx.play("cage_open", { at = at }) end
	end)
end

function WorldSounds.start()
	Net.get("Fx").OnClientEvent:Connect(function(cue: string)
		local name = CUES[cue]
		if name then Sfx.play(name) end
	end)
	local carrying = player:GetAttribute("Carrying")
	player:GetAttributeChangedSignal("Carrying"):Connect(function()
		local now = player:GetAttribute("Carrying")
		if now ~= nil and carrying == nil then Sfx.play("egg_take") end
		carrying = now
	end)
	for _, c in workspace:GetChildren() do watchNest(c) end
	workspace.ChildAdded:Connect(watchNest)
end

return WorldSounds
