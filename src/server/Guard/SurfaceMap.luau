--!strict
-- Where the badger may walk in the "chase home" probe: the dig field AND the ground around it. Pure: Config and Grid
-- only, so tests/surface_map.spec.luau runs it in the Luau CLI.
-- The ground fits the grid: the field's grass and the island's ground are both at y = 0, and the pit's walls (cells
-- ix/iz = -1 and 24) are level with them. So a cell with iy < 0 is the air above the ground, and iy >= 0 outside the
-- field is solid ground. Every plot (with a margin) is solid in the air row too: the badger never steps on a plot,
-- never touches a fence, a shop or an incubator, and walks around other players' plots. "Plots are safe" is in the map.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)

export type IsAir = (x: number, y: number, z: number) -> boolean
-- a plot seen from above: center, the unit vector toward the pit (its open side) and half its size
export type Rect = { x: number, z: number, ax: number, az: number, half: number }

local SurfaceMap = {}
local B = Config.BLOCK
local S = Config.FIELD.size
SurfaceMap.ISLAND = 160 -- studs from the middle to the island's edge (Dig's ground slabs are 320 wide)
SurfaceMap.PLOT_MARGIN = 4 -- studs: cell centers this close to a plot (or on it) are blocked
SurfaceMap.TOP = -2 -- the highest row it uses (iy = -1 is where it walks on the ground)
-- the box the path search stays in: the field and a ring around it up to the plots' near edges
SurfaceMap.RING = math.ceil((Config.PLOT_RADIUS - Config.PLOT_SIZE / 2 - S * B / 2) / B) + 2

-- the plots, with the same math as Services/Plots
function SurfaceMap.plotRects(): { Rect }
	local list: { Rect } = {}
	for i = 1, Config.PLOTS do
		local a = (i - 1) / Config.PLOTS * math.pi * 2
		local x, z = math.cos(a) * Config.PLOT_RADIUS, math.sin(a) * Config.PLOT_RADIUS
		local m = math.sqrt(x * x + z * z)
		table.insert(list, { x = x, z = z, ax = -x / m, az = -z / m, half = Config.PLOT_SIZE / 2 })
	end
	return list
end

-- a point's distance outside a plot grown by margin (0: on it)
function SurfaceMap.distToRect(r: Rect, x: number, z: number, margin: number): number
	local dx, dz = x - r.x, z - r.z
	local along = dx * r.ax + dz * r.az
	local side = -dx * r.az + dz * r.ax
	local h = r.half + margin
	local a, s = math.max(math.abs(along) - h, 0), math.max(math.abs(side) - h, 0)
	return math.sqrt(a * a + s * s)
end

function SurfaceMap.inRect(r: Rect, x: number, z: number, margin: number): boolean
	return SurfaceMap.distToRect(r, x, z, margin) <= 0
end

local function cellKey(x: number, z: number): number
	return (z + 512) * 1024 + (x + 512)
end

export type Map = {
	isAir: IsAir,
	blocked: (x: number, z: number) -> boolean, -- a plot (or its margin) covers this column
	within: (c: Vector3) -> boolean, -- inside the box the path search uses
}

-- fieldAir: the dig field (Dig.isAir), asked only for cells inside it; solid: cells to treat as solid anyway
-- (a trap the badger cannot see), nil = none
function SurfaceMap.new(fieldAir: IsAir, solid: ((x: number, y: number, z: number) -> boolean)?): Map
	local rects = SurfaceMap.plotRects()
	local lo = math.floor(-SurfaceMap.ISLAND / B + S / 2)
	local hi = math.ceil(SurfaceMap.ISLAND / B + S / 2) - 1
	local blocked: { [number]: boolean } = {}
	for z = lo, hi do
		for x = lo, hi do
			local p = Grid.toWorld(x, 0, z)
			for _, r in rects do
				if SurfaceMap.inRect(r, p.X, p.Z, SurfaceMap.PLOT_MARGIN) then
					blocked[cellKey(x, z)] = true
					break
				end
			end
		end
	end
	local function isBlocked(x: number, z: number): boolean
		return x < lo or x > hi or z < lo or z > hi or blocked[cellKey(x, z)] == true
	end
	local function isAir(x: number, y: number, z: number): boolean
		if solid and solid(x, y, z) then return false end
		if y >= 0 then
			if x >= 0 and x < S and z >= 0 and z < S and y < Config.FIELD.depth then return fieldAir(x, y, z) end
			return false -- the ground around the field, and the pit's walls
		end
		if y < SurfaceMap.TOP then return false end
		return not isBlocked(x, z)
	end
	local ring = SurfaceMap.RING
	local function within(c: Vector3): boolean
		return c.X >= -ring and c.X < S + ring and c.Z >= -ring and c.Z < S + ring and c.Y >= SurfaceMap.TOP
	end
	return { isAir = isAir, blocked = isBlocked, within = within }
end

-- a guard stands in this cell (air, with something solid under it)
function SurfaceMap.stands(isAir: IsAir, x: number, y: number, z: number): boolean
	return isAir(x, y, z) and not isAir(x, y + 1, z)
end

-- the cell a point on the floor belongs to (the cell just above it)
function SurfaceMap.cellAt(p: Vector3): Vector3
	local ix, iy, iz = Grid.fromWorld(p + Vector3.new(0, 1, 0))
	return Vector3.new(ix, iy, iz)
end

-- how far it can run straight on level ground from `from` (a point on the floor) in the flat direction `dir`
-- (a unit vector), at most maxLen studs: it stops before a cell it cannot stand in, at the same height
function SurfaceMap.room(isAir: IsAir, from: Vector3, dir: Vector3, maxLen: number): number
	local start = SurfaceMap.cellAt(from)
	local step = 0.5
	local d = step
	while d <= maxLen do
		local c = SurfaceMap.cellAt(from + dir * d)
		if c.Y ~= start.Y or not SurfaceMap.stands(isAir, c.X, c.Y, c.Z) then return d - step end
		d += step
	end
	return maxLen
end

return SurfaceMap
