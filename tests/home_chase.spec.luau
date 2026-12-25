-- source: src/server/Guard/HomeChaseRules.luau
-- with: src/shared/Config.luau
-- with: src/shared/Grid.luau
-- with: src/server/Guard/SurfaceMap.luau
-- The "chase home" probe, simulated from the theft to the plot for every badger nest x every plot x every level x
-- every way of playing (0, 1 or 2 tricks), with the real Config numbers and the same rules the server plays
-- (HomeChaseRules). Prints a table, and fails unless in at least RULE_SHARE of the cases:
--   easy (the first eggs): the egg is never lost, whatever you do, and there is at most one charge;
--   common: running straight (the lazy player) loses the egg; one trick (a hole, or stepping out of the charge) wins;
--   rare / epic: running straight loses; one trick mostly loses; two tricks win;
-- and the winning way takes 8..15 s on average (never under 5 s), the whole round at most 60 s.
-- It is a model on a line (the route), not the engine: the badger follows the player's route; the player climbs a
-- ladder straight up from the nest and runs straight to the nearest point of their plot. What it guesses
-- (measure it in Studio, then fix these numbers):
local CLIMB = 0.7 * 12 -- studs/s up a ladder while carrying (a fast guess: shorter chases, so the 5 s rule is strict)
local TUNNEL = 6 -- studs from the egg to the foot of the ladder
local SIDESTEP = 0.4 -- seconds of a step to the side (no progress home) when the red band shows
local SIDE = 5 -- studs to the side after that step
local TRAP_BACK = 4 -- the cell just passed: its center this far behind the player
local CLIMB_OUT = 0.4 -- seconds to climb out of a 1-block hole after the dizziness
local TOP = 4 -- the mound starts rumbling when you are this close to the top of the ladder (the top cell)
local NEAR = 16 -- a hole is dug when the badger is this close behind (on the surface)
local RULE_SHARE = 0.8

local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local Map = loadWith("src/server/Guard/SurfaceMap.luau", {
	game = { GetService = function() return { Shared = { Config = Config, Grid = Grid } } end },
	require = function(x) return x end,
	Vector3 = Vector3,
})
local R = load({ Vector3 = Vector3 })
local cfg = Config.CHASE_HOME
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

-- how the player plays: holes and dodges they use (each at most once per chance), stand: stops 3 s on the surface
type Plan = { name: string, holes: number, dodges: number, tricks: number, stand: boolean? }
local PLANS: { Plan } = {
	{ name = "straight", holes = 0, dodges = 0, tricks = 0 },
	{ name = "hole", holes = 1, dodges = 0, tricks = 1 },
	{ name = "dodge", holes = 0, dodges = 1, tricks = 1 },
	{ name = "hole+dodge", holes = 1, dodges = 1, tricks = 2 },
	{ name = "dodge x2", holes = 0, dodges = 2, tricks = 2 },
}
local STAND: Plan = { name = "stand", holes = 0, dodges = 0, tricks = 0, stand = true }

type Result = { time: number, touches: number, lost: boolean, trapped: number, charges: number, dodged: number }

