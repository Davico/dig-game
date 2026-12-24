-- source: src/client/FxBudget.luau
-- with: src/shared/Config.luau
-- Phones get half of every effect (never none), pools stay under the caps, others' effects only nearby.
local B = load({})
local Config = loadWith("src/shared/Config.luau", configEnv())
local FX = Config.FX

case("phones get half, at least 1; desktops get the full count", function()
	eq(B.count(FX, 8, true), 4, "8 on a phone"); eq(B.count(FX, 3, true), 1, "3 on a phone")
	eq(B.count(FX, 1, true), 1, "never 0"); eq(B.count(FX, 8, false), 8, "desktop")
end)
case("every size on a phone is at most half of the desktop one (or 1)", function()
	local d, p = B.sizes(FX, false), B.sizes(FX, true)
	for k, v in d do
		if p[k] > math.max(1, v / 2) then error(`{k}: phone {p[k]}, desktop {v}`) end
	end
end)
case("one hit never needs more cubes than its pool holds", function()
	for _, phone in { false, true } do
		local s = B.sizes(FX, phone)
		if s.breakDebris > s.debris or s.hitDebris > s.debris then error(`cubes per hit over the pool (phone {phone})`) end
	end
end)
case("all pools together stay under the total cap", function()
	for _, phone in { false, true } do
		local s = B.sizes(FX, phone)
		local total = s.debris + s.cracks + s.pops
		if total > FX.maxParts then error(`{total} parts > {FX.maxParts} (phone {phone})`) end
	end
end)
case("others' effects and world sounds only nearby", function()
	eq(B.near(FX.othersRadius, FX.othersRadius), true, "at the edge")
	eq(B.near(FX.othersRadius + 0.1, FX.othersRadius), false, "just past")
	if FX.soundRadius > FX.othersRadius then error("sounds reach further than the effects they belong to") end
end)
finish()
