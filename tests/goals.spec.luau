-- source: src/server/Services/Goals.luau
-- Goals never get stuck, and every funnel step is logged exactly once, in order.
local funnel: { number } = {}
local saves: { [any]: any } = {}
local loadedCbs = {}
local Config = { GOALS = { "1", "2", "3", "4", "5", "6", "7", "8" } }
local Net = { get = function(_name) return { FireClient = function() end, FireAllClients = function() end } end }
local Data = {
	get = function(p) return saves[p] end,
	onLoaded = function(cb) table.insert(loadedCbs, cb) end,
}
local services = {
	ReplicatedStorage = { Shared = { Config = { __m = Config }, Net = { __m = Net } } },
	AnalyticsService = { LogOnboardingFunnelStepEvent = function(_, _p, step, _name) table.insert(funnel, step) end },
	RunService = { IsStudio = function() return false end },
}
local Goals = load({
	game = { GetService = function(_, n) return services[n] end },
	script = { Parent = { Data = { __m = Data } } },
	require = function(x) return x.__m end,
})
Goals.start()

local function newPlayer(goal: number, shovel: number?)
	local p = { attrs = {} }
	function p:SetAttribute(k, v) self.attrs[k] = v end
	saves[p] = { goal = goal, shovel = shovel or 1, coins = 0, pets = {}, incubators = {}, hatched = 0, crystalHome = false }
	return p
end
local function join(p) for _, cb in loadedCbs do cb(p, saves[p]) end end
local function steps() return table.concat(funnel, ",") end
local function test(name, f)
	case(name, function()
		table.clear(funnel)
		f()
	end)
end

test("normal order 1..6", function()
	local p = newPlayer(1); join(p)
	for n = 1, 5 do Goals.done(p, n) end
	saves[p].shovel = 2; Goals.done(p, 6)
	eq(saves[p].goal, 7, "goal"); eq(p.attrs.Goal, 7, "Goal attribute")
	eq(steps(), "1,2,3,4,5,6,7", "funnel")
end)
test("repeating a step does nothing", function()
	local p = newPlayer(1); join(p)
	Goals.done(p, 1); Goals.done(p, 1); Goals.done(p, 1)
	eq(saves[p].goal, 2, "goal"); eq(steps(), "1,2", "funnel")
end)
test("taking an egg without digging confirms 1-3", function()
	local p = newPlayer(1); join(p)
	Goals.done(p, 3)
	eq(saves[p].goal, 4, "goal"); eq(steps(), "1,2,3,4", "funnel")
end)
test("finding a nest before digging does not skip (only 3-5 confirm earlier steps)", function()
	local p = newPlayer(1); join(p)
	Goals.done(p, 2)
	eq(saves[p].goal, 1, "goal")
end)
test("shovel bought at goal 5 finishes goal 6 right after opening the egg", function()
	local p = newPlayer(1); join(p)
	for n = 1, 4 do Goals.done(p, n) end
	saves[p].shovel = 2; Goals.done(p, 6)
	eq(saves[p].goal, 5, "still 5")
	Goals.done(p, 5)
	eq(saves[p].goal, 7, "goal"); eq(p.attrs.Goal, 7, "Goal attribute")
	eq(steps(), "1,2,3,4,5,6,7", "funnel")
end)
test("joining at goal 6 with a better shovel finishes it", function()
	local p = newPlayer(6, 2); join(p)
	eq(saves[p].goal, 7, "goal"); eq(steps(), "7", "funnel")
end)
test("joining at goal 6 with the Iron Shovel finishes 6 and 7", function()
	local p = newPlayer(6, 3); join(p)
	eq(saves[p].goal, 8, "goal"); eq(steps(), "7,8", "funnel")
end)
test("goal 7: buying the Stone Shovel does not finish it, the Iron one does", function()
	local p = newPlayer(6, 1); join(p)
	saves[p].shovel = 2; Goals.done(p, 6); Goals.settle(p)
	eq(saves[p].goal, 7, "stone: still 7")
	saves[p].shovel = 3; Goals.done(p, 6); Goals.settle(p)
	eq(saves[p].goal, 8, "iron"); eq(p.attrs.Goal, 8, "Goal attribute"); eq(steps(), "7,8", "funnel")
end)
test("goal 8: a Crystal Egg brought home finishes it", function()
	local p = newPlayer(8, 3); join(p)
	Goals.crystalHome(p)
	eq(saves[p].goal, 9, "goal"); eq(p.attrs.Goal, 9, "Goal attribute"); eq(steps(), "9", "funnel")
end)
test("a beginner on goal 2 brings a Crystal Egg home: the goal stays, goal 8 finishes itself later", function()
	local p = newPlayer(2, 1); join(p)
	Goals.crystalHome(p)
	eq(saves[p].goal, 2, "goal stays"); eq(p.attrs.Goal, 2, "Goal attribute"); eq(steps(), "", "funnel")
	eq(saves[p].crystalHome, true, "remembered in the save")
	-- later: reaching goal 7 with the Iron Shovel goes straight on past goal 8
	saves[p].goal = 6; saves[p].shovel = 3
	Goals.done(p, 6)
	eq(saves[p].goal, 9, "7 and 8 finished themselves"); eq(steps(), "7,8,9", "funnel")
end)
test("joining at goal 6 with the wooden shovel stays", function()
	local p = newPlayer(6, 1); join(p)
	eq(saves[p].goal, 6, "goal"); eq(p.attrs.Goal, 6, "Goal attribute"); eq(steps(), "", "funnel")
end)
test("a returning player past goal 1 logs no Joined", function()
	local p = newPlayer(3); join(p)
	eq(steps(), "", "funnel")
end)
test("after the last goal nothing changes", function()
	local p = newPlayer(9, 4); join(p)
	Goals.done(p, 5); Goals.done(p, 6); Goals.done(p, 8); Goals.crystalHome(p)
	eq(saves[p].goal, 9, "goal"); eq(steps(), "", "funnel")
end)
finish()
