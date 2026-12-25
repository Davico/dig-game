-- source: src/server/Guard/EchoRules.luau
-- with: src/shared/Config.luau
-- Echo: the egg only while it is at a bell, a warning before a push, bells that refill, and it stays in the crystals.
local R = load({ Vector3 = Vector3 })
local Config = loadWith("src/shared/Config.luau", configEnv())
local cfg = Config.ECHO

case("the egg can be taken only in bell or sniff", function()
	for _, s in { "bell", "sniff" } do eq(R.canTake(s), true, s) end
	for _, s in { "rest", "warn", "back", "alert", "chase", "confused", "return", "nap" } do eq(R.canTake(s), false, s) end
end)
case("bells work unless it just noticed its egg is gone, or a chase is over (going home, resting)", function()
	eq(R.hearsBells("rest"), true, "rest"); eq(R.hearsBells("warn"), true, "warn"); eq(R.hearsBells("back"), true, "back")
	eq(R.hearsBells("chase"), true, "chase pulls it back")
	for _, s in { "nap", "alert", "confused", "return" } do eq(R.hearsBells(s), false, s) end
end)
local NEVER = math.huge
case("near the egg: a warning first, then a push", function()
	eq(R.nearEgg(cfg, cfg.warnRadius - 0.1), true, "near"); eq(R.nearEgg(cfg, cfg.warnRadius), false, "at the edge")
	eq(R.warn(cfg, 0, NEVER), "none", "not near")
	eq(R.warn(cfg, 0.1, NEVER), "warn", "just came")
	eq(R.warn(cfg, cfg.warnTime - 0.1, NEVER), "warn", "still a warning")
	eq(R.warn(cfg, cfg.warnTime, NEVER), "push", "stayed")
end)
case("the warning lasts 2 s: long enough to read it and look for a bell", function()
	if cfg.warnTime < 2 then error(`warning too short: {cfg.warnTime}`) end
end)
case("after a push: 3 s without a new warning or push", function()
	eq(cfg.pushRest, 3, "pushRest")
	eq(R.resting(cfg, 0), true, "just pushed"); eq(R.resting(cfg, cfg.pushRest - 0.1), true, "almost")
	eq(R.resting(cfg, cfg.pushRest), false, "over"); eq(R.resting(cfg, NEVER), false, "never pushed")
	eq(R.warn(cfg, cfg.warnTime + 5, 1), "none", "resting: no push however long you stay")
	eq(R.warn(cfg, cfg.warnTime + 5, cfg.pushRest), "push", "rest over")
end)
case("Echo pushes gently, with its own numbers (not the badger's)", function()
	if cfg.push >= Config.BADGER.push then error(`push {cfg.push} not gentler than the badger's {Config.BADGER.push}`) end
	if cfg.catchPush >= Config.BADGER.push then error(`catchPush {cfg.catchPush} not gentler than the badger's`) end
	if cfg.push <= 0 or cfg.boopPush <= 0 then error("a push must move you") end
end)

-- the Echo chamber: 5x5 cells, its edge 2.5 blocks from the center
local B = Config.BLOCK
local EDGE = B * 2.5
local C = v3(100, -50, 40)
local function near(a: number, b: number): boolean return math.abs(a - b) < 1e-6 end
case("a push slides you sideways, straight away from Echo, to the chamber's edge and not past it", function()
	local dir, dist = R.pushPath(C, C + v3(4, 0, 0), C, EDGE)
	if not (near(dir.X, 1) and near(dir.Y, 0) and near(dir.Z, 0)) then error(`dir {dir}`) end
	if not near(dist, EDGE - R.BODY - 4) then error(`dist {dist}`) end
	-- Echo above you: still only sideways
	local d2 = R.pushPath(C + v3(0, 6, 0), C + v3(0, 0, -3), C, EDGE)
	if not (near(d2.Y, 0) and near(d2.Z, -1)) then error(`dir {d2}`) end
end)
case("a push never takes you past the edge, whatever the angle", function()
	for i = 0, 35 do
		local a = i * math.pi / 18
		local pos = C + v3(math.cos(a) * 3, 0, math.sin(a) * 3)
		local dir, dist = R.pushPath(C, pos, C, EDGE)
		local stop = pos + dir * dist
		if math.abs(stop.X - C.X) > EDGE - R.BODY + 1e-6 or math.abs(stop.Z - C.Z) > EDGE - R.BODY + 1e-6 then
			error(`past the edge at angle {i * 10}: {stop - C}`)
		end
		if dist <= 0 then error(`no push at angle {i * 10}`) end
	end
end)
case("already at the edge: no push; a boop is short", function()
	local _, dist = R.pushPath(C, C + v3(EDGE - 0.5, 0, 0), C, EDGE)
	eq(dist, 0, "at the edge")
	local _, boop = R.pushPath(C, C + v3(1, 0, 0), C, EDGE, cfg.boopPush)
	eq(boop, cfg.boopPush, "boop")
end)
case("a rung bell is empty, then fills up again", function()
	eq(R.fill(cfg, nil, 5), 1, "never rung"); eq(R.bellReady(cfg, nil, 5), true, "ready")
	eq(R.fill(cfg, 10, 10), 0, "just rung"); eq(R.bellReady(cfg, 10, 10 + cfg.refill / 2), false, "half")
	eq(R.bellReady(cfg, 10, 10 + cfg.refill), true, "full again")
	if cfg.refill <= cfg.sniff then error("a bell must not be ready again while it still sniffs") end
end)
case("it flies only in the crystal layer and on its leash", function()
	local home = v3(11, 25, 11)
	eq(R.within(cfg, v3(11, 20, 11), home), true, "crystal top")
	eq(R.within(cfg, v3(11, 19, 11), home), false, "clay above")
	eq(R.within(cfg, v3(11 + cfg.leash + 1, 25, 11), home), false, "past the leash")
	eq(cfg.minLayer, 20, "the crystal top")
end)
case("after sniffing: alert if the egg is gone, else home", function()
	eq(R.afterSniff(true), "alert", "taken"); eq(R.afterSniff(false), "back", "still there")
end)
case("rests 15 s after an escape, 8 s after a catch (like the badger)", function()
	eq(cfg.restAfterEscape, 15, "escape"); eq(cfg.restAfterCatch, 8, "catch")
end)
finish()