local function simulate(r: Route, level: string, plan: Plan): Result
	local lv = R.def(cfg, level)
	local dt = 0.01
	local st = R.new()
	local t = 0
	local up = TUNNEL + r.climb -- where the surface starts on the route
	local finish = up + r.surface
	local p = 0 -- the player on the route (studs)
	local side = 0 -- studs to the side (after stepping away from a charge)
	local stumbleUntil, standUntil = -1, -1
	local stoodOnce = false
	local holes, dodges = plan.holes, plan.dodges
	local b = 0 -- the badger on the route
	local mode, modeEnd = "wait", cfg.runAt
	local chargeFrom, chargeLen, dodging = 0, 0, false
	local trapAt: number? = nil
	local trapReady = 0
	local res: Result = { time = 0, touches = 0, lost = false, trapped = 0, charges = 0, dodged = 0 }
	local function set(m: string, length: number)
		mode, modeEnd = m, t + length
	end
	while t < 60 do
		t += dt
		-- the player
		local onSurface = p >= up
		if onSurface and plan.stand and not stoodOnce then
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
		-- the TRAP button: on the field, the badger close behind on the surface, a cell between it and you
		local bOut = b >= up - cfg.popBehind and (mode == "chase" or mode == "windup")
		-- (not during a charge it is already stepping out of: one trick per charge)
		if holes > 0 and onSurface and bOut and p - up < r.field and p - up >= TRAP_BACK and t >= trapReady and not trapAt
			and p - b <= NEAR and p - TRAP_BACK > b + 0.5 and not (mode == "windup" and dodging) then
			holes -= 1
			trapAt = p - TRAP_BACK
			trapReady = t + cfg.trapCooldown
		end
		-- the badger
		local function crossTrap(from: number, to: number, charging: boolean): boolean
			if trapAt and from < trapAt + 0.5 and to >= trapAt - 0.5 then
				b = trapAt :: number
				trapAt = nil
				res.trapped += 1
				R.trapped(st, charging)
				if R.after(cfg, level) == "burrow" then
					set("trapped", lv.trapped) -- then it burrows from the hole
				else
					set("trapped", lv.trapped + CLIMB_OUT)
				end
				return true
			end
			return false
		end
		if mode == "wait" then
			if t >= modeEnd then set("chase", 0) end
		elseif mode == "chase" then
			if p >= TUNNEL and p < up and b < up then
				set("burrow", lv.burrow) -- the player is on the ladder
			else
				local ground = if b >= up - cfg.popBehind then "surface" else "tunnel"
				local gap = p - b
				local room = finish - b - 2 -- it stops a cell before the plot
				local len = if R.chargeReady(cfg, level, st, gap, onSurface and ground == "surface", t) then R.chargeLength(cfg, gap, room) else nil
				if len then
					st.charges += 1
					res.charges += 1
					chargeFrom, chargeLen = b, len
					-- a hole already on its path: no need to step aside (one trick per charge)
					local holeAhead = trapAt ~= nil and (trapAt :: number) > b and (trapAt :: number) < b + len
					dodging = dodges > 0 and not holeAhead
					if dodging then
						dodges -= 1
						res.dodged += 1
					end
					set("windup", cfg.windup)
				else
					local nb = b + math.sign(gap) * math.min(math.abs(gap), R.speed(cfg, ground, level) * dt)
					if not crossTrap(b, nb, false) then b = nb end
				end
			end
		elseif mode == "burrow" then
			if t >= modeEnd then set("under", 0) end
		elseif mode == "under" then
			-- the mound starts once you are near the top of the ladder (or out): it pops out as you step off
			if p >= up - TOP then set("rumble", lv.rumble) end
		elseif mode == "rumble" then
			if t >= modeEnd and onSurface then
				b = p - cfg.popBehind -- the mound followed popBehind studs behind; it pops out there
				set("pop", cfg.popTime)
			end
		elseif mode == "trapped" then
			if t >= modeEnd then
				if R.after(cfg, level) == "burrow" then set("burrow", lv.burrow) else set("chase", 0) end
			end
		elseif mode == "dizzy" then
			-- after a miss: it comes back (burrows, pops out behind you) or stays behind and runs after you
			if t >= modeEnd then
				if R.after(cfg, level) == "burrow" then set("burrow", lv.burrow) else set("chase", 0) end
			end
		elseif mode == "pop" or mode == "gloat" then
			if t >= modeEnd then set("chase", 0) end
		elseif mode == "windup" then
			if t >= modeEnd then
				if dodging then side = SIDE end
				set("charge", chargeLen / cfg.chargeSpeed)
			end
		elseif mode == "charge" then
			local nb = math.min(b + cfg.chargeSpeed * dt, chargeFrom + chargeLen)
			if not crossTrap(b, nb, true) then
				b = nb
				if b >= chargeFrom + chargeLen then
					dodging = false
					set("dizzy", lv.dizzy) -- it missed you
				end
			end
		end
		-- a touch: close enough (a step to the side counts), only while it runs or charges
		if side > 0 and mode ~= "windup" and mode ~= "charge" and b < p - 6 then side = 0 end -- past it, back on the way home
		local canTouch = mode == "chase" or mode == "charge"
		if canTouch and math.sqrt((p - b) ^ 2 + side ^ 2) <= cfg.reach then
			local what = R.touch(cfg, level, st, t)
			if what then
				res.touches += 1
				if what == "lost" then
					res.lost = true
					break
				end
				stumbleUntil = t + cfg.stumble
				b = math.min(b, p)
				dodging = false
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

