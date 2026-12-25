-- source: src/client/DepthMoodRules.luau
-- The crystal mood starts exactly at the crystal top, is full a little lower, and never jumps.
local R = load({})
local TOP, FADE = -80, 8

case("none above the crystal top, full once fade studs below", function()
	eq(R.blend(-70, TOP, FADE), 0, "clay")
	eq(R.blend(-80, TOP, FADE), 0, "at the line")
	eq(R.blend(-84, TOP, FADE), 0.5, "halfway")
	eq(R.blend(-88, TOP, FADE), 1, "full")
	eq(R.blend(-120, TOP, FADE), 1, "deep")
end)
case("settles in about the given time, no jump in one frame", function()
	local v, t = 0, 0
	while v < 1 and t < 10 do
		local nv = R.approach(v, 1, 1 / 60, 1.5)
		if nv - v > 0.06 then error(`jumped {nv - v} in one frame`) end
		v, t = nv, t + 1 / 60
	end
	if t < 1 or t > 3 then error(`took {t} s`) end
	eq(R.approach(0.3, 0.3, 1 / 60, 1.5), 0.3, "stays")
end)
finish()
