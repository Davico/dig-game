--!strict
-- Player settings kept in the save. For now only the sound button: the "Muted" attribute tells the client.
local Shared = game:GetService("ReplicatedStorage").Shared
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)

local Settings = {}

function Settings.start()
	Net.get("SetMuted").OnServerEvent:Connect(function(player: Player, muted: any)
		if Data.setMuted(player, muted) then player:SetAttribute("Muted", muted) end
	end)
	Data.onLoaded(function(player, d)
		player:SetAttribute("Muted", d.muted)
	end)
end

return Settings
