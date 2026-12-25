-- source: src/shared/EggFloor.luau
-- with: src/shared/Config.luau
-- A badger egg shows its rarity floor before you take it; the pet is never below it, and the animal stays a surprise.
local Config = loadWith("src/shared/Config.luau", configEnv())
local F = load({})
local R = Config.RARITIES
local W = Config.CHASE_HOME.tierWeights

case("floors come by their weights: Common+ most, Epic+ least", function()
	eq(F.pick(W, 0), "common", "low")
	eq(F.pick(W, 0.999), "epic", "high")
	local n = { common = 0, rare = 0, epic = 0 }
	for i = 0, 999 do n[F.pick(W, i / 1000)] += 1 end
	if not (n.common > n.rare and n.rare > n.epic and n.epic > 0) then error(`{n.common} {n.rare} {n.epic}`) end
end)

case("the label: a short word kids can read, with the rarity's name", function()
	eq(F.label(R, "common"), "🥚 Common+", "common")
	eq(F.label(R, "rare"), "💎 Rare+", "rare")
	eq(F.label(R, "epic"), "🔮 Epic+", "epic")
end)

case("the pet is never below the floor, and better is still possible", function()
	for _, floor in F.ORDER do
		local lowest = 99
		local best = 0
		for i = 0, 999 do
			local r = F.roll(R, floor, i / 1000)
			for k, x in R do
				if x == r then lowest, best = math.min(lowest, k), math.max(best, k) end
			end
		end
		local want = 1
		for k, x in R do if x.id == floor then want = k end end
		eq(lowest, want, `{floor}: lowest`)
		eq(best, #R, `{floor}: Legendary still possible`)
	end
	eq(F.roll(R, nil, 0).id, "common", "no floor: from common")
end)

case("floors raise the average pet a little, not wildly (luck is earned by playing, never sold)", function()
	local plain = F.averageMult(R, { common = 1 })
	local with = F.averageMult(R, W)
	if with <= plain then error("no gain") end
	if with > plain * 2 then error(`too much: {with} vs {plain}`) end
	print(string.format("    average pet: %.2fx without floors, %.2fx with them", plain, with))
end)
finish()
