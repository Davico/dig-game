--!strict
-- Onboarding: one clear goal on screen at a time. Steps advance only in order.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)

local Goals = {}
local goalRemote = Net.get("Goal")
local toastRemote = Net.get("Toast")

function Goals.send(player: Player)
	local d = Data.get(player)
	if not d then return end
	goalRemote:FireClient(player, d.goal, Config.GOALS[d.goal] or "")
end

-- call when the player finished step n (1-based); only the current step counts
function Goals.done(player: Player, n: number)
	local d = Data.get(player)
	if not d or d.goal ~= n then return end
	d.goal += 1
	Goals.send(player)
end

function Goals.toast(player: Player, text: string, color: Color3?)
	toastRemote:FireClient(player, text, color)
end

function Goals.toastAll(text: string, color: Color3?)
	toastRemote:FireAllClients(text, color)
end

function Goals.start()
	Data.onLoaded(function(player)
		task.wait(1)
		Goals.send(player)
	end)
end

return Goals
