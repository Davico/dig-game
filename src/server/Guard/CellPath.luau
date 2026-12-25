--!strict
-- Where a nest guard can walk in the dig field, cell by cell. Pure: tests/cell_path.spec.luau runs it in the Luau CLI.
-- iy grows downward (y + 1 is the cell below). A guard stands in an air cell with something solid under it.
-- Moves from a cell it stands in:
--   walk to a side cell (4 sides); with no floor there it falls straight down until it lands (never sideways in the air)
--   step up one block onto a solid side cell, if there is room above its head
-- So it never climbs a ladder (a ladder cell is air, not a floor) and never two blocks: it never digs either.
-- A flying guard (CellPath.fly) moves from any air cell to any of its 6 air neighbors: up, down and sideways.
export type IsAir = (x: number, y: number, z: number) -> boolean

local CellPath = {}

local SIDES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local MAX_FALL = 64
CellPath.MAX_NODES = 6000

local function key(x: number, y: number, z: number): number
	return ((y + 256) * 1024 + (z + 512)) * 1024 + (x + 512)
end

function CellPath.stands(isAir: IsAir, x: number, y: number, z: number): boolean
	return isAir(x, y, z) and not isAir(x, y + 1, z)
end

-- where something in this cell ends up: it falls until it stands. nil: the cell is solid (or there is no bottom)
function CellPath.land(isAir: IsAir, c: Vector3): Vector3?
	if not isAir(c.X, c.Y, c.Z) then return nil end
	local y = c.Y
	for _ = 1, MAX_FALL do
		if not isAir(c.X, y + 1, c.Z) then return Vector3.new(c.X, y, c.Z) end
		y += 1
	end
	return nil
end

type Edge = { to: Vector3, via: Vector3? }

local function moves(isAir: IsAir, c: Vector3): { Edge }
	local list: { Edge } = {}
	local x, y, z = c.X, c.Y, c.Z
	for _, s in SIDES do
		local sx, sz = x + s[1], z + s[2]
		if isAir(sx, y, sz) then
			if CellPath.stands(isAir, sx, y, sz) then
				table.insert(list, { to = Vector3.new(sx, y, sz) })
			else
				-- over a hole: walk out, then fall straight down
				local landed = CellPath.land(isAir, Vector3.new(sx, y, sz))
				if landed then table.insert(list, { to = landed, via = Vector3.new(sx, y, sz) }) end
			end
		elseif isAir(x, y - 1, z) and isAir(sx, y - 1, sz) then
			-- a step of one block: up first (room above the head), then onto it
			table.insert(list, { to = Vector3.new(sx, y - 1, sz), via = Vector3.new(x, y - 1, z) })
		end
	end
	return list
end

-- closer to the goal: first sideways, then up or down
local function score(c: Vector3, goal: Vector3): (number, number)
	return (c.X - goal.X) ^ 2 + (c.Z - goal.Z) ^ 2, math.abs(c.Y - goal.Y)
end

-- the cells to walk through from `from` toward `goal` (the first one is where the guard is now, after a fall),
-- and whether it gets all the way to the goal cell. When it cannot (up a ladder, behind a wall), the path ends at
-- the cell it can reach nearest to the goal, e.g. under the ladder. within(cell) = false: never go there (the leash).
function CellPath.find(isAir: IsAir, from: Vector3, goal: Vector3, within: ((Vector3) -> boolean)?, maxNodes: number?): ({ Vector3 }, boolean)
	local start = CellPath.land(isAir, from)
	if not start then return { from }, false end
	local first = start :: Vector3
	local cap = maxNodes or CellPath.MAX_NODES
	local parent: { [number]: Vector3 } = {}
	local via: { [number]: Vector3 } = {}
	local seen: { [number]: boolean } = { [key(first.X, first.Y, first.Z)] = true }
	local queue: { Vector3 } = { first }
	local head = 1
	local best = first
	local bestH, bestV = score(first, goal)
	local reached = first == goal
	while head <= #queue and not reached and #queue < cap do
		local c = queue[head]
		head += 1
		for _, e in moves(isAir, c) do
			local t = e.to
			local k = key(t.X, t.Y, t.Z)
			if not seen[k] and (not within or within(t)) then
				seen[k] = true
				parent[k] = c
				if e.via then via[k] = e.via end
				table.insert(queue, t)
				local h, v = score(t, goal)
				if h < bestH or (h == bestH and v < bestV) then
					best, bestH, bestV = t, h, v
				end
				if t == goal then
					reached = true
					break
				end
			end
		end
	end
	-- walk back from the best cell, then turn it around
	local back: { Vector3 } = {}
	local c: Vector3? = best
	while c do
		local cell = c :: Vector3
		local k = key(cell.X, cell.Y, cell.Z)
		table.insert(back, cell)
		if via[k] then table.insert(back, via[k]) end
		c = parent[k]
	end
	local path: { Vector3 } = {}
	for i = #back, 1, -1 do table.insert(path, back[i]) end
	return path, reached
