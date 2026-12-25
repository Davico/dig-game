-- source: src/client/BadgerFxRules.luau
-- with: src/shared/Config.luau
-- The badger's funny moments fit the server's times: it falls in, flails, sits dizzy under stars and peeks out before
-- it climbs out; it sinks out of sight when it burrows and comes up again; the red line fills during the warning.
local Config = loadWith("src/shared/Config.luau", configEnv())
local R = load({})
local function timing(level: string) return R.timing(Config.CHASE_HOME, Config.CHASE_HOME.levels[level]) end
local cfg = timing("common")
local back = timing("rare") -- a level that comes back: it burrows from the hole

case("in the hole: flails first, stars soon, peeks out before it climbs out", function()
	local start = R.pose(cfg, "trapped", 0.05)
	if start.paws < 0.9 then error(`paws {start.paws}`) end
	if start.y > 0.01 then error("already up") end
	eq(R.pose(cfg, "trapped", 0.5).stars, true, "stars")
	local peek = R.pose(cfg, "trapped", cfg.trapped - 0.1)
	if peek.y < R.PEEK - 0.01 then error(`no peek before it climbs out: {peek.y}`) end
	eq(peek.paws, 0, "done flailing")
	if R.PEEK_AT + 0.25 >= cfg.trapped then error("the peek does not fit in its time in the hole") end
	-- coming back: still in the hole when it starts to burrow (no peek, so no jump down)
	if R.pose(back, "trapped", back.trapped).y > 0.3 then error("peeks out, then burrows: a jump") end
end)

case("the theft: it jumps up out of its bed and lands again, with dust", function()
	eq(R.pose(cfg, "shout", 0).y, 0, "starts in bed")
	local top = R.pose(cfg, "shout", R.HOP_TIME / 2).y
	if math.abs(top - R.HOP) > 0.01 then error(`hop {top}`) end
	eq(R.pose(cfg, "shout", R.HOP_TIME).y, 0, "lands")
	eq(R.pose(cfg, "shout", 5).y, 0, "stays down")
	if R.puff("shout") <= 0 then error("no dust") end
	if R.HOP_TIME > Config.CHASE_HOME.runAt - Config.CHASE_HOME.shout then error("the hop does not end before it runs") end
end)

case("every level has its times", function()
	for _, level in Config.CHASE_HOME.levelOrder do
		local t = timing(level)
		if not (t.trapped > 0 and t.burrow > 0) then error(level) end
	end
end)

case("no jumps: every pose moves smoothly", function()
	for _, st in { "shout", "trapped", "dizzy", "gloat", "windup", "burrow", "home", "pop", "emerge" } do
		local last = R.pose(cfg, st, 0)
		for i = 1, 200 do
			local p = R.pose(cfg, st, i * 0.01)
			if math.abs(p.y - last.y) > 0.3 then error(`{st}: y jumps at {i * 0.01}`) end
			last = p
		end
	end
end)

case("burrowing sinks it out of sight; popping out brings it all the way up", function()
	if R.pose(cfg, "burrow", cfg.burrow).y > -R.SINK + 0.01 then error("burrow") end
	if R.pose(back, "burrow", back.burrow).y > -R.SINK + 0.01 then error("burrow, quick level") end
	if R.pose(cfg, "home", cfg.homeBurrow).y > -R.SINK + 0.01 then error("home") end
	if R.pose(cfg, "pop", 0).y > -R.SINK + 0.01 then error("pop starts underground") end
	eq(R.pose(cfg, "pop", cfg.popTime).y, 0, "pop ends up")
	eq(R.pose(cfg, "emerge", R.EMERGE).y, 0, "emerge ends up")
	eq(R.pose(cfg, "chase", 1).y, 0, "running: no pose")
end)

case("dust when it falls in, burrows and pops out; the red line fills during the warning", function()
	for _, st in { "trapped", "burrow", "home", "pop", "emerge" } do
		if R.puff(st) <= 0 then error(`no dust: {st}`) end
	end
	eq(R.puff("chase"), 0, "none while running")
	eq(R.lineFill(cfg, 0), 0, "start")
	eq(R.lineFill(cfg, cfg.windup / 2), 0.5, "half")
	eq(R.lineFill(cfg, cfg.windup), 1, "full when it runs")
end)
finish()
