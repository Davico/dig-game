-- source: src/shared/Config.luau
-- Config.SOUNDS is complete and kind: loud enough on phones, repeating sounds quieter, the badger's wake call ends before its eyes open.
local C = load(configEnv())

local NAMES = {
	"dig_grass", "dig_dirt", "dig_clay", "dig_crystal", "dig_blocked", "block_break", "coin", "egg_take",
	"badger_snore", "badger_wake", "badger_caught", "mole_note", "mole_wrong", "cage_open",
	"echo_bell", "echo_sniff", "echo_alert", "echo_boop",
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
case("reveal sounds get a little higher with each rarity", function()
	local last = 0
	for _, r in C.RARITIES do
		local p = C.SOUNDS["reveal_" .. r.id].pitch or 1
		if p <= last then error(`reveal_{r.id} pitch {p} not above {last}`) end
		last = p
	end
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