local function runAll(level: string, plan: Plan): { Result }
	local list = {}
	for _, c in combos do table.insert(list, simulate(c.route, level, plan)) end
	return list
end
local function share(list: { Result }, f: (Result) -> boolean): number
	local n = 0
	for _, x in list do if f(x) then n += 1 end end
	return n / #list
end
local function home(x: Result): boolean return not x.lost end
local function pct(k: number): string return string.format("%3d%%", math.floor(k * 100 + 0.5)) end

-- how many tricks each level asks for (the rule of tests: fewer loses, this many wins)
local NEEDS: { [string]: number } = { easy = 0, common = 1, rare = 2, epic = 2 }
local LEVELS = cfg.levelOrder

-- the share of cases that get home, per level and plan; and per number of tricks (the worse of its plans)
local function homeShare(level: string, tricks: number): (number, number)
	local worst, best = 1, 0
	for _, plan in PLANS do
		if plan.tricks == tricks then
			local k = share(runAll(level, plan), home)
			worst, best = math.min(worst, k), math.max(best, k)
		end
	end
	return worst, best
end

case("the table: share of chases that get the egg home, per level and way of playing", function()
	print(`    {#combos} routes (badger nest x plot); time = theft to plot or to losing the egg, seconds`)
	print("    level   plan         home  lost  charges  time mean  min")
	for _, level in LEVELS do
		for _, plan in PLANS do
			local list = runAll(level, plan)
			local sum, lo, ch = 0, math.huge, 0
			for _, x in list do
				sum += x.time
				lo = math.min(lo, x.time)
				ch += x.charges
			end
			print(string.format("    %-7s %-11s  %s  %s   %4.1f     %4.1f   %4.1f", level, plan.name,
				pct(share(list, home)), pct(share(list, function(x) return x.lost end)), ch / #list, sum / #list, lo))
		end
	end
	print("    level x tricks (home, the worse plan .. the better one):")
	for _, level in LEVELS do
		local cells = {}
		for tricks = 0, 2 do
			local worst, best = homeShare(level, tricks)
			table.insert(cells, `{tricks}: {pct(worst)}..{pct(best)}`)
		end
		print(string.format("    %-7s %s", level, table.concat(cells, "   ")))
	end
end)

case("easy (the first eggs): the egg is never lost while running, and at most one charge", function()
	for _, plan in { PLANS[1], PLANS[2], PLANS[3], STAND } do
		for i, x in runAll("easy", plan) do
			if x.lost then error(`{plan.name} {combos[i].name}: lost on easy`) end
			if x.charges > 1 then error(`{plan.name} {combos[i].name}: {x.charges} charges on easy`) end
		end
	end
end)

case("the lazy player test: running straight home loses the egg (all but easy)", function()
	for _, level in LEVELS do
		if level ~= "easy" then
			local lost = 1 - share(runAll(level, PLANS[1]), home)
			if lost < RULE_SHARE then error(`{level}: straight loses only {pct(lost)}`) end
			local stood = 1 - share(runAll(level, STAND), home)
			if stood < RULE_SHARE then error(`{level}: standing still loses only {pct(stood)}`) end
		end
	end
end)

case("fewer tricks than the level asks for loses; that many wins (each way of doing them)", function()
	for _, level in LEVELS do
		local need = NEEDS[level]
		for _, plan in PLANS do
			local k = share(runAll(level, plan), home)
			if plan.tricks >= need and k < RULE_SHARE then error(`{level} {plan.name}: home only {pct(k)}`) end
			if plan.tricks < need and level ~= "easy" and 1 - k < RULE_SHARE then error(`{level} {plan.name}: lost only {pct(1 - k)}`) end
		end
	end
end)

case("the hole really catches it, and a dodge really dodges", function()
	for _, level in LEVELS do
		local fell = share(runAll(level, PLANS[2]), function(x) return x.trapped > 0 end)
		if fell < RULE_SHARE then error(`{level}: it fell in only {pct(fell)}`) end
		local dodged = share(runAll(level, PLANS[3]), function(x) return x.dodged > 0 end)
		if dodged < RULE_SHARE then error(`{level}: a charge to dodge only {pct(dodged)}`) end
	end
end)

-- the winning way per level: the plan with the tricks it asks for, dodges only (the slowest)
local function winning(level: string): Plan
	for _, plan in PLANS do
		if plan.tricks == NEEDS[level] and plan.holes == 0 then return plan end
	end
	return PLANS[1]
end

case("the winning way lasts 8..15 s on average, never under 5 s", function()
	for _, level in LEVELS do
		local list = runAll(level, winning(level))
		local sum = 0
		for i, x in list do
			sum += x.time
			if not x.lost and x.time < 5 then error(`{level} {combos[i].name}: {x.time} s`) end
		end
		local mean = sum / #list
		if mean < 8 or mean > 15 then error(`{level}: mean {mean} s`) end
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
case("plot to theft at most 25 s, a whole round at most 60 s (the model, the winning way)", function()
	local worstTake, worstRound, sumRound = 0, 0, 0
	local n = 0
	for i, d in Config.NESTS do
		if d.kind == "badger" then
			local c = Grid.toWorld(d.ix, d.iy, d.iz)
			for k, plot in rects do
				local take = Map.distToRect(plot, c.X, c.Z, 2) / WALK + hits(d.iy) * (Config.DIG.minInterval + 0.02) + 1 + AVG_WAIT + 0.25
				local chase = simulate(route(d, plot), "common", winning("common")).time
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

case("the badger is always a little slower than you; harder levels make it faster", function()
	for _, ground in { "tunnel", "surface" } do
		local last = 0
		for _, level in LEVELS do
			local s = R.speed(cfg, ground, level)
			if s >= CARRY then error(`{ground} {level}: {s} >= {CARRY}`) end
			if s <= last then error(`{ground} {level}: not faster than the level below`) end
			last = s
		end
	end
end)

case("levels: the first eggs are easy, then the egg's floor; two losses in a row make the next one easier", function()
	eq(R.level(cfg, "epic", 0, 0), "easy", "first egg")
	eq(R.level(cfg, "rare", cfg.easyEggs - 1, 0), "easy", "second egg")
	eq(R.level(cfg, "common", cfg.easyEggs, 0), "common", "third egg, common")
	eq(R.level(cfg, nil, cfg.easyEggs, 0), "common", "no floor")
	eq(R.level(cfg, "rare", 5, 0), "rare", "rare")
	eq(R.level(cfg, "epic", 5, 0), "epic", "epic")
	eq(R.level(cfg, "epic", 5, cfg.loseStreak - 1), "epic", "one loss: as it is")
	eq(R.level(cfg, "epic", 5, cfg.loseStreak), "rare", "two losses: epic -> rare")
	eq(R.level(cfg, "rare", 5, cfg.loseStreak), "common", "two losses: rare -> common")
	eq(R.level(cfg, "common", 5, cfg.loseStreak + 3), "easy", "common -> easy")
end)

case("badgers over the nest: one per level", function()
	eq(R.badgers(cfg, "common"), "🦡", "common"); eq(R.badgers(cfg, "rare"), "🦡🦡", "rare")
	eq(R.badgers(cfg, "epic"), "🦡🦡🦡", "epic"); eq(R.badgers(cfg, nil), "🦡", "none")
end)

case("touch rules: easy stumbles (then protected), the others lose the egg at once", function()
	local st = R.new()
	eq(R.touch(cfg, "easy", st, 10), "stumble", "easy first")
	eq(R.touch(cfg, "easy", st, 10 + cfg.protect - 0.1), nil, "protected")
	eq(R.touch(cfg, "easy", st, 10 + cfg.protect + 0.1), "stumble", "easy never loses")
	for _, level in { "common", "rare", "epic" } do eq(R.touch(cfg, level, R.new(), 10), "lost", level) end
end)

case("charge rules: a window, never while protected, at most the level's charges, the band passes the player", function()
	local st = R.new()
	local mid = (cfg.chargeMin + cfg.chargeMax) / 2
	eq(R.chargeReady(cfg, "common", st, mid, true, 0), true, "in the window")
	eq(R.chargeReady(cfg, "common", st, cfg.chargeMax + 1, true, 0), false, "too far")
	eq(R.chargeReady(cfg, "common", st, cfg.chargeMin - 1, true, 0), false, "too close")
	eq(R.chargeReady(cfg, "common", st, mid, false, 0), false, "not on the surface")
	st.protectUntil = 5
	eq(R.chargeReady(cfg, "easy", st, mid, true, 4.9), false, "protected after a touch")
	eq(R.chargeReady(cfg, "easy", st, mid, true, 5.1), true, "after the protection")
	for _, level in LEVELS do
		local s = R.new()
		s.charges = R.def(cfg, level).charges
		eq(R.chargeReady(cfg, level, s, mid, true, 0), false, `{level}: used up`)
	end
	eq(R.def(cfg, "easy").charges, 1, "easy: at most one charge")
	eq(R.chargeLength(cfg, 10, 100), math.min(10 + cfg.overshoot, cfg.chargeDist), "through and past")
	eq(R.chargeLength(cfg, 10, 11), nil, "a plot right behind the player: no charge")
end)

case("fair: the warning is 0.8 s and the band is as wide as the touch", function()
	eq(cfg.windup, 0.8, "warning")
	if cfg.reach <= 0 or cfg.reach > 4 then error(`reach {cfg.reach}`) end
end)

case("a hole uses up a charge (not twice when it fell in during one); then it comes back or stays behind", function()
	local st = R.new()
	R.trapped(st, false)
	eq(st.charges, 1, "a hole before a charge")
	R.trapped(st, true)
	eq(st.charges, 1, "a hole during a charge")
	eq(R.after(cfg, "easy"), "dizzy", "easy"); eq(R.after(cfg, "common"), "dizzy", "common")
	eq(R.after(cfg, "rare"), "burrow", "rare"); eq(R.after(cfg, "epic"), "burrow", "epic")
end)

case("it pops out at least popBehind studs behind you, never in front", function()
	local me, homeAt = v3(0, 0, 0), v3(100, 0, 0)
	local spots = { v3(14, 0, 0), v3(-8, 0, 0), v3(-14, 0, 0), v3(-30, 0, 0), v3(0, 0, 14) }
	eq(R.popSpot(cfg, spots, me, homeAt), v3(-14, 0, 0), "straight behind, close to popBehind")
	eq(R.popSpot(cfg, { v3(14, 0, 0), v3(-8, 0, 0) }, me, homeAt), nil, "only in front or too close")
	eq(R.popSpot(cfg, { v3(0, 0, 14) }, me, homeAt), v3(0, 0, 14), "to the side is fine")
end)

finish()
