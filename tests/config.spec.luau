-- source: src/shared/Config.luau
-- Config.SOUNDS is complete and kind: loud enough on phones, repeating sounds quieter, the badger's wake call ends before its eyes open.
local C = load(configEnv())

local NAMES = {
	"dig_grass", "dig_dirt", "dig_clay", "dig_crystal", "dig_blocked", "block_break", "coin", "egg_take",
	"badger_snore", "badger_wake", "badger_caught", "mole_note", "mole_wrong", "cage_open",
	"echo_bell", "echo_sniff", "echo_alert", "echo_boop", "echo_wings", "badger_paws",
	"badger_shout", "badger_charge", "badger_fall", "badger_dizzy", "badger_burrow",
	"music_badger_chase", "music_echo_chase", "badger_whistle", "safe",
	"egg_shake", "egg_crack", "reveal_common", "reveal_uncommon", "reveal_rare", "reveal_epic", "reveal_legendary", "buy",
}

case("every sound the game plays is listed, with a sane volume and pitch", function()
	for _, n in NAMES do
		local s = C.SOUNDS[n]
		if not s then error(`missing {n}`) end
		if type(s.id) ~= "string" then error(`{n}: id must be a string ("" = silent)`) end
		if s.volume <= 0 or s.volume > 10 then error(`{n}: volume {s.volume}`) end
		local p = s.pitch or 1
		if p < 0.5 or p > 2 then error(`{n}: pitch {p}`) end
	end
end)
case("chase loops and music loop; the music stays soft and under the paws / wings when the guard is close", function()
	for _, n in { "echo_wings", "badger_paws", "music_badger_chase", "music_echo_chase" } do
		if C.SOUNDS[n].loop ~= true then error(`{n} is not a loop`) end
	end
	for kind, n in C.CHASE_MUSIC.music do
		local m = C.SOUNDS[n]
		if m.volume > 0.5 then error(`{n} too loud: {m.volume}`) end
		local s = C.SOUNDS[C.PRESSURE.sounds[kind]]
		if not s then error(`{kind}: no chase loop`) end
		if s.volume <= m.volume * (1 - C.CHASE_MUSIC.near) then error(`{kind}: music covers {C.PRESSURE.sounds[kind]}`) end
		if s.volume <= m.volume then error(`{kind}: the loop is not louder than the music`) end
	end
end)
case("one mole sound, four notes: no per-color sounds", function()
	for _, old in { "mole_red", "mole_blue", "mole_yellow", "mole_green" } do
		if C.SOUNDS[old] then error(`{old} should be gone`) end
	end
	eq(table.concat(C.MOLE.notes, ","), "1,1.26,1.5,2", "notes")
end)
case("one shared volume on top, never past the Roblox limit of 10", function()
	if C.SFX_VOLUME <= 0 then error(`SFX_VOLUME {C.SFX_VOLUME}`) end
	for n, s in C.SOUNDS do
		if s.volume * C.SFX_VOLUME > 10 then error(`{n}: {s.volume} x {C.SFX_VOLUME} is past 10`) end
	end
end)
case("digging and coins stay quieter than a breaking block (they repeat all the time)", function()
	for _, n in { "dig_grass", "dig_dirt", "dig_clay", "dig_crystal", "coin" } do
		local v = C.SOUNDS[n].volume
		if v > 0.9 then error(`{n} too loud: {v}`) end
		if v >= C.SOUNDS.block_break.volume then error(`{n} ({v}) not below block_break`) end
	end
end)
case("the badger's wake call plays faster and fits in the warning before its eyes open", function()
	eq(C.SOUNDS.badger_wake.pitch, 1.3, "pitch")
	if C.BADGER.warn < 0.6 then error(`warning too short to hear: {C.BADGER.warn}`) end
end)
case("reveal sounds that share one jingle get a little higher with each rarity; an own jingle plays as uploaded", function()
	local last: { [string]: number } = {}
	for _, r in C.RARITIES do
		local s = C.SOUNDS["reveal_" .. r.id]
		local p = s.pitch or 1
		if last[s.id] and p <= last[s.id] then error(`reveal_{r.id} pitch {p} not above {last[s.id]} (same jingle)`) end
		last[s.id] = p
	end
	eq(C.SOUNDS.reveal_epic.pitch, 1, "epic as uploaded")
	eq(C.SOUNDS.reveal_legendary.pitch, 1, "legendary as uploaded")
	if C.SOUNDS.reveal_epic.id == C.SOUNDS.reveal_legendary.id then error("epic and legendary share a jingle") end
end)
case("guard, shop and egg sounds are loud enough for a phone speaker", function()
	for _, n in { "mole_note", "mole_wrong", "cage_open", "buy", "echo_bell", "echo_sniff", "echo_alert", "echo_boop" } do
		local v = C.SOUNDS[n].volume
		if v < 1 or v > 1.1 then error(`{n}: volume {v}, want 1..1.1`) end
	end
end)
case("long dig hits fade out quickly when the next one starts", function()
	for _, n in { "dig_clay", "dig_crystal", "dig_blocked" } do
		local cut = C.SOUNDS[n].cut
		if not cut or cut <= 0 or cut > 0.2 then error(`{n}: cut {cut}`) end
	end
	eq(C.SOUNDS.dig_blocked.pitch, 0.7, "tonk is lower")
end)
case("the chosen Creator Store ids are in place", function()
	eq(C.SOUNDS.dig_grass.id, "9118684997", "dig_grass")
	eq(C.SOUNDS.dig_dirt.id, "9118598279", "dig_dirt")
	eq(C.SOUNDS.block_break.id, "9118598973", "block_break")
	eq(C.SOUNDS.coin.id, "130378474223829", "coin")
	eq(C.SOUNDS.badger_snore.id, "9113861981", "badger_snore")
	eq(C.SOUNDS.badger_wake.id, "9113629517", "badger_wake")
	eq(C.SOUNDS.badger_caught.id, "9113854411", "badger_caught")
	eq(C.SOUNDS.reveal_common.id, "9116421827", "reveal_common")
	local chosen = {
		echo_bell = "9116224192", echo_sniff = "9119305012", echo_alert = "9125848334", echo_boop = "9113854393",
		dig_crystal = "9119938301", dig_clay = "9118608006", dig_blocked = "9118608006",
		mole_note = "9120288444", mole_wrong = "9113864676", egg_take = "9126072027", cage_open = "9125646918",
		buy = "9113728756", reveal_epic = "9125646934", reveal_legendary = "9114898840",
	}
	for n, id in chosen do eq(C.SOUNDS[n].id, id, n) end
end)
-- sounds that wait for an id to be chosen (silent until then); every other sound has one
local PENDING = { echo_wings = true, badger_paws = true }
case("no sound is silent any more (except those still waiting for an id)", function()
	for n, s in C.SOUNDS do
		if s.id == "" and not PENDING[n] then error(`{n} has no id`) end
	end
	for n in PENDING do
		if not C.SOUNDS[n] then error(`{n} is pending but missing`) end
	end
end)
case("every layer pays coins (bedrock 0)", function()
	for _, l in C.LAYERS do
		if type(l.coins) ~= "number" or l.coins < 0 then error(`{l.name}: coins {l.coins}`) end
	end
end)
case("the badger gives time to react, starts slower than an egg carrier, ends a little faster", function()
	local b = C.BADGER
	if b.react < 0.5 then error(`react {b.react}`) end
	if not (b.speedStart < C.CARRY_SPEED and C.CARRY_SPEED < b.speedMax and b.speedMax <= C.CARRY_SPEED * 1.25) then
		error(`speeds {b.speedStart} / {b.speedMax} around {C.CARRY_SPEED}`)
	end
	if b.firstEggSpeed >= C.CARRY_SPEED then error(`first egg speed {b.firstEggSpeed}`) end
	if b.giveUpAbove < 2 then error(`giveUpAbove {b.giveUpAbove}: one block is a step it can climb`) end
end)
case("the crystal layer: right under the clay, 10 layers, needs the Iron Shovel; bedrock is the last layer", function()
	local byName = {}
	for i, l in C.LAYERS do byName[l.name] = { l = l, i = i } end
	local clay, crystal, bedrock = byName.Clay.l, byName.Crystal.l, byName.Bedrock.l
	eq(byName.Crystal.i, byName.Clay.i + 1, "crystal after clay")
	eq(crystal.from, clay.to + 1, "right under the clay")
	eq(crystal.to - crystal.from + 1, 10, "layers")
	eq(C.SHOVELS[crystal.minShovel].id, "iron", "min shovel")
	eq(crystal.glow, true, "glows")
	eq(bedrock.from, crystal.to + 1, "bedrock right under")
	eq(bedrock.to, C.FIELD.depth - 1, "bedrock is the bottom")
	eq(byName.Bedrock.i, #C.LAYERS, "bedrock last")
	-- every layer follows the one above, no gaps
	for i = 2, #C.LAYERS do eq(C.LAYERS[i].from, C.LAYERS[i - 1].to + 1, C.LAYERS[i].name) end
	-- the Crystal Shovel is clearly better than the Iron one down there
	local iron, best = C.SHOVELS[3].power, C.SHOVELS[4].power
	if math.ceil(crystal.hardness / best) >= math.ceil(crystal.hardness / iron) then error("Crystal Shovel is not faster in crystal") end
end)
finish()
