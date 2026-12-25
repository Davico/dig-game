--!strict
-- Moves a nest guard through the dig field along a CellPath, on the server. The guard is a model whose
-- PrimaryPart is its only anchored part (the rest is welded to it); only that part is moved, and clients smooth it
-- (client/GuardView). Walking at the speed it is given, falling at Config.GUARD.fallSpeed, a step up is a little hop.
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
	pos: Vector3, -- the point on the floor under it
	facing: Vector3,
	path: { Vector3 },
	i: number,
}

local Walker = {}

local function floorOf(c: Vector3): Vector3
	return Grid.toWorld(c.X, c.Y, c.Z) - Vector3.new(0, B / 2, 0)
end

local function place(w: Walker)
	local at = w.pos + UP * w.height
	w.root.CFrame = CFrame.lookAt(at, at + w.facing)
end

function Walker.new(model: Model, height: number, isAir: CellPath.IsAir): Walker
	local root = model.PrimaryPart :: BasePart
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	return {
		root = root,
		height = height,
		isAir = isAir,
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

-- a new path from where it is now toward a cell; true if it can get all the way there
function Walker.path(w: Walker, to: Vector3, within: ((Vector3) -> boolean)?): boolean
	local path, reached = CellPath.find(w.isAir, Walker.cell(w), to, within)
	w.path, w.i = path, 1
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
		local goal = floorOf(w.path[w.i])
		local d = goal - w.pos
		local flat = d * Vector3.new(1, 0, 1)
		local len = d.Magnitude
		local v = if d.Y < -0.1 and flat.Magnitude < 0.1 then Config.GUARD.fallSpeed else speed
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

-- put it somewhere at once (back home after a field reset)
function Walker.snap(w: Walker, cf: CFrame)
	w.root.CFrame = cf
	w.pos = cf.Position - UP * w.height
	w.path, w.i = {}, 1
end

return Walker
