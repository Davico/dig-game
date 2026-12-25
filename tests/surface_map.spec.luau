-- source: src/server/Guard/SurfaceMap.luau
-- with: src/shared/Config.luau
-- with: src/shared/Grid.luau
-- with: src/server/Guard/CellPath.luau
-- The badger's map in the "chase home" probe: the field, the ground around it, and plots it never steps on.
local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local CellPath = loadWith("src/server/Guard/CellPath.luau", { Vector3 = Vector3 })
local M = load({
	game = { GetService = function() return { Shared = { Config = Config, Grid = Grid } } end },
	require = function(x) return x end,
	Vector3 = Vector3,
})
local S = Config.FIELD.size
local B = Config.BLOCK

-- a field with nothing dug except what we carve
local dug: { [string]: boolean } = {}
local function fieldAir(x: number, y: number, z: number): boolean return dug[`{x},{y},{z}`] == true end
local map = M.new(fieldAir)

case("above the ground is air, the ground and the pit's walls are solid", function()
	eq(map.isAir(5, -1, 5), true, "over the field")
	eq(map.isAir(-3, -1, 5), true, "over the ground next to the field")
	eq(map.isAir(-1, 0, 5), false, "the pit's wall")
	eq(map.isAir(-5, 0, 5), false, "the ground")
	eq(map.isAir(5, 0, 5), false, "the field's grass")
	eq(M.stands(map.isAir, 5, -1, 5), true, "stands on the grass")
	eq(M.stands(map.isAir, -5, -1, 5), true, "stands on the ground")
	eq(map.isAir(5, -5, 5), false, "never high in the air")
end)

case("every plot is solid in the air row: it never steps on one", function()
	for i, r in M.plotRects() do
		local ix, _, iz = Grid.fromWorld(v3(r.x, 1, r.z))
		eq(map.isAir(ix, -1, iz), false, `plot {i} center`)
		-- the plot's open side, right at its edge
		local ex, _, ez = Grid.fromWorld(v3(r.x + r.ax * (r.half + 1), 1, r.z + r.az * (r.half + 1)))
		eq(map.isAir(ex, -1, ez), false, `plot {i} edge`)
	end
end)

case("plots match Services/Plots: 8 around the pit, open side toward it", function()
	local rects = M.plotRects()
	eq(#rects, Config.PLOTS, "count")
	local r = rects[1]
	eq(math.floor(r.x + 0.5), Config.PLOT_RADIUS, "first plot on +X")
	eq(r.ax, -1, "looks at the pit")
	eq(M.distToRect(r, r.x, r.z, 2), 0, "its center is on it")
	eq(M.distToRect(r, r.x - r.half - 2 - 10, r.z, 2), 10, "10 studs in front of it")
end)

case("from the field to the ground and around to a plot's edge: a walkable way", function()
	-- out of the field's middle, to a cell just in front of plot 1 (the badger cannot go further)
	local r = M.plotRects()[1]
	local gx, _, gz = Grid.fromWorld(v3(r.x - r.half - M.PLOT_MARGIN - 3, 1, r.z))
	local path, reached = CellPath.find(map.isAir, v3(12, -1, 12), v3(gx, -1, gz), map.within)
	eq(reached, true, "reached")
	for _, c in path do
		if c.Y ~= -1 then error(`left the surface at {tostring(c)}`) end
	end
	-- the goal on the plot: it ends at the edge, never on it
	local px, _, pz = Grid.fromWorld(v3(r.x, 1, r.z))
	local p2, r2 = CellPath.find(map.isAir, v3(12, -1, 12), v3(px, -1, pz), map.within)
	eq(r2, false, "never onto the plot")
	local last = p2[#p2]
	local w = Grid.toWorld(last.X, last.Y, last.Z)
	if M.distToRect(r, w.X, w.Z, 0) < 2 then error("ended on the plot") end
end)

case("a hole in the field: it walks in, falls, and steps out of a 1-block hole", function()
	dug["5,0,5"] = true
	local path, reached = CellPath.find(map.isAir, v3(3, -1, 5), v3(8, -1, 5), map.within)
	eq(reached, true, "across")
	dug["5,0,5"] = nil
end)

case("a trap it cannot see is solid for it", function()
	dug["6,0,6"] = true
	local blind = M.new(fieldAir, function(x, y, z) return x == 6 and y == 0 and z == 6 end)
	eq(M.stands(blind.isAir, 6, -1, 6), true, "walks over the trap")
	eq(M.stands(map.isAir, 6, -1, 6), false, "a real hole for everyone else")
	dug["6,0,6"] = nil
end)

case("room for a charge: stops before a hole and before a plot", function()
	local from = Grid.toWorld(2, -1, 5) - v3(0, B / 2, 0)
	eq(M.room(map.isAir, from, v3(1, 0, 0), 20), 20, "open ground")
	dug["7,0,5"] = true
	local room = M.room(map.isAir, from, v3(1, 0, 0), 40)
	if room > (7 - 2) * B or room < (7 - 2 - 1) * B then error(`room {room}`) end
	dug["7,0,5"] = nil
	local r = M.plotRects()[1]
	local near = v3(r.x - r.half - 20, 0, r.z)
	local toPlot = M.room(map.isAir, near, v3(1, 0, 0), 60)
	if toPlot > 20 then error(`ran onto the plot: {toPlot}`) end
end)

case("the search box holds the field and the ring up to the plots", function()
	eq(map.within(v3(0, -1, 0)), true, "field corner")
	eq(map.within(v3(-M.RING, -1, 0)), true, "ring")
	eq(map.within(v3(-M.RING - 1, -1, 0)), false, "past the ring")
	if (S / 2 + M.RING) * B < Config.PLOT_RADIUS - Config.PLOT_SIZE / 2 then error("ring short of the plots") end
end)
finish()
