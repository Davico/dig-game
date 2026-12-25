-- source: src/shared/NestShape.luau
-- with: src/shared/Config.luau
-- with: src/shared/Grid.luau
-- Chamber size per kind: the cells it carves and who is inside. Then every nest in Config: inside the field,
-- chambers never touch, and no chamber of the crystal layer sits under another nest (a shaft from a beam
-- never falls into a second nest).
local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local S = load({ script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local B = Config.BLOCK

local function centerOf(d): (any, number)
	local c = Grid.toWorld(d.ix, d.iy, d.iz)
	return c, c.Y - B / 2
end

case("a badger chamber is 3x3, 2 high: 18 cells, floor cell at iy", function()
	local cells = S.cells({ kind = "badger", ix = 5, iy = 6, iz = 7 })
	eq(#cells, 18, "cells")
	local b = S.box({ kind = "badger", ix = 5, iy = 6, iz = 7 })
	eq(b.y0, 5, "top"); eq(b.y1, 6, "floor"); eq(b.x0, 4, "x0"); eq(b.z1, 8, "z1")
end)
case("an unknown kind gets the small chamber", function()
	eq(#S.cells({ kind = "nope", ix = 5, iy = 6, iz = 7 }), 18, "cells")
end)
case("inside: the chamber plus a small margin, never the tunnel behind a full wall", function()
	local d = { kind = "badger", ix = 5, iy = 6, iz = 7 }
	local c, floorY = centerOf(d)
	local up = v3(0, 2.5, 0)
	eq(S.inside(d, c, floorY, c + up), true, "center")
	eq(S.inside(d, c, floorY, c + up + v3(B * 1.5 + 1, 0, 0)), true, "at the wall")
	eq(S.inside(d, c, floorY, c + up + v3(B * 2.5, 0, 0)), false, "one cell past the wall")
	eq(S.inside(d, c, floorY, c + v3(0, B * 2 + 3, 0)), false, "above the ceiling")
end)
case("gap and stacked", function()
	local a = { x0 = 0, x1 = 2, y0 = 0, y1 = 1, z0 = 0, z1 = 2 }
	eq(S.gap(a, { x0 = 3, x1 = 5, y0 = 0, y1 = 1, z0 = 0, z1 = 2 }), 0, "side by side")
	eq(S.gap(a, { x0 = 4, x1 = 5, y0 = 0, y1 = 1, z0 = 0, z1 = 2 }), 1, "one cell between")
	eq(S.stacked(a, { x0 = 2, x1 = 4, y0 = 9, y1 = 10, z0 = 2, z1 = 4 }), true, "one shared column")
	eq(S.stacked(a, { x0 = 3, x1 = 4, y0 = 9, y1 = 10, z0 = 0, z1 = 4 }), false, "next to it")
end)
case("every nest in Config: chamber inside the field, above bedrock", function()
	for i, d in Config.NESTS do
		local b = S.box(d)
		if b.x0 < 0 or b.z0 < 0 or b.x1 >= Config.FIELD.size or b.z1 >= Config.FIELD.size or b.y0 < 1 then error(`nest {i} leaves the field`) end
		if b.y1 + 1 > Config.FIELD.depth - 1 then error(`nest {i} has no floor`) end
		if Grid.layerAt(b.y1).hardness == math.huge then error(`nest {i} is in bedrock`) end
	end
end)
case("chambers never touch: at least one solid cell between any two", function()
	for i, a in Config.NESTS do
		for j, b in Config.NESTS do
			if i < j and S.gap(S.box(a), S.box(b)) < 1 then error(`nests {i} and {j} touch`) end
		end
	end
end)
case("crystal-layer chambers are under no other nest", function()
	for i, a in Config.NESTS do
		if Grid.layerAt(a.iy).name == "Crystal" then
			for j, b in Config.NESTS do
				if i ~= j and b.iy < a.iy and S.stacked(S.box(a), S.box(b)) then error(`nest {i} is under nest {j}`) end
			end
		end
	end
end)
finish()
