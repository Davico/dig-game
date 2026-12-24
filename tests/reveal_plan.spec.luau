-- source: src/client/RevealPlan.luau
-- with: src/shared/Config.luau
-- Five tiers that only grow with rarity, a happy common, no flicker or bright flash, and a tap that skips fairly.
local P = load({})
local Config = loadWith("src/shared/Config.luau", configEnv())
local IDS = { "common", "uncommon", "rare", "epic", "legendary" }

case("every rarity has a tier", function()
	for _, r in Config.RARITIES do
		if not Config.REVEAL[r.id] then error(`no tier for {r.id}`) end
	end
end)
case("effects never shrink with rarity", function()
	for i = 2, #IDS do
		local a, b = Config.REVEAL[IDS[i - 1]], Config.REVEAL[IDS[i]]
		for _, k in { "shakes", "confetti", "rays", "glow", "hold" } do
			if b[k] < a[k] then error(`{IDS[i]}.{k} {b[k]} < {IDS[i - 1]}.{k} {a[k]}`) end
		end
	end
end)
case("common is happy too: confetti and an emoji", function()
	local c = Config.REVEAL.common
	if c.confetti <= 0 then error("no confetti for common") end
	if c.emoji == "" then error("no emoji for common") end
end)
case("no flicker, no bright flash: slow pulse, dimmed background, glow inside the view", function()
	for _, id in IDS do
		local tier = Config.REVEAL[id]
		if tier.pulseHz > 2 then error(`{id} pulses at {tier.pulseHz} Hz`) end
		if tier.dim < 0.35 then error(`{id} background transparency {tier.dim}`) end
		if tier.glow > 0.9 then error(`{id} glow {tier.glow}`) end
		local p = P.build(tier, false)
		if p.pulseHz > 2 or p.dim < 0.35 or p.glow > 0.9 then error(`{id} plan breaks the limits`) end
	end
end)
case("phones get at most half the confetti, never none", function()
	for _, id in IDS do
		local tier = Config.REVEAL[id]
		local phone, desk = P.build(tier, true), P.build(tier, false)
		if phone.confetti > desk.confetti / 2 or phone.confetti < 1 then error(`{id}: phone {phone.confetti}, desktop {desk.confetti}`) end
	end
end)
case("the animation lasts at most 4 s, legendary the longest", function()
	local last = 0
	for _, id in IDS do
		local p = P.build(Config.REVEAL[id], false)
		if p.doneAt > 4 then error(`{id} takes {p.doneAt} s`) end
		if p.doneAt < last then error(`{id} shorter than the tier before`) end
		last = p.doneAt
		if not (p.shakes[1].at < p.crackAt and p.crackAt < p.popAt and p.popAt < p.doneAt) then error(`{id}: order`) end
	end
end)
case("shakes get stronger, the last one is full strength", function()
	local p = P.build(Config.REVEAL.legendary, false)
	for i = 2, #p.shakes do
		if p.shakes[i].strength <= p.shakes[i - 1].strength then error("not stronger") end
	end
	eq(p.shakes[#p.shakes].strength, 1, "last")
end)
case("taps in the first 0.8 s are ignored", function()
	local p = P.build(Config.REVEAL.epic, false)
	eq(P.tap(p, 0, nil), "ignore", "0 s"); eq(P.tap(p, 0.79, nil), "ignore", "0.79 s")
	eq(P.tap(p, 0.81, nil), "skip", "0.81 s")
end)
case("a skip jumps to the end; closing waits 1 s after the skip", function()
	local p = P.build(Config.REVEAL.legendary, false)
	local skipped = 1.2
	eq(P.phase(p, 1.1, nil), "shake", "before")
	eq(P.phase(p, skipped, skipped), "done", "right after the skip")
	if P.timeline(p, skipped, skipped) < p.doneAt then error("timeline did not jump to the end") end
	eq(P.tap(p, 1.5, skipped), "ignore", "0.3 s after skip")
	eq(P.tap(p, 2.19, skipped), "ignore", "0.99 s after skip")
	eq(P.tap(p, 2.2, skipped), "close", "1 s after skip")
	eq(P.autoCloseAt(p, skipped), skipped + p.hold, "closes by itself")
end)
case("after the full animation a tap closes (after a short moment)", function()
	local p = P.build(Config.REVEAL.common, false)
	eq(P.phase(p, p.doneAt, nil), "done", "done")
	eq(P.tap(p, p.doneAt + 0.1, nil), "ignore", "too soon")
	eq(P.tap(p, p.doneAt + 0.3, nil), "close", "close")
	eq(P.autoCloseAt(p, nil), p.doneAt + p.hold, "auto close")
end)
finish()
