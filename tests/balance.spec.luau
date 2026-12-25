-- source: src/shared/Config.luau
-- with: src/shared/EggFloor.luau
-- The time model: with the real Config numbers, when does a typical player reach each step? Prints the table, and
-- fails when a balance change moves a step too far from its target. Also: the way home from the deepest nest.
--
-- What players do is guessed here (measure it with the onboarding funnel, then fix these numbers):
--   a Meadow Egg trip takes 160 s the first time (learning), then 110 s; Cave 240 s, then 160 s; Crystal 360 s (learning
--   Echo, caught once), then 240 s. Each trip also pays dig coins. A trip always ends at the plot: that is when an
--   egg goes in the incubator and when a shovel can be bought. The first egg of a kind is waited for and opened; later
--   ones hatch while the next trip runs (3 incubators). The player always does the best egg their shovel allows.
-- "Typical": pets earn 2x their egg's base (a mix of rarities); the range is common-only (1x) .. the average roll.
-- The "chase home" probe (Config.CHASE_HOME.on) makes the Meadow Egg round short: about 50 s to the first egg in the
-- incubator (the first egg opened within 60 s), then about 60 s a round (tests/home_chase.spec.luau models the parts;
-- these add room for looking around and mistakes). Fewer coins from digging per round: the nests are shallow.
-- A faster first loop and the rarity floors over badger nests (better Meadow pets) move every later step earlier;
-- the probe's targets say where they land now.
local C = load(configEnv())
local PROBE = C.CHASE_HOME.on
local EggFloor = loadWith("src/shared/EggFloor.luau", {})

local TRIPS = {
	grass = if PROBE then { first = 50, loop = 60, dig = 6 } else { first = 160, loop = 110, dig = 10 },
	clay = { first = 240, loop = 160, dig = 36 },
	crystal = { first = 360, loop = 240, dig = 110 },
}
local TARGETS = if PROBE
	then { { "egg grass", 1 }, { "Stone", 2 }, { "egg clay", 7.5 }, { "Iron", 13 }, { "egg crystal", 21 } }
	else { { "egg grass", 3 }, { "Stone", 5 }, { "egg clay", 12 }, { "Iron", 20 }, { "egg crystal", 30 } }
local TOLERANCE = 0.2

local function averageMult(): number
	local w, sum = 0, 0
	for _, r in C.RARITIES do w += r.weight; sum += r.weight * r.mult end
	return sum / w
end
-- the probe's rarity floors over badger nests make Meadow pets better on average (EggFloor), by this much
local GRASS_BOOST = if PROBE then EggFloor.averageMult(C.RARITIES, C.CHASE_HOME.tierWeights) / averageMult() else 1

-- seconds until each step, for pets worth `mult` x their egg's base
local function model(mult: number): { [string]: number }
	local t, coins, shovel = 0, 0, 1
	local income = 0
	local seen: { [string]: boolean } = {}
	local at: { [string]: number } = {}
	local names = { [2] = "Stone", [3] = "Iron", [4] = "Crystal Shovel" }
	local function wait(s: number)
		coins += income * s
		t += s
	end
	while t < 4000 and not at["Crystal Shovel"] do
		local egg = if shovel >= 3 then "crystal" elseif shovel >= 2 then "clay" else "grass"
		local trip = TRIPS[egg]
		wait(if seen[egg] then trip.loop else trip.first)
		coins += trip.dig
		if not seen[egg] then
			seen[egg] = true
			wait(C.EGGS[egg].hatchSeconds)
			at["egg " .. egg] = t
		end
		income += C.EGGS[egg].base * mult * (if egg == "grass" then GRASS_BOOST else 1)
		-- at the plot: buy every shovel we can afford (10 s at the shop each)
		while C.SHOVELS[shovel + 1] and coins >= C.SHOVELS[shovel + 1].price do
			wait(10)
			coins -= C.SHOVELS[shovel + 1].price
			shovel += 1
			at[names[shovel]] = t
		end
	end
	return at
