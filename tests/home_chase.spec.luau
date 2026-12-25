-- source: src/server/Guard/HomeChaseRules.luau
-- with: src/shared/Config.luau
-- with: src/shared/Grid.luau
-- with: src/server/Guard/SurfaceMap.luau
-- The "chase home" probe, simulated from the theft to the plot for every badger nest and every plot, with the real
-- Config numbers and the same rules the server plays (HomeChaseRules). Prints a table, and fails when:
--   the mean chase is not 8..15 s, or any chase is shorter than 5 s;
--   running straight home without tricks: never 2 touches, 1 touch in most cases;
--   with a hole (the TRAP button) or stepping aside from each charge: 0 touches in most cases, never 2;
--   standing still for 3 s after climbing out: the egg is lost in most cases;
--   the very first egg (slower, no charge) running straight: at most 1 touch;
--   from the plot to the theft at most 25 s, a whole round (theft, chase, hatch, open) at most 60 s.
-- It is a model on a line (the route), not the engine: the badger follows the player's route; the player climbs a
-- ladder straight up from the nest and runs straight to the nearest point of their plot. What it guesses
-- (measure it in Studio, then fix these numbers):
local CLIMB = 0.7 * 12 -- studs/s up a ladder while carrying (a fast guess: shorter chases, so the 5 s rule is strict)
local TUNNEL = 6 -- studs from the egg to the foot of the ladder
local SIDESTEP = 0.4 -- seconds of a step to the side (no progress home) when the red line shows
local SIDE = 5 -- studs to the side after that step
local TRAP_BACK = 4 -- the cell just passed: its center this far behind the player
local CLIMB_OUT = 0.4 -- seconds to climb out of a 1-block hole after the dizziness

local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local Map = loadWith("src/server/Guard/SurfaceMap.luau", {
	game = { GetService = function() return { Shared = { Config = Config, Grid = Grid } } end },
	require = function(x) return x end,
	Vector3 = Vector3,
})
local R = load({ Vector3 = Vector3 })
local cfg = Config.CHASE_HOME
local catch = Config.BADGER.catchRange
local CARRY = Config.CARRY_SPEED
local B = Config.BLOCK
local HALF = Config.FIELD.size * B / 2

-- one route: tunnel, then the ladder, then the surface (field part, then ground) to the plot's border
type Route = { climb: number, surface: number, field: number }
local function route(d, plot): Route
	local c = Grid.toWorld(d.ix, d.iy, d.iz)
	local dist = Map.distToRect(plot, c.X, c.Z, 2) -- Plots.isOnPlot counts 2 studs past the floor
	-- the field part: walk toward the plot until leaving the field
	local dir = v3(plot.x - c.X, 0, plot.z - c.Z).Unit
	local field = 0
	while field < dist and math.abs(c.X + dir.X * field) < HALF and math.abs(c.Z + dir.Z * field) < HALF do field += 0.5 end
	return { climb = (d.iy + 1) * B, surface = dist, field = field }
end

type Result = { time: number, touches: number, lost: boolean, trapped: number, charges: number }

