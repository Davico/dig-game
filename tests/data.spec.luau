-- source: src/server/Services/Data.luau
-- Data.reset gives a brand new save and updates leaderstats; saves never share tables with the template.
local function findChild(self, name)
	for _, c in self.children do
		if c.Name == name then return c end
	end
	return nil
end
local Players = {}
function Players:GetPlayers() return {} end
Players.PlayerAdded = { Connect = function() end }
Players.PlayerRemoving = { Connect = function() end }
local template
local Store = {}
function Store:StartSessionAsync()
	-- what ProfileStore does: a fresh copy of the template
	local d = table.clone(template)
	d.pets, d.incubators = {}, {}
	return {
		Data = d,
		AddUserId = function() end,
		Reconcile = function() end,
		EndSession = function() end,
		OnSessionEnd = { Connect = function() end },
	}
end
local ProfileStore = { New = function(_, t) template = t; return Store end }
local function newInstance(class)
	local o = { ClassName = class, children = {}, FindFirstChild = findChild }
	return setmetatable(o, {
		__newindex = function(t, k, v)
			if k == "Parent" and v then table.insert(v.children, t) end
			rawset(t, k, v)
		end,
	})
end
local Data = load({
	game = { GetService = function() return Players end },
	script = { Parent = { Parent = { Packages = { ProfileStore = { __m = ProfileStore } } } } },
	require = function(x) return x.__m end,
	Instance = { new = newInstance },
	task = { spawn = function(f, ...) f(...) end },
})
local player = { UserId = 7, Parent = Players, children = {}, FindFirstChild = findChild, Kick = function() end }

-- the player joins (Data.start loads everyone already in the game)
function Players:GetPlayers() return { player } end
Data.start()

case("a reset brings back the template values and fresh tables", function()
	local d = Data.get(player)
	d.coins, d.shovel, d.goal, d.hatched = 5000, 3, 7, 12
	table.insert(d.pets, { id = "fox", rarity = "epic" })
	d.incubators["1"] = { egg = "grass", started = 0 }
	Data.addCoins(player, 0)
	Data.reset(player)
	d = Data.get(player)
	eq(d.coins, 0, "coins"); eq(d.shovel, 1, "shovel"); eq(d.goal, 1, "goal"); eq(d.hatched, 0, "hatched")
	eq(#d.pets, 0, "pets"); eq(next(d.incubators), nil, "incubators")
end)
case("leaderstats follow the reset", function()
	local ls = player:FindFirstChild("leaderstats")
	eq(ls:FindFirstChild("Coins").Value, 0, "Coins")
	eq(ls:FindFirstChild("Pets").Value, 0, "Pets")
end)
case("a new save has sound on", function()
	eq(template.muted, false, "template")
end)
case("the sound button only stores true or false", function()
	eq(Data.setMuted(player, "yes"), false, "a string is ignored")
	eq(Data.get(player).muted, false, "still on")
	eq(Data.setMuted(player, true), true, "true is stored")
	eq(Data.get(player).muted, true, "muted")
end)
case("a reset keeps the sound setting (it is not progress)", function()
	Data.setMuted(player, true)
	Data.get(player).coins = 99
	Data.reset(player)
	eq(Data.get(player).muted, true, "still muted"); eq(Data.get(player).coins, 0, "coins reset")
	Data.setMuted(player, false)
end)
case("after a reset the save does not share tables with the template", function()
	local d = Data.get(player)
	table.insert(d.pets, { id = "chick", rarity = "common" })
	eq(#template.pets, 0, "template pets untouched")
	Data.reset(player)
	eq(#Data.get(player).pets, 0, "second reset is empty again")
end)
finish()
