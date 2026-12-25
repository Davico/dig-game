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
case("near the egg: a warning first, then a push", function()
	eq(R.nearEgg(cfg, cfg.warnRadius - 0.1), true, "near"); eq(R.nearEgg(cfg, cfg.warnRadius), false, "at the edge")
	eq(R.warn(cfg, 0), "none", "not near")
	eq(R.warn(cfg, 0.1), "warn", "just came")
	eq(R.warn(cfg, cfg.warnTime), "push", "stayed")
	if cfg.warnTime < 1 then error(`warning too short to notice: {cfg.warnTime}`) end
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
