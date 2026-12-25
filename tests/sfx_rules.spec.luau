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
finish()