-- scenario: "straight" | "trap" | "dodge" | "stand"
local function simulate(r: Route, scenario: string, firstEgg: boolean, tier: string?): Result
	local dt = 0.01
	local st = R.new()
	local t = 0
	local up = TUNNEL + r.climb -- where the surface starts on the route
	local finish = up + r.surface
	local p = 0 -- the player on the route (studs)
	local side = 0 -- studs to the side (after stepping away from a charge)
	local stumbleUntil, standUntil = -1, -1
	local stoodOnce = false
	local b = 0 -- the badger on the route
	local mode, modeEnd = "wait", cfg.runAt
	local chargeFrom, chargeLen, dodging = 0, 0, false
	local trapAt: number? = nil
	local trapReady = 0
	local res: Result = { time = 0, touches = 0, lost = false, trapped = 0, charges = 0 }
	local function set(m: string, length: number)
		mode, modeEnd = m, t + length
	end
	while t < 60 do
		t += dt
		-- the player
		local onSurface = p >= up
		if onSurface and scenario == "stand" and not stoodOnce then
			stoodOnce = true
			standUntil = t + 3
		end
		local moving = t >= stumbleUntil and t >= standUntil
		if moving then
			local speed = if p < TUNNEL then CARRY elseif p < up then CLIMB else CARRY
			if dodging and mode == "windup" and t < modeEnd - cfg.windup + SIDESTEP then speed = 0 end
			p = math.min(p + speed * dt, finish)
		end
		if p >= finish then break end
		-- the TRAP button on the field: as soon as it is ready and a cell lies behind
		if scenario == "trap" and onSurface and p - up < r.field and p - up >= TRAP_BACK and t >= trapReady and not trapAt then
			trapAt = p - TRAP_BACK
			trapReady = t + cfg.trapCooldown
		end
		-- the badger
		local function crossTrap(from: number, to: number): boolean
			if trapAt and from < trapAt + 0.5 and to >= trapAt - 0.5 then
				b = trapAt :: number
				trapAt = nil
				res.trapped += 1
				set("trapped", cfg.trapDizzy + CLIMB_OUT)
				return true
			end
			return false
		end
		if mode == "wait" then
			if t >= modeEnd then set("chase", 0) end
		elseif mode == "chase" then
			if p >= TUNNEL and p < up and b < up then
				set("burrow", cfg.burrowTime) -- the player is on the ladder
			else
				local ground = if b >= up - cfg.popBehind then "surface" else "tunnel"
				local gap = p - b
				local room = finish - b - 2 -- it stops a cell before the plot
				local len = if R.chargeReady(cfg, st, gap, onSurface and ground == "surface", firstEgg) then R.chargeLength(cfg, gap, room) else nil
				if len then
					st.charges += 1
					res.charges += 1
					chargeFrom, chargeLen = b, len
					dodging = scenario == "dodge"
					set("windup", cfg.windup)
				else
					local nb = b + math.sign(gap) * math.min(math.abs(gap), R.speed(cfg, ground, tier, firstEgg) * dt)
					if not crossTrap(b, nb) then b = nb end
				end
			end
		elseif mode == "burrow" then
			if t >= modeEnd then set("under", 0) end
		elseif mode == "under" then
			if onSurface then set("rumble", cfg.rumble) end
		elseif mode == "rumble" then
			if t >= modeEnd then
				b = p - cfg.popBehind -- the mound followed popBehind studs behind; it pops out there
				set("pop", cfg.popTime)
			end
		elseif mode == "pop" or mode == "dizzy" or mode == "gloat" or mode == "trapped" then
			if t >= modeEnd then set("chase", 0) end
		elseif mode == "windup" then
			if t >= modeEnd then
				if dodging then side = SIDE end
				set("charge", chargeLen / cfg.chargeSpeed)
			end
		elseif mode == "charge" then
			local nb = math.min(b + cfg.chargeSpeed * dt, chargeFrom + chargeLen)
			if not crossTrap(b, nb) then
				b = nb
				if b >= chargeFrom + chargeLen then set("dizzy", cfg.missDizzy) end
			end
		end
		-- a touch: close enough (a step to the side counts), not while it is dizzy, popping or stuck in a hole
		if side > 0 and mode ~= "windup" and mode ~= "charge" and b < p - 6 then side = 0 end -- past it, back on the way home
		local canTouch = mode == "chase" or mode == "charge"
		if canTouch and math.sqrt((p - b) ^ 2 + side ^ 2) <= catch then
			local what = R.touch(cfg, st, t)
			if what then
				res.touches += 1
				if what == "lost" then
					res.lost = true
					break
				end
				stumbleUntil = t + cfg.stumble
				b = math.min(b, p)
				set("gloat", cfg.touchPause)
			end
		end
	end
	res.time = t
	return res
end

-- every badger nest x every plot
local combos: { { name: string, route: Route } } = {}
local rects = Map.plotRects()
for i, d in Config.NESTS do
	if d.kind == "badger" then
		for k, plot in rects do table.insert(combos, { name = `nest {i} -> plot {k}`, route = route(d, plot) }) end
	end
end

local function runAll(scenario: string, firstEgg: boolean, tier: string?): { Result }
	local list = {}
	for _, c in combos do table.insert(list, simulate(c.route, scenario, firstEgg, tier)) end
	return list
