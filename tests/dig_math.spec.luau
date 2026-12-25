-- source: src/shared/DigMath.luau
-- Crack stages, client prediction that never counts a hit twice, and coins per layer.
local M = load({})
local DIRT, CLAY, BEDROCK = 2, 6, math.huge

case("stage: whole block is 0, then 1..3, never more", function()
	eq(M.stage(0, CLAY), 0, "0/6")
	eq(M.stage(1, CLAY), 1, "1/6"); eq(M.stage(2, CLAY), 2, "2/6"); eq(M.stage(3, CLAY), 2, "3/6")
	eq(M.stage(4, CLAY), 3, "4/6"); eq(M.stage(5, CLAY), 3, "5/6"); eq(M.stage(99, CLAY), 3, "over")
	eq(M.stage(1, DIRT), 2, "1/2")
end)
case("bedrock never shows cracks and never breaks", function()
	eq(M.stage(50, BEDROCK), 0, "stage")
	local d, s, broke = M.predict(0, 0, 8, BEDROCK)
	eq(d, 0, "damage"); eq(s, 0, "stage"); eq(broke, false, "broke")
end)
case("breaks exactly at hardness, not one hit earlier", function()
	local d, s, broke = M.predict(0, 4, 1, CLAY)
	eq(d, 5, "5"); eq(s, 3, "stage"); eq(broke, false, "5/6")
	d, s, broke = M.predict(0, 5, 1, CLAY)
	eq(d, 6, "6"); eq(s, 3, "stage"); eq(broke, true, "6/6")
end)
case("a hit the server already confirmed is not counted twice", function()
	-- one hit predicted locally (total 2), then the server confirms it (Damage = 2): the next hit makes 4, not 6
	local d = M.predict(0, 0, 2, CLAY)
	eq(d, 2, "first")
	d = M.predict(2, d, 2, CLAY)
	eq(d, 4, "second")
end)
case("damage someone else did counts (server ahead of us)", function()
	local d, _, broke = M.predict(4, 1, 1, CLAY)
	eq(d, 5, "damage"); eq(broke, false, "broke")
end)
case("a stronger shovel breaks in fewer hits", function()
	local wood, iron = 0, 0
	local hw, hi = 0, 0
	repeat local _, _, b = M.predict(0, wood, 1, CLAY); wood += 1; hw += 1 until b
	repeat local _, _, b = M.predict(0, iron, 4, CLAY); iron += 4; hi += 1 until b
	eq(hw, 6, "wood hits"); eq(hi, 2, "iron hits")
end)
case("coins come from the layer", function()
	eq(M.coins({ hardness = 1, coins = 1 }), 1, "grass")
	eq(M.coins({ hardness = 6, coins = 3 }), 3, "clay")
end)
case("canDig: the shovel must be strong enough, bedrock never", function()
	local crystal = { hardness = 16, coins = 8, minShovel = 3 }
	eq(M.canDig(crystal, 1), false, "wood"); eq(M.canDig(crystal, 2), false, "stone")
	eq(M.canDig(crystal, 3), true, "iron"); eq(M.canDig(crystal, 4), true, "crystal")
	eq(M.canDig({ hardness = 2, coins = 1 }, 1), true, "dirt with wood")
	eq(M.canDig({ hardness = BEDROCK, coins = 0 }, 4), false, "bedrock")
end)
case("glows: a fixed pattern, about one block in `every`", function()
	local n, total = 0, 0
	for x = 0, 23 do
		for z = 0, 23 do
			for y = 20, 29 do
				total += 1
				if M.glows(x, y, z, 6) then n += 1 end
				eq(M.glows(x, y, z, 6), M.glows(x, y, z, 6), "the same every time")
			end
		end
	end
	local share = n / total
	if share < 1 / 9 or share > 1 / 4 then error(`share {share}`) end
end)
case("chase home: a floor hit on grass or dirt breaks at once while a badger chases you", function()
	eq(M.rushHit("Grass", true, 0, 0), true, "grass under your feet")
	eq(M.rushHit("Dirt", true, -4, 0), true, "dirt lower down")
	eq(M.rushHit("Dirt", true, 4, 0), false, "a wall in front of you")
	eq(M.rushHit("Clay", true, 0, 0), false, "clay: normal digging")
	eq(M.rushHit("Grass", false, 0, 0), false, "not chased")
end)
finish()
