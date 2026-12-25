--!strict
-- Moves a nest guard through the dig field along a CellPath, on the server. The guard is a model whose
-- PrimaryPart is its only anchored part (the rest is welded to it); only that part is moved, and clients smooth it
-- (client/GuardView). Walking at the speed it is given, falling at Config.GUARD.fallSpeed, a step up is a little hop.
-- It gets a new path often (every Config.BADGER.repath in a chase). Each one starts at the cell it is in, so if it is
-- already on its way along the path's first stretch it keeps going instead of walking back to that cell's center.
-- It moves only along cell-center lines (turns go through the corner cell, a step is up then over, a fall is out
-- over the hole then straight down), so it never cuts through a block.
-- A flying guard (fly = true) follows CellPath.fly: up and down at the same speed as sideways, no falling.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local CellPath = require(script.Parent.CellPath)

local B = Config.BLOCK
local UP = Vector3.new(0, 1, 0)

export type Walker = {
	root: BasePart,
	height: number, -- the root's center above the floor
	isAir: CellPath.IsAir,
	fly: boolean, -- flies through the air instead of walking
	pos: Vector3, -- the point on the floor of the cell it is in (flying: height is above this point too)
	facing: Vector3,
	path: { Vector3 }, -- points on the floor (world), walked in order
	i: number, -- the next point
}

local Walker = {}

local function floorOf(c: Vector3): Vector3
	return Grid.toWorld(c.X, c.Y, c.Z) - Vector3.new(0, B / 2, 0)
end

local function place(w: Walker)
	local at = w.pos + UP * w.height
	w.root.CFrame = CFrame.lookAt(at, at + w.facing)
end

function Walker.new(model: Model, height: number, isAir: CellPath.IsAir, fly: boolean?): Walker
	local root = model.PrimaryPart :: BasePart
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return {
		root = root,
		height = height,
		isAir = isAir,
		fly = fly == true,
		pos = root.Position - UP * height,
		facing = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1),
		path = {},
		i = 1,
	}
end

-- the cell it is in
function Walker.cell(w: Walker): Vector3
	local ix, iy, iz = Grid.fromWorld(w.pos + UP)
	return Vector3.new(ix, iy, iz)
end

local EPS = 0.05

-- p lies on the straight stretch from a to b
local function onStretch(p: Vector3, a: Vector3, b: Vector3): boolean
	local ab, ap = b - a, p - a
	local len2 = ab.X * ab.X + ab.Y * ab.Y + ab.Z * ab.Z
	if len2 < 1e-6 then return ap.Magnitude < EPS end
	local t = (ap.X * ab.X + ap.Y * ab.Y + ap.Z * ab.Z) / len2
	if t < -1e-3 or t > 1 + 1e-3 then return false end
	return (a + ab * t - p).Magnitude < EPS
end

-- a new path from where it is now toward a cell; true if it can get all the way there
function Walker.path(w: Walker, to: Vector3, within: ((Vector3) -> boolean)?): boolean
	local here = Walker.cell(w)
	local cells: { Vector3 }, reached: boolean
	if w.fly then
		cells, reached = CellPath.fly(w.isAir, here, to, within)
	else
		cells, reached = CellPath.find(w.isAir, here, to, within)
	end
	local points: { Vector3 } = {}
	for _, c in cells do table.insert(points, floorOf(c)) end
	w.path, w.i = points, 1
	-- already on one of the first stretches (between two cell centers, or halfway up a step): go on from there.
	-- Three: in the air above a step, the path starts down at the step's foot, then up, then over
	for j = 1, math.min(3, #points - 1) do
		if onStretch(w.pos, points[j], points[j + 1]) then
			w.i = j + 1
			return reached
		end
	end
	-- just walked out over a hole (the path starts where it will land): out to the middle first, then straight down
	local first = cells[1]
	if not w.fly and first and not CellPath.stands(w.isAir, here.X, here.Y, here.Z) and first.X == here.X and first.Z == here.Z and first.Y > here.Y then
		table.insert(points, 1, Vector3.new(points[1].X, w.pos.Y, points[1].Z))
	end
	return reached
end

-- at the end of its path
function Walker.done(w: Walker): boolean
	return w.i > #w.path
end

-- turn toward a point without moving (the ❗ moment)
function Walker.face(w: Walker, at: Vector3)
	local d = (at - w.pos) * Vector3.new(1, 0, 1)
	if d.Magnitude > 0.1 then w.facing = d.Unit end
	place(w)
end

-- move along the path for dt seconds
function Walker.step(w: Walker, dt: number, speed: number)
	local left = dt
	while left > 0 and w.i <= #w.path do
		local goal = w.path[w.i]
		local d = goal - w.pos
		local flat = d * Vector3.new(1, 0, 1)
		local len = d.Magnitude
		local v = if not w.fly and d.Y < -0.1 and flat.Magnitude < 0.1 then Config.GUARD.fallSpeed else speed
		if flat.Magnitude > 0.1 then w.facing = flat.Unit end
		if len <= v * left then
			w.pos = goal
			left -= len / v
			w.i += 1
		else
			w.pos += d.Unit * v * left
			left = 0
		end
	end
	place(w)
end

-- run straight through these points (on the floor, world), not along cell centers: a charge, or a straight run on open
-- ground the caller checked is clear
function Walker.follow(w: Walker, points: { Vector3 })
	w.path, w.i = points, 1
end

-- fall into the hole under it (a trap it could not see): out to the middle of the cell, then straight down
function Walker.drop(w: Walker)
	local here = Walker.cell(w)
	local landed = CellPath.land(w.isAir, here + Vector3.new(0, 1, 0)) or here
	local bottom = floorOf(landed)
	w.path, w.i = { Vector3.new(bottom.X, w.pos.Y, bottom.Z), bottom }, 1
end

-- put it somewhere at once (back home after a field reset)
function Walker.snap(w: Walker, cf: CFrame)
	w.root.CFrame = cf
	w.pos = cf.Position - UP * w.height
	w.path, w.i = {}, 1
end

return Walker
