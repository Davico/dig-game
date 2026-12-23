--!strict
-- Developer chat commands, for testing the first minutes again and again.
--   /resetme  wipe your own progress: coins, shovel, pets, incubators, goal 1; back on your plot
-- Allowed in Studio, or in a live server for the game's owner (game.CreatorId).
-- A TextChatCommand runs on the server and works from the phone chat too; it is never shown to others.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Data = require(script.Parent.Data)
local Goals = require(script.Parent.Goals)
local Eggs = require(script.Parent.Eggs)
local Pets = require(script.Parent.Pets)
local Plots = require(script.Parent.Plots)
local Shop = require(script.Parent.Shop)

local Dev = {}

-- the game is owned by a user account: only that user (a group-owned game would need a role check here)
function Dev.isAllowed(player: Player): boolean
	return RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

function Dev.resetPlayer(player: Player)
	if not Data.get(player) then return end
	Data.reset(player) -- the save and leaderstats
	Eggs.reset(player) -- carried egg back to its nest, empty incubators
	Pets.refresh(player) -- no pets on the plot
	Shop.refresh(player) -- wooden shovel, shop sells the stone one
	Goals.send(player) -- goal 1 on screen
	Plots.sendHome(player)
	Goals.toast(player, "🔄 Fresh start! Your progress was reset.", Color3.fromRGB(140, 220, 255))
end

function Dev.start()
	local command = Instance.new("TextChatCommand")
	command.Name = "ResetMeCommand"
	command.PrimaryAlias = "/resetme"
	command.Parent = TextChatService
	command.Triggered:Connect(function(source: TextSource, _text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if not player then return end
		if not Dev.isAllowed(player) then
			Goals.toast(player, "Only the game owner can use /resetme 🔒")
			return
		end
		Dev.resetPlayer(player)
	end)
end

return Dev
