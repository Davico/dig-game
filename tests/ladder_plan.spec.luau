-- source: src/shared/LadderPlan.luau
-- with: src/shared/NestShape.luau
-- with: src/shared/Config.luau
-- One tap: up to 3 ladders straight up through empty cells in reach, never skipping one, never on an egg or a bell.
local P = load({ Vector3 = Vector3 })
local Config = loadWith("src/shared/Config.luau", configEnv())
local S = loadWith("src/shared/NestShape.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })

-- a shaft of air from y = 2 to y = 12 at x = z = 0; everything else solid
local function okIn(blocked: { [string]: boolean }, reachTop: number)
	return function(c): boolean
		if c.X ~= 0 or c.Z ~= 0 or c.Y < 2 or c.Y > 12 then return false end
		if blocked[P.key(c)] then return false end
		return c.Y >= reachTop
	end
end

case("one tap places three, bottom first, going up", function()
	local cells = P.cells(v3(0, 10, 0), okIn({}, 0), Config.LADDER_STACK)
	eq(Config.LADDER_STACK, 3, "stack")
	eq(#cells, 3, "count"); eq(cells[1], v3(0, 10, 0), "first"); eq(cells[3], v3(0, 8, 0), "top")
end)
case("stops at a solid ceiling", function()
	eq(#P.cells(v3(0, 3, 0), okIn({}, 0), 3), 2, "only 3 and 2 are air")
end)
case("stops at an existing ladder, an egg or a bell: never skips a cell", function()
	local cells = P.cells(v3(0, 10, 0), okIn({ ["0,9,0"] = true }, 0), 3)
	eq(#cells, 1, "only the first")
end)
case("stops where the reach ends", function()
	eq(#P.cells(v3(0, 10, 0), okIn({}, 9), 3), 2, "10 and 9")
	eq(#P.cells(v3(0, 10, 0), okIn({}, 11), 3), 0, "nothing in reach")
end)
case("no ladder cells: the egg's cell, and Echo's three bells", function()
	local badger = S.noLadder({ kind = "badger", ix = 4, iy = 4, iz = 4 })
	eq(#badger, 1, "badger: the egg"); eq(badger[1], v3(4, 4, 4), "egg cell")
	local echo = S.noLadder({ kind = "echo", ix = 11, iy = 25, iz = 11 })
	eq(#echo, 4, "echo: egg + 3 bells")
	eq(#S.bells({ kind = "echo", ix = 11, iy = 25, iz = 11 }), 3, "bells")
end)
finish()
