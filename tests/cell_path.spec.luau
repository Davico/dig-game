-- source: src/server/Guard/CellPath.luau
-- The badger walks through tunnels, falls down holes, steps up one block, never up a ladder or two blocks.
local P = load({ Vector3 = Vector3 })

-- a small world: everything is solid except the cells we carve (y grows downward)
local function world(): ({ [string]: boolean }, (number, number, number) -> boolean, (number, number, number) -> ())
	local air: { [string]: boolean } = {}
	local function isAir(x: number, y: number, z: number): boolean return air[`{x},{y},{z}`] == true end
	local function carve(x: number, y: number, z: number) air[`{x},{y},{z}`] = true end
	return air, isAir, carve
end
local function last(path) return path[#path] end
local function has(path, c): boolean
	for _, p in path do if p == c then return true end end
	return false
end

case("a straight tunnel: walks to the end", function()
	local _, isAir, carve = world()
	for x = 0, 5 do carve(x, 5, 0) end
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(5, 5, 0))
	eq(reached, true, "reached"); eq(#path, 6, "cells"); eq(last(path), v3(5, 5, 0), "end")
end)
case("an L-shaped tunnel: goes around the corner", function()
	local _, isAir, carve = world()
	for x = 0, 3 do carve(x, 5, 0) end
	for z = 1, 3 do carve(3, 5, z) end
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(3, 5, 3))
	eq(reached, true, "reached"); eq(#path, 7, "cells"); eq(has(path, v3(3, 5, 0)), true, "corner")
end)
case("falls down a hole and lands", function()
	local _, isAir, carve = world()
	carve(0, 5, 0); carve(1, 5, 0); carve(1, 6, 0); carve(1, 7, 0); carve(2, 7, 0)
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(2, 7, 0))
	eq(reached, true, "reached")
	eq(has(path, v3(1, 5, 0)), true, "walks out over the hole"); eq(has(path, v3(1, 7, 0)), true, "lands")
end)
case("steps up one block", function()
	local _, isAir, carve = world()
	carve(0, 5, 0); carve(0, 4, 0) -- room above the head
	carve(1, 4, 0) -- on top of the solid (1, 5, 0)
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(1, 4, 0))
	eq(reached, true, "reached"); eq(has(path, v3(0, 4, 0)), true, "up first")
end)
case("never up two blocks: stops at the nearest cell", function()
	local _, isAir, carve = world()
	carve(0, 5, 0); carve(0, 4, 0); carve(0, 3, 0)
	carve(1, 3, 0) -- on top of a wall two blocks high
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(1, 3, 0))
	eq(reached, false, "reached"); eq(last(path), v3(0, 5, 0), "waits at the bottom")
end)
case("walks up stairs, however high", function()
	local _, isAir, carve = world()
	for i = 0, 3 do carve(i, 5 - i, 0); carve(i, 4 - i, 0) end
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(3, 2, 0))
	eq(reached, true, "reached"); eq(last(path), v3(3, 2, 0), "top")
end)
case("never up a ladder shaft: waits under it", function()
	local _, isAir, carve = world()
	carve(0, 8, 0); carve(1, 8, 0)
	for y = 3, 7 do carve(1, y, 0) end -- the shaft (a ladder is air, not a floor)
	carve(2, 3, 0) -- the tunnel at the top
	local path, reached = P.find(isAir, v3(0, 8, 0), v3(1, 5, 0))
	eq(reached, false, "player on the ladder"); eq(last(path), v3(1, 8, 0), "under the ladder")
	path, reached = P.find(isAir, v3(0, 8, 0), v3(2, 3, 0))
	eq(reached, false, "tunnel at the top")
end)
case("never sideways in the air: the far side of a hole is out of reach", function()
	local _, isAir, carve = world()
	carve(0, 5, 0); carve(1, 5, 0); carve(1, 6, 0); carve(1, 7, 0); carve(2, 5, 0); carve(3, 5, 0) -- a hole two deep
	local _, reached = P.find(isAir, v3(0, 5, 0), v3(3, 5, 0))
	eq(reached, false, "falls into the hole instead")
end)
case("no step up without room above its head", function()
	local _, isAir, carve = world()
	carve(0, 5, 0) -- (0, 4, 0) solid
	carve(1, 4, 0)
	local _, reached = P.find(isAir, v3(0, 5, 0), v3(1, 4, 0))
	eq(reached, false, "reached")
end)
case("the leash keeps the search near the nest", function()
	local _, isAir, carve = world()
	for x = 0, 10 do carve(x, 5, 0) end
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(10, 5, 0), function(c) return c.X <= 4 end)
	eq(reached, false, "reached"); eq(last(path), v3(4, 5, 0), "stops at the leash")
