-- source: src/client/GlowPick.luau
-- with: src/client/FxBudget.luau
-- with: src/shared/Config.luau
-- Only the nearest glowing crystals get a light, and a phone gets at most 5.
local P = load({ Vector3 = Vector3 })
local FxBudget = loadWith("src/client/FxBudget.luau", {})
local Config = loadWith("src/shared/Config.luau", configEnv())

case("nearest n within the radius, nearest first", function()
	local spots = { a = v3(10, 0, 0), b = v3(2, 0, 0), c = v3(5, 0, 0), d = v3(100, 0, 0) }
	local got = P.nearest(spots, v3(0, 0, 0), 2, 50)
	eq(#got, 2, "count"); eq(got[1], "b", "first"); eq(got[2], "c", "second")
	eq(#P.nearest(spots, v3(0, 0, 0), 10, 50), 3, "the far one is out of range")
	eq(#P.nearest({}, v3(0, 0, 0), 10, 50), 0, "none")
end)
case("the face toward a point", function()
	eq(P.face(v3(0, 0, 0), v3(5, 1, 1)), v3(1, 0, 0), "+x")
	eq(P.face(v3(0, 0, 0), v3(1, -9, 2)), v3(0, -1, 0), "-y")
	eq(P.face(v3(0, 0, 0), v3(1, 1, -3)), v3(0, 0, -1), "-z")
end)
case("light budget: a phone gets at most 5 crystal lights, a computer at most 12", function()
	local phone = FxBudget.count(Config.FX, Config.CRYSTAL.lights, true)
	local pc = FxBudget.count(Config.FX, Config.CRYSTAL.lights, false)
	if phone > 5 or phone < 1 then error(`phone {phone}`) end
	if pc > 12 then error(`computer {pc}`) end
end)
finish()
