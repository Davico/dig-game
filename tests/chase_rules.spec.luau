-- source: src/server/Guard/ChaseRules.luau
-- with: src/shared/Config.luau
-- The badger chase: speed, catching, giving up, who it chases, and a simulation with the real Config numbers:
-- a straight run is tense, a ladder close to the nest always saves you, a beginner always gets away.
local R = load({ Vector3 = Vector3 })
local Config = loadWith("src/shared/Config.luau", configEnv())
local cfg = Config.BADGER
local CARRY = Config.CARRY_SPEED
local B = Config.BLOCK

local function situation(o: { [string]: any }): any
	local s = { gone = false, elapsed = 1, far = 2, above = 0, reached = true, aboveFor = 0 }
	for k, v in o do s[k] = v end
	return s
end

case("starts slower than an egg carrier and gets a little faster", function()
	if R.speed(cfg, 0, false) >= CARRY then error(`start {R.speed(cfg, 0, false)} not below {CARRY}`) end
	eq(R.speed(cfg, 0, false), cfg.speedStart, "start")
	eq(R.speed(cfg, 100, false), cfg.speedMax, "top")
	if cfg.speedMax <= CARRY or cfg.speedMax > CARRY * 1.25 then error(`top {cfg.speedMax} should be a little above {CARRY}`) end
	eq(R.speed(cfg, -1, false), cfg.speedStart, "no slower before it starts")
end)
case("on the first egg it never gets faster than the carrier", function()
	eq(R.speed(cfg, 100, true), cfg.firstEggSpeed, "top")
	if cfg.firstEggSpeed >= CARRY then error(`first egg speed {cfg.firstEggSpeed} not below {CARRY}`) end
end)
case("after an escape it sleeps 15 s, after a catch 8 s, otherwise a nap", function()
	eq(R.sleepFor(cfg, nil, 0), cfg.sleepMin, "normal, shortest")
	eq(R.sleepFor(cfg, nil, 1), cfg.sleepMax, "normal, longest")
	eq(cfg.restAfterEscape, 15, "escape rest")
	eq(cfg.restAfterCatch, 8, "catch rest")
	eq(R.sleepFor(cfg, R.restKind("above"), 0), 15, "up a ladder")
	eq(R.sleepFor(cfg, R.restKind("far"), 0), 15, "far away")
	eq(R.sleepFor(cfg, R.restKind("time"), 0), 15, "it gave up")
	eq(R.sleepFor(cfg, R.restKind("caught"), 0), 8, "caught")
	eq(R.restKind("gone"), nil, "player left: a normal nap")
	eq(R.restKind("abort"), nil, "field reset: a normal nap")
	if cfg.restAfterCatch <= cfg.sleepMax then error(`catch rest {cfg.restAfterCatch} is not longer than a nap`) end
end)
case("keeps chasing while nothing is wrong", function()
	eq(R.giveUp(cfg, situation({})), nil, "nothing")
end)
case("gives up: player gone, time, too far from the nest", function()
	eq(R.giveUp(cfg, situation({ gone = true })), "gone", "gone")
	eq(R.giveUp(cfg, situation({ elapsed = cfg.chaseTime })), "time", "time")
	eq(R.giveUp(cfg, situation({ far = cfg.leash })), nil, "at the leash")
	eq(R.giveUp(cfg, situation({ far = cfg.leash + 1 })), "far", "past the leash")
end)
case("up a ladder (out of reach, 2 blocks above) for a moment: gives up", function()
	eq(R.giveUp(cfg, situation({ above = 2, reached = false, aboveFor = 0.1 })), nil, "just a jump")
	eq(R.giveUp(cfg, situation({ above = 2, reached = false, aboveFor = cfg.aboveHold })), "above", "on the ladder")
	eq(R.giveUp(cfg, situation({ above = 1, reached = false, aboveFor = 5 })), nil, "one block is not enough")
end)
case("up stairs it can walk: keeps chasing however high", function()
	eq(R.outOfReach(cfg, 3, true), false, "stairs")
	eq(R.giveUp(cfg, situation({ above = 3, reached = true, aboveFor = 5 })), nil, "stairs")
	eq(R.outOfReach(cfg, 2, false), true, "ladder")
end)
case("catches only when it touches you", function()
	eq(R.caught(cfg, v3(0, 0, 0), v3(cfg.catchRange, 0, 0)), true, "at the edge")
	eq(R.caught(cfg, v3(0, 0, 0), v3(cfg.catchRange + 0.1, 0, 0)), false, "just past it")
	eq(R.caught(cfg, v3(0, 0, 0), v3(1, cfg.catchHeight + 0.1, 0)), false, "feet above its back (ladder)")
	eq(R.caught(cfg, v3(0, 0, 0), v3(1, -cfg.catchBelow - 0.1, 0)), false, "far below")
end)
case("chases the nearest egg carrier it may chase, pushes everyone else", function()
	local a = { player = "a", carrying = false, chasable = false, dist = 1 }
	local b = { player = "b", carrying = true, chasable = true, dist = 5 }
	local c = { player = "c", carrying = true, chasable = true, dist = 3 }
	local d = { player = "d", carrying = true, chasable = false, dist = 0 } -- chased already, or this theft had its chase
	local target, push = R.pick({ a, b, c, d })
	eq(target and target.player, "c", "target"); eq(#push, 3, "pushed")
	target, push = R.pick({ a, d })
	eq(target, nil, "nobody to chase"); eq(#push, 2, "both pushed")
end)

-- a run along a straight tunnel from the nest center; the badger's path is as long as the player's
-- (its corner is one cell off the tunnel). ladderAt: studs to a ladder; climb: climbing speed
local function run(o: { ladderAt: number?, climb: number?, firstEgg: boolean? }): (string, number)
	local dt = 1 / 60
	local t, px, py, bx = 0, 0, 0, 0
	local aboveFor = 0
	while t < 60 do
		t += dt
		if o.ladderAt and px >= o.ladderAt then
			px = o.ladderAt
			py += (o.climb or CARRY) * dt
		else
			px += CARRY * dt
		end
		if t >= cfg.headStart then
			local ct = t - cfg.headStart
			bx = math.min(bx + R.speed(cfg, ct, o.firstEgg == true) * dt, px) -- it waits under a ladder
			if R.caught(cfg, v3(bx, 0, 0), v3(px, py, 0)) then return "caught", px - bx end
			local above = math.floor(py / B)
			local reached = py < B
			aboveFor = if R.outOfReach(cfg, above, reached) then aboveFor + dt else 0
			local far = math.floor((px + B / 2) / B)
			local why = R.giveUp(cfg, { gone = false, elapsed = ct, far = far, above = above, reached = reached, aboveFor = aboveFor })
			if why then return why, px - bx end
		end
	end
	return "never", 0
end

case("a straight run without ladders is tense: caught, or closer than 8 studs at the leash", function()
	local why, gap = run({})
	print(`    straight run: {why}, gap {math.floor(gap * 10) / 10} studs`)
	if why ~= "caught" and not (why == "far" and gap < 8) then error(`{why} with a gap of {gap}`) end
end)
case("a ladder 3 cells from the nest always saves you", function()
	for _, k in { 0.5, 0.7, 1 } do
		local why = run({ ladderAt = 3 * B, climb = CARRY * k })
		eq(why, "above", `climbing at {k} x carry speed`)
	end
end)
case("a beginner (first egg) always gets away on a straight run", function()
	local why = run({ firstEgg = true })
	if why == "caught" then error("caught on the first egg") end
end)
finish()
