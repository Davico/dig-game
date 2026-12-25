--!strict
-- Onboarding: one clear goal on screen at a time. The current goal is the player's "Goal" attribute;
-- the client reads the text from Config.GOALS. Goals never get stuck: a later step can confirm skipped ones.
local AnalyticsService = game:GetService("AnalyticsService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)

local Goals = {}
local toastRemote = Net.get("Toast")

-- doing one of these steps proves the earlier ones happened (e.g. took an egg through someone else's tunnel).
-- Goal 8 (a Crystal Egg) does not: brought home early, it is remembered (d.crystalHome) and finishes goal 8 by itself
-- once the player gets there, so the shovel goals are never skipped.
local CONFIRMS_EARLIER: { [number]: boolean } = { [3] = true, [4] = true, [5] = true }
local SHOVEL_GOAL = 6
local IRON_GOAL, IRON = 7, 3 -- goal 7: own the Iron Shovel (Config.SHOVELS index 3)
local CRYSTAL_GOAL = 8

-- onboarding funnel: step 1 = joined, step k + 1 = finished goal k
local FUNNEL_STEPS = { "Joined", "Dug first block", "Found nest", "Took egg", "Incubated egg", "Opened egg", "Bought shovel", "Bought Iron Shovel", "Incubated Crystal Egg" }

local function logFunnel(player: Player, step: number)
	local name = FUNNEL_STEPS[step]
	if not name then return end
	if RunService:IsStudio() then print("[funnel]", step, name) end
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
	if not ok then warn("[funnel] " .. tostring(err)) end
end

function Goals.send(player: Player)
	local d = Data.get(player)
	if not d then return end
	player:SetAttribute("Goal", d.goal)
end

local settle: (Player, Data.SaveData) -> ()

-- the only place that moves d.goal forward
local function advance(player: Player, d: Data.SaveData)
	d.goal += 1
	logFunnel(player, d.goal) -- goal k finished = funnel step k + 1
	settle(player, d)
end

-- finish goals that are already done by the time the player reaches them
settle = function(player: Player, d: Data.SaveData)
	if d.goal == SHOVEL_GOAL and d.shovel > 1 then
		advance(player, d)
	elseif d.goal == IRON_GOAL and d.shovel >= IRON then
		advance(player, d)
	elseif d.goal == CRYSTAL_GOAL and d.crystalHome then
		advance(player, d)
	end
end

-- finish goals that are already done (a shovel the goal asks for, a Crystal Egg brought home early)
function Goals.settle(player: Player)
	local d = Data.get(player)
	if not d then return end
	local before = d.goal
	settle(player, d)
	if d.goal ~= before then Goals.send(player) end
end

-- a Crystal Egg reached an incubator: remembered, and goal 8 is done now or as soon as the player gets there
function Goals.crystalHome(player: Player)
	local d = Data.get(player)
	if not d then return end
	d.crystalHome = true
	Goals.done(player, CRYSTAL_GOAL)
end

-- call when the player finished step n (1-based)
function Goals.done(player: Player, n: number)
	local d = Data.get(player)
	if not d or n < d.goal then return end
	if n == d.goal then
		advance(player, d)
	elseif CONFIRMS_EARLIER[n] then
		while d.goal <= n do advance(player, d) end
	else
		return
	end
	Goals.send(player)
end

-- replace: this message takes the place of the ones on screen (one message at a time, e.g. during a chase)
function Goals.toast(player: Player, text: string, color: Color3?, replace: boolean?)
	toastRemote:FireClient(player, text, color, replace == true)
end

function Goals.toastAll(text: string, color: Color3?)
	toastRemote:FireAllClients(text, color)
end

function Goals.start()
	assert(#Config.GOALS >= SHOVEL_GOAL, "Config.GOALS is missing steps")
	assert(#FUNNEL_STEPS == #Config.GOALS + 1, "one funnel step per goal, plus Joined")
	Data.onLoaded(function(player, d)
		if d.goal == 1 then logFunnel(player, 1) end
		settle(player, d)
		Goals.send(player)
	end)
end

return Goals
