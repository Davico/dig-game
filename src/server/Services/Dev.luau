--!strict
-- Developer chat commands, for testing again and again without playing for half an hour.
--   /resetme         wipe your own progress: coins, shovel, pets, incubators, goal 1; back on your plot
--   /coins 10000     get coins
--   /shovel 3        get that shovel (Config.SHOVELS index, 1..4)
--   /crystal         jump into an Echo chamber (/crystal 2: the second one), in the corner without a bell
--   /badger          jump into the nearest badger nest, in the corner away from the badger
--   /pets crystal    get all five pets of an egg (grass, clay, crystal)
--   /egg rare        the nearest badger nest gets a Rare+ egg (common, rare, epic): try each chase level
--   /soundtest       play every sound in turn, with its name, id and whether it loaded (SoundTest on the client)
-- Allowed in Studio, or in a live server for the game's owner (game.CreatorId).
-- A TextChatCommand runs on the server and works from the phone chat too; it is never shown to others.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)
local Goals = require(script.Parent.Goals)
local Eggs = require(script.Parent.Eggs)
local Nests = require(script.Parent.Nests)
local Pets = require(script.Parent.Pets)
local Plots = require(script.Parent.Plots)
local Shop = require(script.Parent.Shop)

local Dev = {}
local INFO = Color3.fromRGB(140, 220, 255)
local MAX_COINS = 10000000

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
	Goals.toast(player, "🔄 Fresh start! Your progress was reset.", INFO)
end

-- "/coins 10000" -> "/coins", "10000"
function Dev.parse(text: string): (string, string?)
	local cmd, arg = string.match(text, "^%s*(/%a+)%s*(%S*)")
	if not cmd then return "", nil end
	return string.lower(cmd), if arg ~= "" then arg else nil
end

-- the cell to jump to in an Echo chamber: its top row, over the corner with Echo's crystal bed (no bell there)
function Dev.crystalCell(which: number): Vector3?
	local k = 0
	for _, d in Config.NESTS do
		if d.kind == "echo" then
			k += 1
			if k == which then
				local s = Config.NEST_SHAPES.echo
				return Vector3.new(d.ix + s.half, d.iy - s.height + 1, d.iz + s.half)
			end
		end
	end
	return nil
end

-- the nearest badger nest to a point: its floor cell in the corner away from the badger (it sleeps in the +x +z corner)
function Dev.badgerCell(from: Vector3): Vector3?
	local best: Vector3? = nil
	local bestD = math.huge
	for _, d in Config.NESTS do
		if d.kind == "badger" then
			local dist = (Grid.toWorld(d.ix, d.iy, d.iz) - from).Magnitude
			if dist < bestD then
				local s = Config.NEST_SHAPES.badger
				best, bestD = Vector3.new(d.ix - s.half, d.iy, d.iz - s.half), dist
			end
		end
	end
	return best
end

local commands: { [string]: (Player, string?) -> () } = {}

commands["/resetme"] = function(player) Dev.resetPlayer(player) end

commands["/coins"] = function(player, arg)
	local n = tonumber(arg or "")
	if not n or n <= 0 then
		Goals.toast(player, "Use: /coins 10000")
		return
	end
	Data.addCoins(player, math.min(math.floor(n), MAX_COINS))
	Goals.toast(player, `💰 +{math.min(math.floor(n), MAX_COINS)} coins`, INFO)
end

commands["/shovel"] = function(player, arg)
	local d = Data.get(player)
	local n = tonumber(arg or "")
	if not d or not n or not Config.SHOVELS[n] then
		Goals.toast(player, `Use: /shovel 1..{#Config.SHOVELS}`)
		return
	end
	d.shovel = n
	Shop.refresh(player) -- the new shovel in the backpack, the shop sells the next one
	Goals.settle(player)
	Goals.toast(player, `⛏️ {Config.SHOVELS[n].name}`, INFO)
end

commands["/crystal"] = function(player, arg)
	local cell = Dev.crystalCell(tonumber(arg or "") or 1)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cell or not root then
		Goals.toast(player, "Use: /crystal 1..3")
		return
	end
	root.CFrame = CFrame.new(Grid.toWorld(cell.X, cell.Y, cell.Z))
	Goals.toast(player, "💎 Echo's chamber", INFO)
end

commands["/badger"] = function(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cell = root and Dev.badgerCell(root.Position)
	if not root or not cell then
		Goals.toast(player, "No badger nest found")
		return
	end
	root.CFrame = CFrame.new(Grid.toWorld(cell.X, cell.Y, cell.Z))
	Goals.toast(player, "🦡 A badger's nest. Shh!", INFO)
end

commands["/pets"] = function(player, arg)
	local d = Data.get(player)
	local egg = arg or "crystal"
	if not d or not Config.EGGS[egg] then
		Goals.toast(player, "Use: /pets grass | clay | crystal")
		return
	end
	local n = 0
	for _, p in Config.PETS do
		if p.egg == egg then
			table.insert(d.pets, { id = p.id, rarity = p.rarity })
			n += 1
		end
	end
	d.hatched += n
	Data.refreshPets(player)
	Pets.refresh(player)
	Goals.toast(player, `🐾 +{n} {Config.EGGS[egg].name} pets`, INFO)
end

local FLOORS: { [string]: boolean } = { common = true, rare = true, epic = true }
commands["/egg"] = function(player, arg)
	local floor = string.lower(arg or "")
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not FLOORS[floor] or not root then
		Goals.toast(player, "Use: /egg common | rare | epic")
		return
	end
	if not Nests.forceFloor(root.Position, floor) then
		Goals.toast(player, "No free badger nest found")
		return
	end
	Goals.toast(player, `🥚 The nearest badger nest has a {floor} egg now`, INFO)
end

commands["/soundtest"] = function(player) Net.get("SoundTest"):FireClient(player) end

-- run a chat command (the whole message); false if it is not one of ours or the player may not use it
function Dev.handle(player: Player, text: string): boolean
	local cmd, arg = Dev.parse(text)
	local run = commands[cmd]
	if not run then return false end
	if not Dev.isAllowed(player) then
		Goals.toast(player, `Only the game owner can use {cmd} 🔒`)
		return false
	end
	if not Data.get(player) then return false end
	run(player, arg)
	return true
end

function Dev.start()
	for alias in commands do
		local command = Instance.new("TextChatCommand")
		command.Name = `Dev{string.upper(string.sub(alias, 2, 2))}{string.sub(alias, 3)}Command`
		command.PrimaryAlias = alias
		command.Parent = TextChatService
		command.Triggered:Connect(function(source: TextSource, text: string)
			local player = Players:GetPlayerByUserId(source.UserId)
			if player then Dev.handle(player, text) end
		end)
	end
end

return Dev
