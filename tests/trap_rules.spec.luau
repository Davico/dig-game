-- source: src/shared/TrapRules.luau
-- with: src/shared/Config.luau
-- with: src/shared/Grid.luau
-- The TRAP button digs the floor block you just passed, never the one you stand on, only grass or dirt in the field.
local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local T = load({ script = { Parent = { Config = Config, Grid = Grid } }, require = function(x) return x end, Vector3 = Vector3 })
local B = Config.BLOCK

local function feetOver(x: number, y: number, z: number, dx: number?): any
	local c = Grid.toWorld(x, y, z)
	return v3(c.X + (dx or 0), c.Y + B / 2, c.Z) -- standing on top of block (x, y, z)
end
local always = function() return true end

case("grass and dirt in the field only", function()
	eq(T.usable(5, 0, 5), true, "grass")
	eq(T.usable(5, 9, 5), true, "dirt")
	eq(T.usable(5, 10, 5), false, "clay")
	eq(T.usable(-1, 0, 5), false, "outside the field")
end)

case("the button works on the field's grass, not on the ground around it", function()
	eq(T.canTrapAt(feetOver(5, 0, 5)), true, "on the field")
	eq(T.canTrapAt(v3(-60, 0, 0)), false, "on the ground outside")
	eq(T.floorCell(feetOver(7, 3, 2)), v3(7, 3, 2), "the block under the feet")
end)

case("it digs the block just passed, never the one under your feet", function()
	local trail = { v3(3, 0, 5), v3(4, 0, 5), v3(5, 0, 5) }
	eq(T.pick(trail, feetOver(5, 0, 5), always), v3(4, 0, 5), "one behind")
	-- right at the edge of the block behind: too close, take the one before it
	eq(T.pick(trail, feetOver(5, 0, 5, -1.5), always), v3(3, 0, 5), "too close to the edge")
end)

case("only a real floor (solid, air above) on grass or dirt", function()
	local trail = { v3(3, 0, 5), v3(4, 0, 5), v3(5, 0, 5) }
	local gone = function(x) return x ~= 4 end -- (4,0,5) is already a hole
	eq(T.pick(trail, feetOver(5, 0, 5), gone), v3(3, 0, 5), "skips a hole")
	eq(T.pick({ v3(-2, 0, 5), v3(5, 0, 5) }, feetOver(5, 0, 5), always), nil, "outside the field: nothing")
	eq(T.pick({}, feetOver(5, 0, 5), always), nil, "no trail")
end)

case("the recharge shows on the button", function()
	eq(T.charging(14, 4, 10), 1, "just used")
	eq(T.charging(14, 4, 12), 0.5, "half")
	eq(T.charging(14, 4, 14), 0, "ready")
end)
finish()