end

-- every cell it can walk to from `from` in at most maxSteps moves (where the badger may pop out of the ground near a
-- player: cells it can stand in and walk on from there). The first one is where `from` lands.
function CellPath.reach(isAir: IsAir, from: Vector3, maxSteps: number, within: ((Vector3) -> boolean)?): { Vector3 }
	local start = CellPath.land(isAir, from)
	if not start then return {} end
	local first = start :: Vector3
	local seen: { [number]: boolean } = { [key(first.X, first.Y, first.Z)] = true }
	local list: { Vector3 } = { first }
	local frontier: { Vector3 } = { first }
	for _ = 1, maxSteps do
		local nextFrontier: { Vector3 } = {}
		for _, c in frontier do
			for _, e in moves(isAir, c) do
				local t = e.to
				local k = key(t.X, t.Y, t.Z)
				if not seen[k] and (not within or within(t)) then
					seen[k] = true
					table.insert(list, t)
					table.insert(nextFrontier, t)
				end
			end
		end
		frontier = nextFrontier
		if #list >= CellPath.MAX_NODES then break end
	end
	return list
end

local FLY = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }

-- the cells to fly through from `from` toward `goal` (through air only, no gravity), and whether it gets all the way.
-- When it cannot (the goal is outside `within`, or behind a wall), the path ends at the reachable cell nearest to the
-- goal, e.g. at the top of the crystal layer right under a player who climbed out.
function CellPath.fly(isAir: IsAir, from: Vector3, goal: Vector3, within: ((Vector3) -> boolean)?, maxNodes: number?): ({ Vector3 }, boolean)
	if not isAir(from.X, from.Y, from.Z) then return { from }, false end
	local cap = maxNodes or CellPath.MAX_NODES
	local parent: { [number]: Vector3 } = {}
	local seen: { [number]: boolean } = { [key(from.X, from.Y, from.Z)] = true }
	local queue: { Vector3 } = { from }
	local head = 1
	local function dist(c: Vector3): number return (c.X - goal.X) ^ 2 + (c.Y - goal.Y) ^ 2 + (c.Z - goal.Z) ^ 2 end
	local best, bestD = from, dist(from)
	local reached = from == goal
	while head <= #queue and not reached and #queue < cap do
		local c = queue[head]
		head += 1
		for _, s in FLY do
			local t = Vector3.new(c.X + s[1], c.Y + s[2], c.Z + s[3])
			local k = key(t.X, t.Y, t.Z)
			if not seen[k] and isAir(t.X, t.Y, t.Z) and (not within or within(t)) then
				seen[k] = true
				parent[k] = c
				table.insert(queue, t)
				local d = dist(t)
				if d < bestD then best, bestD = t, d end
				if t == goal then
					reached = true
					break
				end
			end
		end
	end
	local back: { Vector3 } = {}
	local c: Vector3? = best
	while c do
		local cell = c :: Vector3
		table.insert(back, cell)
		c = parent[key(cell.X, cell.Y, cell.Z)]
	end
	local path: { Vector3 } = {}
	for i = #back, 1, -1 do table.insert(path, back[i]) end
	return path, reached
end

return CellPath
