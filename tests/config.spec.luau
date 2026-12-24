-- source: src/shared/Config.luau
-- Config.SOUNDS is complete and kind: quiet repeating sounds, the badger's wake call ends before its eyes open.
local function rgb(r, g, b) return { R = r / 255, G = g / 255, B = b / 255 } end
local Enum = setmetatable({}, { __index = function(_, group)
	return setmetatable({}, { __index = function(_, item) return `Enum.{group}.{item}` end })
end })
local C = load({ Color3 = { fromRGB = rgb, new = function(r, g, b) return { R = r, G = g, B = b } end }, Enum = Enum })

local NAMES = {
	"dig_grass", "dig_dirt", "dig_clay", "dig_blocked", "block_break", "coin", "egg_take",
	"badger_snore", "badger_wake", "badger_caught", "mole_note", "mole_wrong", "cage_open",
	"egg_shake", "egg_crack", "reveal_common", "reveal_uncommon", "reveal_rare", "reveal_epic", "reveal_legendary", "buy",
}

case("every sound the game plays is listed, with a sane volume and pitch", function()
	for _, n in NAMES do
		local s = C.SOUNDS[n]
		if not s then error(`missing {n}`) end
		if type(s.id) ~= "string" then error(`{n}: id must be a string ("" = silent)`) end
		if s.volume <= 0 or s.volume > 1 then error(`{n}: volume {s.volume}`) end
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
case("digging and coins stay quiet (they repeat all the time)", function()
	for _, n in { "dig_grass", "dig_dirt", "dig_clay", "coin" } do
		if C.SOUNDS[n].volume > 0.3 then error(`{n} too loud: {C.SOUNDS[n].volume}`) end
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
finish()