end)
case("start = goal, and a start in the air lands first", function()
	local _, isAir, carve = world()
	carve(0, 5, 0); carve(0, 4, 0)
	local path, reached = P.find(isAir, v3(0, 5, 0), v3(0, 5, 0))
	eq(reached, true, "reached"); eq(#path, 1, "one cell")
	path = P.find(isAir, v3(0, 4, 0), v3(0, 5, 0))
	eq(path[1], v3(0, 5, 0), "landed")
end)
-- flying (Echo): through any air, up and down too, never through a block
case("fly: straight up a shaft", function()
	local _, isAir, carve = world()
	for y = 2, 9 do carve(0, y, 0) end
	local path, reached = P.fly(isAir, v3(0, 9, 0), v3(0, 2, 0))
	eq(reached, true, "reached"); eq(#path, 8, "cells")
end)
case("fly: around a corner and up, every step one cell to an air neighbor", function()
	local _, isAir, carve = world()
	for x = 0, 4 do carve(x, 9, 0) end
	for y = 5, 8 do carve(4, y, 0) end
	for z = 1, 3 do carve(4, 5, z) end
	local path, reached = P.fly(isAir, v3(0, 9, 0), v3(4, 5, 3))
	eq(reached, true, "reached")
	for i = 2, #path do
		local a, b = path[i - 1], path[i]
		local d = math.abs(a.X - b.X) + math.abs(a.Y - b.Y) + math.abs(a.Z - b.Z)
		eq(d, 1, `step {i}`)
		eq(isAir(b.X, b.Y, b.Z), true, `air at step {i}`)
	end
end)
case("fly: never through a block; behind a wall it stops at the nearest cell", function()
	local _, isAir, carve = world()
	for x = 0, 3 do carve(x, 5, 0) end
	carve(5, 5, 0) -- a separate pocket behind the solid (4, 5, 0)
	local path, reached = P.fly(isAir, v3(0, 5, 0), v3(5, 5, 0))
	eq(reached, false, "reached"); eq(last(path), v3(3, 5, 0), "waits at the wall")
end)
case("fly: `within` keeps it in the crystal layer, right under a player who climbed out", function()
	local _, isAir, carve = world()
	for y = 15, 26 do carve(3, y, 3) end -- a ladder shaft from the clay into the crystal layer
	local function within(c) return c.Y >= 20 end
	local path, reached = P.fly(isAir, v3(3, 26, 3), v3(3, 17, 3), within)
	eq(reached, false, "reached"); eq(last(path), v3(3, 20, 3), "stops at the crystal top")
end)
case("fly: from inside a block it goes nowhere", function()
	local _, isAir = world()
	local path, reached = P.fly(isAir, v3(0, 5, 0), v3(3, 5, 0))
	eq(reached, false, "reached"); eq(#path, 1, "cells")
end)
case("reach: every cell it can walk to in a few moves", function()
	local _, isAir, carve = world()
	for x = 0, 6 do carve(x, 5, 0) end
	local list = P.reach(isAir, v3(0, 5, 0), 3)
	eq(#list, 4, "start and three steps")
	eq(has(list, v3(3, 5, 0)), true, "three away")
	eq(has(list, v3(4, 5, 0)), false, "four away")
	eq(#P.reach(isAir, v3(0, 9, 0), 3), 0, "inside a block: nothing")
end)
finish()
