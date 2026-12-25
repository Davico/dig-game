-- source: src/server/Services/Dev.luau
-- with: src/shared/Config.luau
-- Dev commands: who may use them, that a reset refreshes everything around the save, and /coins /shovel /crystal /badger
-- /pets /soundtest /egg.
local calls: { string } = {}
local function rec(name) return function() table.insert(calls, name) end end
local save = { coins = 0, shovel = 1, pets = {}, hatched = 0 }
local modules = {
	Data = { get = function() return save end, reset = rec("Data.reset"), addCoins = function(_, n) save.coins += n end, refreshPets = rec("Data.refreshPets") },
	Goals = { send = rec("Goals.send"), toast = rec("Goals.toast"), settle = rec("Goals.settle") },
	Eggs = { reset = rec("Eggs.reset") },
	Pets = { refresh = rec("Pets.refresh") },
	Plots = { sendHome = rec("Plots.sendHome") },
	Shop = { refresh = rec("Shop.refresh") },
	Nests = { forceFloor = function(_, floor) table.insert(calls, "Nests.forceFloor " .. floor) return true end },
}
local studio = false
local Enum = { CreatorType = { User = "User", Group = "Group" } }
local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = { toWorld = function(x, y, z) return v3(x, y, z) end }
local fired: { any } = {}
local Net = { get = function(name) return { FireClient = function(_, p) table.insert(fired, { name, p }) end } end }
local game = {
	CreatorId = 1001,
	CreatorType = Enum.CreatorType.User,
	GetService = function(_, name)
		if name == "RunService" then return { IsStudio = function() return studio end } end
		if name == "ReplicatedStorage" then return { Shared = { Config = { __m = Config }, Grid = { __m = Grid }, Net = { __m = Net } } } end
		return {}
	end,
}
local parent = {}
for name, m in modules do parent[name] = { __m = m } end
local Color3 = { fromRGB = function(r, g, b) return { r, g, b } end }
local CFrame = { new = function(p) return { Position = p } end }
local Dev = load({ game = game, Enum = Enum, Color3 = Color3, CFrame = CFrame, Vector3 = Vector3, script = { Parent = parent }, require = function(x) return x.__m end })

local owner = { UserId = 1001 }
local other = { UserId = 2002 }