end
local function count(list: { Result }, f: (Result) -> boolean): number
	local n = 0
	for _, x in list do if f(x) then n += 1 end end
	return n
end
local function share(list: { Result }, f: (Result) -> boolean): number
	return count(list, f) / #list
end

local TIERS = { "common", "rare", "epic" }
local SCENARIOS = { "straight", "trap", "dodge", "stand" }

case("the table: share of cases with 0 / 1 / 2 touches (2 = egg lost), and the chase time", function()
	print(`    {#combos} routes (badger nest x plot); time = theft to plot, seconds`)
	for _, tier in TIERS do
		for _, sc in SCENARIOS do
			local list = runAll(sc, false, tier)
			local sum, lo, hi = 0, math.huge, 0
			for _, x in list do
				sum += x.time
				lo, hi = math.min(lo, x.time), math.max(hi, x.time)
			end
			local function pct(n: number): string return string.format("%3d%%", math.floor(share(list, function(x) return x.touches == n end) * 100 + 0.5)) end
			print(string.format("    %-6s %-8s  0:%s 1:%s 2:%s   time mean %4.1f  min %4.1f  max %4.1f", tier, sc, pct(0), pct(1), pct(2), sum / #list, lo, hi))
		end
	end
	local first = runAll("straight", true, "common")
	print(string.format("    first egg straight: 0 touches in %d%%", math.floor(share(first, function(x) return x.touches == 0 end) * 100 + 0.5)))
end)

case("the chase lasts 8..15 s on average, never under 5 s", function()
	for _, tier in TIERS do
		local list = runAll("straight", false, tier)
		local sum = 0
		for i, x in list do
			sum += x.time
			if x.time < 5 then error(`{combos[i].name}: {x.time} s`) end
		end
		local mean = sum / #list
		if mean < 8 or mean > 15 then error(`{tier}: mean {mean} s`) end
	end
end)

case("running straight home: never 2 touches, 1 touch in most cases", function()
	for _, tier in TIERS do
		local list = runAll("straight", false, tier)
		for i, x in list do
			if x.touches >= 2 then error(`{tier} {combos[i].name}: 2 touches`) end
		end
		local one = share(list, function(x) return x.touches == 1 end)
		if one <= 0.5 then error(`{tier}: 1 touch in only {one * 100}%`) end
	end
end)

case("a hole or stepping aside: 0 touches in most cases, never 2", function()
	for _, tier in TIERS do
		for _, sc in { "trap", "dodge" } do
			local list = runAll(sc, false, tier)
			for i, x in list do
				if x.touches >= 2 then error(`{tier} {sc} {combos[i].name}: 2 touches`) end
			end
			local zero = share(list, function(x) return x.touches == 0 end)
			if zero <= 0.5 then error(`{tier} {sc}: 0 touches in only {zero * 100}%`) end
		end
	end
end)

case("the hole really catches it", function()
	local list = runAll("trap", false, "common")
	local caught = share(list, function(x) return x.trapped > 0 end)
	if caught <= 0.5 then error(`it fell in only {caught * 100}%`) end
end)

case("standing still 3 s after climbing out: the egg is lost in most cases", function()
	for _, tier in TIERS do
		local lost = share(runAll("stand", false, tier), function(x) return x.lost end)
		if lost <= 0.5 then error(`{tier}: lost in only {lost * 100}%`) end
	end
end)

case("the very first egg is easier: slower, no charge, at most 1 touch", function()
	for i, x in runAll("straight", true, "common") do
		if x.touches > 1 then error(`{combos[i].name}: {x.touches}`) end
		if x.charges > 0 then error(`{combos[i].name}: a charge on the first egg`) end
	end
end)

-- the round: from the plot to the theft (walk, dig down, wait while the badger looks, take the egg), the chase, then
-- the egg hatches and is opened. Digging: grass 1 hit, dirt 2 (wooden shovel), Config.DIG.minInterval apart.
local WALK = 16
local function hits(iy: number): number
	local n = 0
	for y = 0, iy - 1 do n += Config.LAYERS[if y == 0 then 1 else 2].hardness end
	return n
end
local AVG_WAIT = (function() -- arriving at a random moment: the time until it is asleep again, on average
	local c = Config.BADGER
	local awake = c.warn + (c.awakeMin + c.awakeMax) / 2
	local cycle = (c.sleepMin + c.sleepMax) / 2 + awake
	return awake / cycle * awake / 2
end)()
case("plot to theft at most 25 s, a whole round at most 60 s (the model, no mistakes)", function()
	local worstTake, worstRound, sumRound = 0, 0, 0
	local n = 0
	for i, d in Config.NESTS do
		if d.kind == "badger" then
			local c = Grid.toWorld(d.ix, d.iy, d.iz)
			for k, plot in rects do
				local take = Map.distToRect(plot, c.X, c.Z, 2) / WALK + hits(d.iy) * (Config.DIG.minInterval + 0.02) + 1 + AVG_WAIT + 0.25
				local chase = simulate(route(d, plot), "straight", false, "common").time
				local round = take + chase + Config.EGGS.grass.hatchSeconds + Config.REVEAL.common.hold + 2
				if take > 25 then error(`nest {i} plot {k}: {take} s to the theft`) end
				if round > 60 then error(`nest {i} plot {k}: round {round} s`) end
				worstTake, worstRound = math.max(worstTake, take), math.max(worstRound, round)
				sumRound += round
				n += 1
			end
		end
	end
	print(string.format("    to the theft at most %.1f s; round mean %.1f s, at most %.1f s", worstTake, sumRound / n, worstRound))
end)

case("the badger is always a little slower than you; rarer eggs make it faster", function()
	for _, ground in { "tunnel", "surface" } do
		local last = 0
		for _, tier in TIERS do
			local s = R.speed(cfg, ground, tier, false)
			if s >= CARRY then error(`{ground} {tier}: {s} >= {CARRY}`) end
			if s <= last then error(`{ground} {tier}: not faster than the tier below`) end
			last = s
		end
		if R.speed(cfg, ground, "common", true) >= R.speed(cfg, ground, "common", false) then error("first egg not slower") end
	end
end)

case("touch rules: stumble, protected, then lost", function()
	local st = R.new()
	eq(R.touch(cfg, st, 10), "stumble", "first")
	eq(R.touch(cfg, st, 10 + cfg.protect - 0.1), nil, "protected")
	eq(R.touch(cfg, st, 10 + cfg.protect + 0.1), "lost", "second")
end)

case("charge rules: a window, never after a touch, at most cfg.charges, the line passes the player", function()
	local st = R.new()
	eq(R.chargeReady(cfg, st, (cfg.chargeMin + cfg.chargeMax) / 2, true, false), true, "in the window")
	eq(R.chargeReady(cfg, st, cfg.chargeMax + 1, true, false), false, "too far")
	eq(R.chargeReady(cfg, st, cfg.chargeMin - 1, true, false), false, "too close")
	eq(R.chargeReady(cfg, st, 10, false, false), false, "not on the surface")
	eq(R.chargeReady(cfg, st, 10, true, true), false, "first egg")
	st.charges = cfg.charges
	eq(R.chargeReady(cfg, st, 10, true, false), false, "used up")
	st.charges, st.touches = 0, 1
	eq(R.chargeReady(cfg, st, 10, true, false), false, "after a touch")
	eq(R.chargeLength(cfg, 10, 100), math.min(10 + cfg.overshoot, cfg.chargeDist), "through and past")
	eq(R.chargeLength(cfg, 10, 11), nil, "a plot right behind the player: no charge")
end)

case("it pops out at least popBehind studs behind you, never in front", function()
	local me, home = v3(0, 0, 0), v3(100, 0, 0)
	local spots = { v3(14, 0, 0), v3(-8, 0, 0), v3(-14, 0, 0), v3(-30, 0, 0), v3(0, 0, 14) }
	eq(R.popSpot(cfg, spots, me, home), v3(-14, 0, 0), "straight behind, close to popBehind")
	eq(R.popSpot(cfg, { v3(14, 0, 0), v3(-8, 0, 0) }, me, home), nil, "only in front or too close")
	eq(R.popSpot(cfg, { v3(0, 0, 14) }, me, home), v3(0, 0, 14), "to the side is fine")
end)

finish()