end

local function minutes(s: number?): string
	if not s then return "  -  " end
	return string.format("%5.1f", s / 60)
end

case("the time table (minutes): low luck | typical | average luck", function()
	local low, typical, lucky = model(1), model(2), model(averageMult())
	for _, step in { "egg grass", "Stone", "egg clay", "Iron", "egg crystal", "Crystal Shovel" } do
		print(`    {step}{string.rep(" ", 16 - #step)}{minutes(low[step])} |{minutes(typical[step])} |{minutes(lucky[step])}`)
	end
end)
case("a typical player reaches every step within 20% of its target", function()
	local typical = model(2)
	for _, tg in TARGETS do
		local got = typical[tg[1]]
		if not got then error(`{tg[1]}: never`) end
		local want = tg[2] * 60
		if math.abs(got - want) > want * TOLERANCE then error(`{tg[1]}: {got / 60} min, target {tg[2]}`) end
	end
end)
case("the steps come in order, also with low luck", function()
	for _, mult in { 1, 2, averageMult() } do
		local at = model(mult)
		local last = 0
		for _, tg in TARGETS do
			local got = at[tg[1]]
			if not got or got < last then error(`{tg[1]} out of order at {mult}x`) end
			last = got
		end
	end
end)
case("the Stone Shovel stays at 150 coins", function()
	eq(C.SHOVELS[2].price, 150, "stone")
end)

-- the way home from the deepest nest, carrying the egg: up the ladders, then walk to the incubator.
-- Climbing speed is a guess (0.7 x walk speed; measure it in Studio); a tap places up to LADDER_STACK ladders.
local TAP = 0.6 -- seconds per ladder tap while climbing
local WALK = 80 -- studs from the top of the shaft to the incubator, on average
case("the way home from the deepest nest takes less than 60 s, and the ladders are enough", function()
	local deepest = 0
	for _, d in C.NESTS do deepest = math.max(deepest, d.iy) end
	local studs = (deepest + 1) * C.BLOCK
	local ladders = deepest -- one per cell from the floor cell up to the top row (the last block is a jump)
	local taps = math.ceil(ladders / C.LADDER_STACK)
	if ladders > C.MAX_LADDERS then error(`{ladders} ladders, only {C.MAX_LADDERS}`) end
	for _, k in { 0.5, 0.7 } do
		local climb = k * C.CARRY_SPEED
		local ready = studs / climb + WALK / C.CARRY_SPEED + 1
		local placing = ready + taps * TAP
		print(`    climbing {string.format("%.1f", climb)} studs/s: {studs} studs, {ladders} ladders in {taps} taps: {math.floor(ready)} s with ladders ready, {math.floor(placing)} s placing them`)
		if placing >= 60 then error(`{placing} s at {climb} studs/s`) end
	end
end)
case("rarity floors: Meadow pets a little better on average; picking the best of the nearest 3 nests stays sane", function()
	if not PROBE then return end
	local w = C.CHASE_HOME.tierWeights
	local total = w.common + w.rare + w.epic
	local pc, pr, pe = w.common / total, w.rare / total, w.epic / total
	-- the best floor among 3 nests
	local none = pc ^ 3
	local epic = 1 - (1 - pe) ^ 3
	local rare = 1 - none - epic
	local function avgFrom(id: string): number return EggFloor.averageMult(C.RARITIES, { [id] = 1 }) end
	local best3 = none * avgFrom("common") + rare * avgFrom("rare") + epic * avgFrom("epic")
	print(string.format("    Meadow pet: %.2fx plain, %.2fx with floors, %.2fx always taking the best of 3 nests", averageMult(), averageMult() * GRASS_BOOST, best3))
	if GRASS_BOOST > 2 then error(`floors double the income: {GRASS_BOOST}`) end
	if best3 > 3 * averageMult() then error(`best of 3: {best3}`) end
end)
finish()
