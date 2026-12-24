--!strict
-- Sounds of things that happen in the world (not our shovel): taking an egg, buying, getting caught,
-- the badger snoring and waking up, the mole gate's notes and its cage opening. The server only sets attributes and sends short cues.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Sfx = require(script.Parent.Sfx)
local SfxRules = require(script.Parent.SfxRules)
local BadgerCue = require(script.Parent.BadgerCue)

local player = Players.LocalPlayer
local WorldSounds = {}

-- cues from Net "Fx" -> sound name
local CUES: { [string]: string } = { buy = "buy", caught = "badger_caught", wrong = "mole_wrong" }

local function watchPad(pad: BasePart)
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
	local stopSnore: (() -> ())? = nil
	local function onBadger()
		local next = folder:GetAttribute("Badger") :: string?
		local cue = BadgerCue.cue(state, next)
		state = next
		local badger = folder:FindFirstChild("Badger") :: Model?
		local body = badger and badger.PrimaryPart
		if cue.snore == "stop" and stopSnore then
			stopSnore()
			stopSnore = nil
		elseif cue.snore == "start" and body and not stopSnore then
			stopSnore = Sfx.loop("badger_snore", body)
		end
		if cue.play and body then Sfx.play(cue.play, { at = body.Position }) end -- only as a world sound, never 2D for the whole server
	end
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
