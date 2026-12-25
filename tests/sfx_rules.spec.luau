-- source: src/client/SfxRules.luau
-- Empty ids are silent, every layer and rarity has its sound, pitch stays in a gentle range.
local R = load({})

case("normalize: empty is silent, a number is a Creator Store asset, full ids pass", function()
	eq(R.normalize(""), nil, "empty")
	eq(R.normalize("9118684997"), "rbxassetid://9118684997", "number")
	eq(R.normalize("rbxassetid://123"), "rbxassetid://123", "rbxassetid")
	eq(R.normalize("rbxasset://sounds/clickfast.wav"), "rbxasset://sounds/clickfast.wav", "rbxasset")
end)
case("every layer has a hit sound; bedrock goes tonk", function()
	eq(R.digSound("Grass"), "dig_grass", "grass")
	eq(R.digSound("Dirt"), "dig_dirt", "dirt")
	eq(R.digSound("Clay"), "dig_clay", "clay")
	eq(R.digSound("Crystal"), "dig_crystal", "crystal")
	eq(R.digSound("Bedrock"), "dig_blocked", "bedrock")
end)
case("hit pitch: a little higher with each crack stage, always between the limits", function()
	eq(R.hitPitch(0, 0.5), 1, "stage 0, no jitter")
	if not (R.hitPitch(3, 0.5) > R.hitPitch(1, 0.5)) then error("pitch does not rise with the stage") end
	for stage = 0, 3 do
		for _, r in { 0, 0.25, 0.5, 0.999 } do
			local p = R.hitPitch(stage, r)
			if p < R.PITCH_MIN or p > R.PITCH_MAX then error(`pitch {p} at stage {stage}, r {r}`) end
		end
	end
	if R.hitPitch(0, 0) == R.hitPitch(0, 0.999) then error("no variation between hits") end
end)
case("every rarity has a reveal sound", function()
	for _, id in { "common", "uncommon", "rare", "epic", "legendary" } do eq(R.revealSound(id), "reveal_" .. id, id) end
	eq(R.revealSound("Legendary"), "reveal_legendary", "name with a capital")
end)
case("the four mole pads play four notes from one sound", function()
	local notes = { 1, 1.26, 1.5, 2 }
	for i, n in notes do eq(R.moleNote(i, notes), n, `pad {i}`) end
	eq(R.moleNote(9, notes), 1, "unknown pad")
end)
case("/soundtest: every name once, in a fixed order", function()
	local order = R.testOrder({ buy = {}, coin = {}, egg_take = {}, block_break = {} })
	eq(table.concat(order, ","), "block_break,buy,coin,egg_take", "sorted")
end)
case("/soundtest waits for the sound at its speed, never too long, unknown length 1 s", function()
	eq(R.testWait(1, 1), 1 + R.TEST_GAP, "1 s")
	eq(R.testWait(1, 2), 0.5 + R.TEST_GAP, "faster")
	eq(R.testWait(20, 1), R.TEST_MAX + R.TEST_GAP, "long")
	eq(R.testWait(0, 1), 1 + R.TEST_GAP, "unknown")
end)
case("/soundtest plays music 5 s, other loops 2 s, a sound once as long as it lasts", function()
	eq(R.testPlayTime("music_badger_chase", true, 120, 1), R.TEST_MUSIC + R.TEST_GAP, "music")
	eq(R.TEST_MUSIC, 5, "5 s of music")
	eq(R.testPlayTime("badger_paws", true, 0.4, 1.3), R.TEST_LOOP + R.TEST_GAP, "loop")
	eq(R.testPlayTime("buy", false, 1, 1), R.testWait(1, 1), "once")
end)
case("/soundtest shows name, id and status; the end lists what did not load", function()
	eq(R.testStatus("", false), "🔇 no id", "no id")
	eq(R.testStatus("123", true), "✅ loaded", "loaded")
	eq(R.testStatus("123", false), "❌ NOT loaded", "failed")
	local line = R.testLine(3, 26, "buy", "9113728756", "✅ loaded")
	for _, part in { "3/26", "buy", "9113728756", "✅ loaded" } do
		if not string.find(line, part, 1, true) then error(`line has no {part}: {line}`) end
	end
	eq(R.testSummary({}), "✅ All sounds loaded", "all")
	local s = R.testSummary({ "buy", "coin (no id)" })
	if not string.find(s, "buy, coin (no id)", 1, true) or not string.find(s, "(2)", 1, true) then error(s) end
end)
finish()
