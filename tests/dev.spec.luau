-- source: src/server/Services/Dev.luau
-- /resetme: who may use it, and that a reset refreshes everything around the save.
local calls: { string } = {}
local function rec(name) return function() table.insert(calls, name) end end
local modules = {
	Data = { get = function() return {} end, reset = rec("Data.reset") },
	Goals = { send = rec("Goals.send"), toast = rec("Goals.toast") },
	Eggs = { reset = rec("Eggs.reset") },
	Pets = { refresh = rec("Pets.refresh") },
	Plots = { sendHome = rec("Plots.sendHome") },
	Shop = { refresh = rec("Shop.refresh") },
}
local studio = false
local Enum = { CreatorType = { User = "User", Group = "Group" } }
local game = {
	CreatorId = 1001,
	CreatorType = Enum.CreatorType.User,
	GetService = function(_, name)
		if name == "RunService" then return { IsStudio = function() return studio end } end
		return {}
	end,
}
local parent = {}
for name, m in modules do parent[name] = { __m = m } end
local Color3 = { fromRGB = function(r, g, b) return { r, g, b } end }
local Dev = load({ game = game, Enum = Enum, Color3 = Color3, script = { Parent = parent }, require = function(x) return x.__m end })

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
finish()
