-- source: src/client/ChaseMusicRules.luau
-- with: src/shared/Config.luau
-- The chase music: quick in, slow out (relief), ducked while the badger is in a hole, under the paws when it is close.
local R = load({})
local Config = loadWith("src/shared/Config.luau", configEnv())
local cfg = Config.CHASE_MUSIC
local DT = 1 / 60

-- run `seconds` of frames; returns the last volume and the biggest change between two frames
local function run(st: any, seconds: number, chased: boolean, guard: string?, near: number): (number, number)
	local v, last, jump = 0, nil :: number?, 0
	local t = 0
	while t < seconds - 1e-9 do
		v = R.step(cfg, st, chased, guard, near, DT)
		if last then jump = math.max(jump, math.abs(v - last)) end
		last = v
		t += DT
	end
	return v, jump
end

case("silent before any chase; full volume within 0.3 s of it starting", function()
	local st = R.new()
	eq(R.step(cfg, st, false, nil, 0, DT), 0, "no chase")
	local v = run(st, 0.3, true, "chase", 0)
	if v < 0.999 then error(`only {v} after 0.3 s`) end
	local early = run(R.new(), 0.1, true, "chase", 0)
	if early >= 0.999 then error("jumps in at once: no fade") end
end)
case("on the plot it fades out slowly: still heard after 1.2 s, gone at 1.5 s, no jump", function()
	local st = R.new()
	run(st, 1, true, "chase", 0)
	local mid, jump = run(st, 1.2, false, nil, 0)
	if mid < 0.1 then error(`gone too fast: {mid} at 1.2 s`) end
	if jump > 0.05 then error(`jumped {jump} in one frame`) end
	local done = run(st, 0.31, false, nil, 0)
	eq(done, 0, "silent at 1.5 s")
	eq(st.level, 0, "level")
end)
case("the badger falls into a hole: down to a third quickly, back up after 2 s", function()
	local st = R.new()
	run(st, 1, true, "chase", 0)
	local down = run(st, 0.2, true, "trapped", 0)
	if down > cfg.duck + 1e-6 then error(`not ducked after 0.2 s: {down}`) end
	local held = run(st, 1.6, true, "trapped", 0)
	if math.abs(held - cfg.duck) > 1e-6 then error(`not held at a third: {held}`) end
	local back, jump = run(st, 0.8, true, "trapped", 0) -- still trapped: the duck lasts 2 s, not as long as the hole
	if back < 0.9 then error(`not back after ~2.6 s: {back}`) end
	if jump > 0.05 then error(`jumped {jump} in one frame coming back`) end
end)
case("a new fall ducks again; staying in the hole does not", function()
	local st = R.new()
	run(st, 1, true, "chase", 0)
	run(st, 3, true, "trapped", 0)
	local still = run(st, 0.5, true, "trapped", 0)
	if still < 0.999 then error(`ducked again without a new fall: {still}`) end
	run(st, 0.5, true, "dizzy", 0)
	local again = run(st, 0.3, true, "trapped", 0)
	if again > cfg.duck + 1e-6 then error(`second fall not ducked: {again}`) end
end)
case("the closer the guard, the quieter the music, smoothly; never louder when the chase ends", function()
	local st = R.new()
	local far = run(st, 1, true, "chase", 0)
	local close, jump = run(st, 1, true, "chase", 1)
	if math.abs(close - far * (1 - cfg.near)) > 1e-6 then error(`close {close}, far {far}`) end
	if jump > 0.05 then error(`jumped {jump} as the guard came close`) end
	local prev = close
	local t = 0
	while t < 1.5 do
		local v = R.step(cfg, st, false, nil, 0, DT) -- on the plot: no guard distance any more
		if v > prev + 1e-9 then error(`louder after the chase: {prev} -> {v}`) end
		prev = v
		t += DT
	end
end)
case("music only for guards that chase; never louder than its Config volume", function()
	eq(R.name(cfg, "badger"), "music_badger_chase", "badger"); eq(R.name(cfg, "echo"), "music_echo_chase", "echo")
	eq(R.name(cfg, "mole"), nil, "mole"); eq(R.name(cfg, nil), nil, "no chase")
	for _, kind in { "badger", "echo" } do
		local s = Config.SOUNDS[R.name(cfg, kind) :: string]
		if not s then error(`{kind}: music missing from Config.SOUNDS`) end
		if not s.loop then error(`{kind}: music is not a loop`) end
	end
	local st = R.new()
	local v = run(st, 3, true, "chase", 0)
	if v > 1 then error(`above 1: {v}`) end
end)
finish()
