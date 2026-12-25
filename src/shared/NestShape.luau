--!strict
-- The size of a nest chamber depends on its kind (Config.NEST_SHAPES): which cells it carves (reserved: they stay
-- air on every reset) and who counts as inside. Pure: tests/nest_shape.spec.luau runs it in the Luau CLI.
local Config = require(script.Parent.Config)

export type Def = { kind: string, ix: number, iy: number, iz: number }
export type Box = { x0: number, x1: number, y0: number, y1: number, z0: number, z1: number }

local NestShape = {}
local B = Config.BLOCK
local MARGIN = 1.5 -- studs past the walls that still count as inside (a tunnel behind a full wall never does)

function NestShape.of(kind: string): Config.NestShape
	return Config.NEST_SHAPES[kind] or { half = 1, height = 2 }
end

-- the chamber's cells, inclusive (iy is the floor cell; the chamber goes up from there)
function NestShape.box(d: Def): Box
	local s = NestShape.of(d.kind)
	return { x0 = d.ix - s.half, x1 = d.ix + s.half, y0 = d.iy - s.height + 1, y1 = d.iy, z0 = d.iz - s.half, z1 = d.iz + s.half }
end

function NestShape.cells(d: Def): { Vector3 }
	local b = NestShape.box(d)
	local list = {}
	for y = b.y0, b.y1 do
		for z = b.z0, b.z1 do
			for x = b.x0, b.x1 do table.insert(list, Vector3.new(x, y, z)) end
		end
	end
	return list
end

-- a point (a player's root) is in the chamber, or just at its walls. center: the floor cell's center; floorY: its floor
function NestShape.inside(d: Def, center: Vector3, floorY: number, pos: Vector3): boolean
	local s = NestShape.of(d.kind)
	local side = B * (s.half + 0.5) + MARGIN
	local dx, dz = pos.X - center.X, pos.Z - center.Z
	return math.abs(dx) < side and math.abs(dz) < side and pos.Y > floorY - 2 and pos.Y < floorY + B * s.height + 2
end

-- Echo's bells stand in three corners of its chamber, on the floor (the fourth corner is its crystal bed)
local BELL_CORNERS = { { -2, -2 }, { 2, -2 }, { -2, 2 } }
function NestShape.bells(d: Def): { Vector3 }
	local list = {}
	if d.kind == "echo" then
		for _, c in BELL_CORNERS do table.insert(list, Vector3.new(d.ix + c[1], d.iy, d.iz + c[2])) end
	end
	return list
end

-- cells where a ladder may never go: where the egg stands, and the bells
function NestShape.noLadder(d: Def): { Vector3 }
	local list = NestShape.bells(d)
	table.insert(list, Vector3.new(d.ix, d.iy, d.iz))
	return list
end

-- the smallest number of solid cells between two chambers (0: they touch or overlap)
function NestShape.gap(a: Box, b: Box): number
	local function axis(a0: number, a1: number, b0: number, b1: number): number
		return math.max(0, b0 - a1 - 1, a0 - b1 - 1)
	end
	return math.max(axis(a.x0, a.x1, b.x0, b.x1), axis(a.y0, a.y1, b.y0, b.y1), axis(a.z0, a.z1, b.z0, b.z1))
end

-- seen from above, the two chambers share at least one column
function NestShape.stacked(a: Box, b: Box): boolean
	return a.x0 <= b.x1 and b.x0 <= a.x1 and a.z0 <= b.z1 and b.z0 <= a.z1
end

return NestShape