case("live server: only the owner", function()
	studio = false
	eq(Dev.isAllowed(owner), true, "owner")
	eq(Dev.isAllowed(other), false, "someone else")
end)
case("Studio: everyone (test players have made-up ids)", function()
	studio = true
	eq(Dev.isAllowed(other), true, "test player")
	studio = false
end)
case("a group-owned game: nobody in a live server (CreatorId is the group)", function()
	game.CreatorType = Enum.CreatorType.Group
	eq(Dev.isAllowed({ UserId = 1001 }), false, "user with the group's id")
	game.CreatorType = Enum.CreatorType.User
end)
case("reset: save first, then the world around it, then home and a toast", function()
	table.clear(calls)
	Dev.resetPlayer(owner)
	eq(table.concat(calls, " > "), "Data.reset > Eggs.reset > Pets.refresh > Shop.refresh > Goals.send > Plots.sendHome > Goals.toast", "order")
end)
case("reset does nothing before the save is loaded", function()
	table.clear(calls)
	local get = modules.Data.get
	modules.Data.get = function() return nil end
	Dev.resetPlayer(owner)
	modules.Data.get = get
	eq(#calls, 0, "calls")
end)
case("parse: the command and its word", function()
	local c, a = Dev.parse("/coins 10000"); eq(c, "/coins", "cmd"); eq(a, "10000", "arg")
	c, a = Dev.parse("  /Crystal  "); eq(c, "/crystal", "lower case"); eq(a, nil, "no arg")
	c = Dev.parse("hello"); eq(c, "", "not a command")
end)
case("a player who is not the owner can't use them (live server)", function()
	studio = false
	save.coins = 0
	eq(Dev.handle(other, "/coins 500"), false, "refused"); eq(save.coins, 0, "no coins")
end)
case("/coins and /shovel", function()
	studio = true
	save.coins = 0
	eq(Dev.handle(other, "/coins 10000"), true, "coins"); eq(save.coins, 10000, "added")
	eq(Dev.handle(other, "/coins nope"), true, "bad number: a hint"); eq(save.coins, 10000, "unchanged")
	table.clear(calls)
	Dev.handle(other, "/shovel 3")
	eq(save.shovel, 3, "iron"); eq(table.concat(calls, " > "), "Shop.refresh > Goals.settle > Goals.toast", "refresh")
	Dev.handle(other, "/shovel 9"); eq(save.shovel, 3, "no such shovel")
	studio = false
end)
case("/pets crystal: all five crystal pets", function()
	studio = true
	table.clear(save.pets); save.hatched = 0
	Dev.handle(other, "/pets crystal")
	eq(#save.pets, 5, "pets"); eq(save.hatched, 5, "hatched")
	local rarities = {}
	for _, p in save.pets do rarities[p.rarity] = true end
	for _, r in Config.RARITIES do eq(rarities[r.id], true, r.id) end
	studio = false
end)
case("/crystal: into an Echo chamber's top row, over the corner without a bell", function()
	for k = 1, 3 do
		local c = Dev.crystalCell(k)
		if not c then error(`no Echo chamber {k}`) end
	end
	eq(Dev.crystalCell(4), nil, "only three")
	local first
	for _, d in Config.NESTS do if d.kind == "echo" then first = d break end end
	eq(Dev.crystalCell(1), v3(first.ix + 2, first.iy - 2, first.iz + 2), "the bed corner, top row")
	studio = true
	local root = { CFrame = nil }
	local player = { UserId = 5, Character = { FindFirstChild = function() return root end } }
	Dev.handle(player, "/crystal")
	eq(root.CFrame.Position, v3(first.ix + 2, first.iy - 2, first.iz + 2), "teleported")
	studio = false
end)
case("/soundtest: tells only that player's client to run it; refused for others in a live server", function()
	studio = true
	table.clear(fired)
	eq(Dev.handle(other, "/soundtest"), true, "handled")
	eq(#fired, 1, "fired once"); eq(fired[1][1], "SoundTest", "remote"); eq(fired[1][2], other, "to the player")
	studio = false
	table.clear(fired)
	eq(Dev.handle(other, "/soundtest"), false, "refused"); eq(#fired, 0, "not fired")
end)
case("/badger: into the nearest badger nest, in the corner away from the badger", function()
	local s = Config.NEST_SHAPES.badger
	for _, d in Config.NESTS do
		if d.kind == "badger" then
			eq(Dev.badgerCell(v3(d.ix, d.iy, d.iz)), v3(d.ix - s.half, d.iy, d.iz - s.half), `nest at {d.ix},{d.iz}`)
		end
	end
	studio = true
	local first
	for _, d in Config.NESTS do if d.kind == "badger" then first = d break end end
	local root = { CFrame = nil, Position = v3(first.ix, first.iy - 3, first.iz) }
	local player = { UserId = 5, Character = { FindFirstChild = function() return root end } }
	Dev.handle(player, "/badger")
	eq(root.CFrame.Position, v3(first.ix - s.half, first.iy, first.iz - s.half), "teleported")
	studio = false
end)
case("/egg rare: the nearest badger nest gets that floor; a wrong word only shows how to use it", function()
	studio = true
	local root = { Position = v3(0, 0, 0) }
	local player = { UserId = 5, Character = { FindFirstChild = function() return root end } }
	table.clear(calls)
	Dev.handle(player, "/egg rare")
	eq(calls[1], "Nests.forceFloor rare", "rare")
	table.clear(calls)
	Dev.handle(player, "/egg EPIC")
	eq(calls[1], "Nests.forceFloor epic", "epic, any case")
	table.clear(calls)
	Dev.handle(player, "/egg gold")
	eq(table.concat(calls, ","), "Goals.toast", "unknown: only the hint")
	studio = false
end)
finish()
