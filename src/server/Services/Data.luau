--!strict
-- Player saves with ProfileStore (session locking, auto-save, safe shutdown).
local Players = game:GetService("Players")
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

export type PetSave = { id: string, rarity: string }
-- floor: the rarity floor the egg showed in its nest (the "chase home" probe); nil = none
export type IncubatorSave = { egg: string, started: number, floor: string? }
export type SaveData = {
	coins: number,
	shovel: number,
	pets: { PetSave },
	incubators: { [string]: IncubatorSave }, -- slot "1".."3" -> egg in it
	goal: number,
	hatched: number,
	muted: boolean, -- a setting, not progress: a reset keeps it
	crystalHome: boolean, -- brought a Crystal Egg home at least once (goal 8 finishes itself when the player gets there)
	tips: { [string]: boolean }, -- one-time tips already shown (the chase's "trap" and "dodge")
}

local TEMPLATE: SaveData = { coins = 0, shovel = 1, pets = {}, incubators = {}, goal = 1, hatched = 0, muted = false, crystalHome = false, tips = {} }

local Store = ProfileStore.New("PlayerData_v1", TEMPLATE)
local profiles: { [Player]: any } = {}
local loadedCallbacks: { (Player, SaveData) -> () } = {}

local Data = {}

function Data.get(player: Player): SaveData?
	local p = profiles[player]
	return p and p.Data or nil
end

function Data.onLoaded(cb: (Player, SaveData) -> ())
	table.insert(loadedCallbacks, cb)
	for player, p in profiles do
		task.spawn(cb, player, p.Data)
	end
end

local function setupLeaderstats(player: Player, data: SaveData)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.coins
	coins.Parent = ls
	local pets = Instance.new("IntValue")
	pets.Name = "Pets"
	pets.Value = #data.pets
	pets.Parent = ls
	ls.Parent = player
end

function Data.addCoins(player: Player, n: number)
	local d = Data.get(player)
	if not d then return end
	d.coins += n
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins") :: IntValue?
	if c then c.Value = math.floor(d.coins) end
end

-- back to a brand new save (the /resetme dev command); callers refresh the world around it
function Data.reset(player: Player)
	local d = Data.get(player)
	if not d then return end
	local muted = d.muted
	local fresh: any = table.clone(TEMPLATE)
	for k, v in fresh do
		(d :: any)[k] = if type(v) == "table" then table.clone(v) else v
	end
	d.muted = muted
	local ls = player:FindFirstChild("leaderstats")
	local coins = ls and ls:FindFirstChild("Coins") :: IntValue?
	if coins then coins.Value = math.floor(d.coins) end
	Data.refreshPets(player)
end

-- the sound button; anything but true/false from the client is ignored. Returns whether it was stored.
function Data.setMuted(player: Player, muted: any): boolean
	local d = Data.get(player)
	if not d or type(muted) ~= "boolean" then return false end
	d.muted = muted
	return true
end

function Data.refreshPets(player: Player)
	local d = Data.get(player)
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Pets") :: IntValue?
	if d and c then c.Value = #d.pets end
end

local function onPlayerAdded(player: Player)
	local profile = Store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("Could not load your save. Please rejoin!")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your save was opened somewhere else. Please rejoin!")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	setupLeaderstats(player, profile.Data)
	for _, cb in loadedCallbacks do
		task.spawn(cb, player, profile.Data)
	end
end

function Data.start()
	for _, p in Players:GetPlayers() do task.spawn(onPlayerAdded, p) end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		local p = profiles[player]
		if p then
			profiles[player] = nil
			p:EndSession()
		end
	end)
end

return Data
