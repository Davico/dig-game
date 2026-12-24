-- source: src/shared/TokenBucket.luau
-- The server's dig rate limit: lag may bunch up a few hits, but digging faster all the time is not allowed.
local TB = load({})
local GAP = 0.12 -- Config.DIG.minInterval
local RATE, BURST = 1 / GAP, 3

case("a burst of 3 hits arriving together passes, the 4th does not", function()
	local b = TB.new(RATE, BURST, 0)
	eq(TB.take(b, 10), true, "1"); eq(TB.take(b, 10), true, "2"); eq(TB.take(b, 10), true, "3")
	eq(TB.take(b, 10), false, "4")
end)
case("hits sent at the client pace but bunched by lag all pass", function()
	-- the client sends every 0.14 s; the network delivers them in pairs and triples
	local b = TB.new(RATE, BURST, 0)
	local arrive = { 0, 0.28, 0.28, 0.42, 0.84, 0.84, 0.84, 0.98, 1.12, 1.4, 1.4 }
	for i, t in arrive do eq(TB.take(b, t), true, `hit {i} at {t}`) end
end)
case("digging faster than the average all the time is cut to the average", function()
	local b = TB.new(RATE, BURST, 0)
	local ok = 0
	for i = 0, 99 do
		if TB.take(b, i * 0.06) then ok += 1 end -- twice the allowed speed for ~6 s
	end
	local most = math.floor(99 * 0.06 / GAP) + BURST + 1
	if ok > most then error(`{ok} hits passed, at most {most} allowed`) end
	if ok < most - 3 then error(`only {ok} hits passed, expected about {most}`) end
end)
case("a long pause refills only up to the burst", function()
	local b = TB.new(RATE, BURST, 0)
	for _ = 1, 3 do TB.take(b, 0) end
	local n = 0
	for _ = 1, 10 do if TB.take(b, 100) then n += 1 end end
	eq(n, BURST, "after pause")
end)
finish()
