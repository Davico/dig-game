--!strict
-- Where one ladder tap puts ladders: up to Config.LADDER_STACK, straight up from the first cell, through empty cells
-- in reach. Pure: the server decides with it (checking every cell) and the client's ghost shows the same cells.
-- tests/ladder_plan.spec.luau runs it in the Luau CLI.

local LadderPlan = {}

-- the cells, bottom first. ok(cell): this cell may take a ladder (in the field, air, no ladder yet, in reach,
-- no egg or bell). It stops at the first cell that may not: a ladder never skips a cell.
function LadderPlan.cells(first: Vector3, ok: (Vector3) -> boolean, max: number): { Vector3 }
	local out: { Vector3 } = {}
	local c = first
	while #out < max and ok(c) do
		table.insert(out, c)
		c = Vector3.new(c.X, c.Y - 1, c.Z) -- iy grows downward: up is y - 1
	end
	return out
end

-- a key for a set of cells
function LadderPlan.key(c: Vector3): string
	return `{c.X},{c.Y},{c.Z}`
end

return LadderPlan
