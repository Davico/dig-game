--!strict
-- One place for every remote name. The server creates them, the client waits for them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Fx: server -> one player, a sound cue ("buy", "caught", "wrong"); SetMuted: client -> server, the sound button
-- SoundTest: server -> one player, the /soundtest dev command
-- Trap: client -> server, the TRAP button was pressed; server -> client, the seconds until it is ready again and the
-- cell it dug (0 and no cell: nothing could be dug)
-- EggHome: server -> one player, a badger's egg made it home: the egg kind, where it was carried and where it lands in
-- the incubator (the client flies it there, with confetti)
local NAMES = { "Dig", "PlaceLadder", "Reveal", "Toast", "Hover", "Home", "Fx", "SetMuted", "SoundTest", "Trap", "EggHome" }
-- effects only: losing one now and then is fine, and they never wait behind other messages
local UNRELIABLE = { "DigFx" }

local Net = {}
local folder: Folder

if RunService:IsServer() then
	folder = Instance.new("Folder")
	folder.Name = "Net"
	for _, n in NAMES do
		local r = Instance.new("RemoteEvent")
		r.Name = n
		r.Parent = folder
	end
	for _, n in UNRELIABLE do
		local r = Instance.new("UnreliableRemoteEvent")
		r.Name = n
		r.Parent = folder
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("Net") :: Folder
end

function Net.get(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Net.unreliable(name: string): UnreliableRemoteEvent
	return folder:WaitForChild(name) :: UnreliableRemoteEvent
end

return Net
