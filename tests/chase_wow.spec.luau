-- source: src/client/ChaseWowRules.luau
-- with: src/shared/Config.luau
-- The chase's big moments are smooth and kind: the quake grows and fades (no jolt, gentler with reduced motion), the hole
-- window opens and closes softly while its camera comes closer, the egg lands exactly in the incubator, the tips move
-- gently, the confetti falls off the screen.
local R = load({ Vector3 = Vector3 })
local Config = loadWith("src/shared/Config.luau", configEnv())
local DT = 1 / 60

case("quake: nothing before or after; grows without a jolt; fades out; gentler with reduced motion", function()
	local dur = Config.CHASE_HOME.quake
	local x0, y0 = R.quake(-0.1, dur, false)
	eq(x0 + y0, 0, "before")
	local x1, y1 = R.quake(dur, dur, false)
	eq(x1 + y1, 0, "after")
	local lastX, lastY = 0, 0
	local most = 0
	for t = 0, dur, DT do
		local x, y = R.quake(t, dur, false)
		if math.abs(x - lastX) > 0.15 or math.abs(y - lastY) > 0.15 then error(`jolt at {t}`) end
		if math.abs(x) > R.QUAKE + 1e-9 or math.abs(y) > R.QUAKE + 1e-9 then error("too strong") end
		most = math.max(most, math.abs(x), math.abs(y))
		lastX, lastY = x, y
		local cx, cy = R.quake(t, dur, true)
		if math.abs(cx) > math.abs(x) + 1e-9 or math.abs(cy) > math.abs(y) + 1e-9 then error("reduced motion is not gentler") end
	end
	if most < R.QUAKE * 0.3 then error(`hardly felt: {most}`) end
	local xe, ye = R.quake(dur * 0.95, dur, false)
	if math.abs(xe) > R.QUAKE * 0.05 or math.abs(ye) > R.QUAKE * 0.05 then error("does not fade out") end
end)

case("hole window: opens softly, stays, closes softly; its camera comes closer, never jumps", function()
	eq(R.replayOpen(-0.1), 0, "closed before"); eq(R.replayOpen(R.REPLAY), 0, "closed after")
	eq(R.replayOpen(R.REPLAY / 2), 1, "open in the middle")
	local lastO, lastD = 0, R.replayCamera(0)
	for t = 0, R.REPLAY, DT do
		local o = R.replayOpen(t)
		if math.abs(o - lastO) > 0.2 then error(`window jumps at {t}`) end
		local d = R.replayCamera(t)
		if d > lastD + 1e-9 then error(`camera moves away at {t}`) end
		if lastD - d > 1 then error(`camera jumps at {t}`) end
		lastO, lastD = o, d
	end
	eq(R.replayCamera(0), R.REPLAY_FAR, "starts far")
	eq(R.replayCamera(R.REPLAY), R.REPLAY_NEAR, "ends close")
	if R.REPLAY > 2.5 then error("too long: the player keeps running meanwhile") end
end)

case("the egg jumps in an arc and lands exactly in the incubator", function()
	local from, to = v3(0, 10, 0), v3(10, 4, 0)
	local dur = Config.CHASE_HOME.eggJump
	eq(R.eggArc(0, dur, from, to, 5), from, "starts on your head")
	eq(R.eggArc(dur, dur, from, to, 5), to, "lands in the incubator")
	eq(R.eggArc(dur + 1, dur, from, to, 5), to, "stays there")
	local mid = R.eggArc(dur / 2, dur, from, to, 5)
	if math.abs(mid.Y - (7 + 5)) > 1e-6 then error(`not an arc: {mid.Y}`) end
end)

case("tips move gently: the TRAP pulse and the DODGE arrows", function()
	local last = R.pulse(0)
	eq(last, 1, "pulse starts at its size")
	for t = 0, 3, DT do
		local p = R.pulse(t)
		if p < 1 or p > 1.15 + 1e-9 then error(`pulse {p}`) end
		if math.abs(p - last) > 0.03 then error(`pulse jumps at {t}`) end
		last = p
		local s = R.dodgeSlide(t)
		if s < 0 or s > 1 then error(`arrows {s}`) end
	end
	if R.dodgeSlide(0.2) <= 0.5 then error("arrows hardly move in the warning") end
end)

case("confetti: thrown from the top middle, falls off the screen, then gone", function()
	for _, r in { { 0, 0 }, { 0.5, 0.5 }, { 1, 1 }, { 0.2, 0.9 } } do
		local x, y = R.confetti(0, r[1], r[2])
		eq(x, 0.5, "from the middle")
		local _, yEnd = R.confetti(R.CONFETTI_TIME - 0.01, r[1], r[2])
		if (yEnd :: number) < 1 then error(`still on screen at the end: {yEnd}`) end
		local gone = R.confetti(R.CONFETTI_TIME, r[1], r[2])
		eq(gone, nil, "gone")
	end
end)
finish()
