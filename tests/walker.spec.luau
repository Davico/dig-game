-- source: src/server/Guard/Walker.luau
-- with: src/server/Guard/CellPath.luau
-- with: src/server/Guard/ChaseRules.luau
-- with: src/shared/Grid.luau
-- with: src/shared/Config.luau
-- The real Walker with a new path every Config.BADGER.repath seconds (as in a chase): it keeps its speed, never steps
-- back to a cell center it already passed, and never cuts through a block on a turn, a step or a fall.
-- Then the badger chase again, walked by the Walker: a straight run is tense, a ladder close to the nest saves you.
local Config = loadWith("src/shared/Config.luau", configEnv())
local Grid = loadWith("src/shared/Grid.luau", { script = { Parent = { Config = Config } }, require = function(x) return x end, Vector3 = Vector3 })
local CellPath = loadWith("src/server/Guard/CellPath.luau", { Vector3 = Vector3 })
local R = loadWith("src/server/Guard/ChaseRules.luau", { Vector3 = Vector3 })
local CFrame = {
	lookAt = function(at, target)
		local d = target - at
		return { Position = at, LookVector = if d.Magnitude > 0 then d.Unit else v3(0, 0, -1) }
	end,
}
local W = load({
	game = { GetService = function() return { Shared = { Config = Config, Grid = Grid } } end },
	script = { Parent = { CellPath = CellPath } },
	require = function(x) return x end,
	Vector3 = Vector3,
	CFrame = CFrame,
})

local B = Config.BLOCK
local HEIGHT = 1.5
local cfg = Config.BADGER
local CARRY = Config.CARRY_SPEED

local function world(): ((number, number, number) -> boolean, (number, number, number) -> ())
	local air: { [string]: boolean } = {}
	return function(x, y, z) return air[`{x},{y},{z}`] == true end, function(x, y, z) air[`{x},{y},{z}`] = true end
end
local function floorOf(c): any return Grid.toWorld(c.X, c.Y, c.Z) - v3(0, B / 2, 0) end
local function cellOf(p): any
	local ix, iy, iz = Grid.fromWorld(p + v3(0, 1, 0))
	return v3(ix, iy, iz)
end
local function guardAt(isAir, pos, fly: boolean?): any
	local h = if fly then B / 2 else HEIGHT
	local at = pos + v3(0, h, 0)
	return W.new({ PrimaryPart = { CFrame = CFrame.lookAt(at, at + v3(1, 0, 0)), Position = at } }, h, isAir, fly)
end

-- walk from one cell to another with a new path every repath seconds. Returns the time it took and the most it
-- ever moved away from the goal in one frame (counted along the tunnel: up/down + sideways)
local function walk(isAir, from, goal, speed: number, fly: boolean?): (number, number)
	local w = guardAt(isAir, floorOf(from), fly)
	local target = floorOf(goal)
	local function left(p): number return math.abs(p.X - target.X) + math.abs(p.Y - target.Y) + math.abs(p.Z - target.Z) end
	local dt, t, nextPath = 1 / 60, 0, 0
	local last, back = left(w.pos), 0
	while t < 30 do
		if t >= nextPath then
			W.path(w, goal)
			nextPath = t + cfg.repath
		end
		W.step(w, dt, speed)
		t += dt
		local now = left(w.pos)
		back = math.max(back, now - last)
		last = now
		local ix, iy, iz = Grid.fromWorld(w.pos + v3(0, 0.5, 0))
		if not isAir(ix, iy, iz) then error(`went into a block at {w.pos}`) end
		if now < 1e-6 then return t, back end
	end
	error(`never got there: {math.floor(last)} studs left after {t} s`)
end

-- at least 90% of the speed it is given (falling at Config.GUARD.fallSpeed), never a step back
local function check(t: number, back: number, studs: number, fall: number, speed: number)
	local ideal = studs / speed + fall / Config.GUARD.fallSpeed
	print(`    {math.floor(ideal / t * 100)}% of the speed, the most back {back}`)
	if t > ideal / 0.9 then error(`took {t} s, at full speed {ideal} s`) end
	if back > 1e-6 then error(`moved back {back} studs`) end
end

case("straight tunnel: full speed, never back", function()
	local isAir, carve = world()
	for x = 2, 14 do carve(x, 5, 4) end
	local t, back = walk(isAir, v3(2, 5, 4), v3(14, 5, 4), 12)
	check(t, back, 12 * B, 0, 12)
end)
case("L turn: through the corner cell, not across it", function()
	local isAir, carve = world()
	for x = 2, 8 do carve(x, 5, 4) end
	for z = 5, 10 do carve(8, 5, z) end
	local t, back = walk(isAir, v3(2, 5, 4), v3(8, 5, 10), 12)
	check(t, back, 12 * B, 0, 12)
end)
case("a step up one block: up first, then onto it", function()
	local isAir, carve = world()
	for x = 2, 5 do carve(x, 5, 4) end
	carve(5, 4, 4) -- room above the head before the step
	for x = 6, 9 do carve(x, 4, 4) end -- on top of the solid (6, 5, 4)
	local t, back = walk(isAir, v3(2, 5, 4), v3(9, 4, 4), 12)
	check(t, back, 7 * B + B, 0, 12)
end)
case("a fall: out over the hole, then straight down", function()
	local isAir, carve = world()
	for x = 2, 5 do carve(x, 5, 4) end
	carve(6, 5, 4); carve(6, 6, 4); carve(6, 7, 4) -- the hole, two blocks deep
	for x = 7, 9 do carve(x, 7, 4) end
	local t, back = walk(isAir, v3(2, 5, 4), v3(9, 7, 4), 12)
	check(t, back, 7 * B, 2 * B, 12)
end)

-- flying (Echo): the same rules: full speed, never back, never into a block, with a new path every repath
case("fly: straight tunnel", function()
	local isAir, carve = world()
	for x = 2, 14 do carve(x, 22, 4) end
	local t, back = walk(isAir, v3(2, 22, 4), v3(14, 22, 4), 9, true)
	check(t, back, 12 * B, 0, 9)
end)
case("fly: L turn through the corner cell", function()
	local isAir, carve = world()
	for x = 2, 8 do carve(x, 22, 4) end
	for z = 5, 10 do carve(8, 22, z) end
	local t, back = walk(isAir, v3(2, 22, 4), v3(8, 22, 10), 9, true)
	check(t, back, 12 * B, 0, 9)
end)
case("fly: straight up a shaft at the same speed (no falling, no climbing rules)", function()
	local isAir, carve = world()
	for y = 16, 26 do carve(5, y, 5) end
	local t, back = walk(isAir, v3(5, 26, 5), v3(5, 16, 5), 9, true)
	check(t, back, 10 * B, 0, 9)
end)
case("fly: down a shaft at its own speed, not the fall speed", function()
	local isAir, carve = world()
	for y = 16, 26 do carve(5, y, 5) end
	local t, back = walk(isAir, v3(5, 16, 5), v3(5, 26, 5), 9, true)
	check(t, back, 10 * B, 0, 9)
	if t < 10 * B / 9 * 0.99 then error(`fell: {t} s`) end
end)
case("fly: a 3D staircase (up, over, up, over)", function()
	local isAir, carve = world()
	local x, y = 2, 26
	carve(x, y, 4)
	for _ = 1, 4 do
		y -= 1; carve(x, y, 4)
		x += 1; carve(x, y, 4)
	end
	local t, back = walk(isAir, v3(2, 26, 4), v3(x, y, 4), 9, true)
	check(t, back, 8 * B, 0, 9)
end)

-- the chase, walked by the Walker: a nest (3x3 cells, 2 high) with a long straight tunnel, the badger in its corner,
-- the player running from the nest center. ladderAt: a ladder shaft this many cells from the nest; climb: studs/s
local N = v3(3, 6, 12)
local function chaseRun(o: { ladderAt: number?, climb: number?, firstEgg: boolean? }): (string, number)
	local isAir, carve = world()
	for x = N.X - 1, N.X + 1 do
		for z = N.Z - 1, N.Z + 1 do carve(x, N.Y, z); carve(x, N.Y - 1, z) end
	end
	for x = N.X + 2, N.X + 24 do carve(x, N.Y, N.Z); carve(x, N.Y - 1, N.Z) end
	local ladderX: number? = nil
	if o.ladderAt then
		for y = N.Y - 6, N.Y - 2 do carve(N.X + o.ladderAt, y, N.Z) end
		ladderX = floorOf(v3(N.X + o.ladderAt, N.Y, N.Z)).X
	end
	local w = guardAt(isAir, floorOf(N) + v3(3.6, 0, 3.6)) -- its corner, as in Nests
	local feet = floorOf(N)
	local function within(c): boolean return R.cells(c, N) <= cfg.leash end
	local dt, t, nextPath, aboveFor, reached = 1 / 60, 0, 0, 0, true
	local function gap(): number
		local d = (feet - w.pos) * v3(1, 0, 1)
		return d.Magnitude
	end
	while t < 60 do
		t += dt
		if ladderX and feet.X >= ladderX then
			feet = v3(ladderX, feet.Y + (o.climb or CARRY) * dt, feet.Z)
		else
			feet += v3(CARRY * dt, 0, 0)
		end
		if t >= cfg.headStart then
			local ct = t - cfg.headStart
			local cell = cellOf(feet)
			if ct >= nextPath then
				reached = W.path(w, cell, within)
				nextPath = ct + cfg.repath
			end
			local above = W.cell(w).Y - cell.Y
			aboveFor = if R.outOfReach(cfg, above, reached) then aboveFor + dt else 0
			local why = R.giveUp(cfg, { gone = false, elapsed = ct, far = R.cells(cell, N), above = above, reached = reached, aboveFor = aboveFor })
			if why then return why, gap() end
			W.step(w, dt, R.speed(cfg, ct, o.firstEgg == true))
			if R.caught(cfg, w.pos, feet) then return "caught", gap() end
		end
	end
	return "never", gap()
end

case("chase through the Walker: a straight run is tense (caught, or closer than 8 studs at the leash)", function()
	local why, g = chaseRun({})
	print(`    straight run: {why}, gap {math.floor(g * 10) / 10} studs`)
	if why ~= "caught" and not (why == "far" and g < 8) then error(`{why} with a gap of {g}`) end
end)
case("chase through the Walker: a ladder 3 cells from the nest always saves you", function()
	for _, k in { 0.5, 0.7, 1 } do
		local why = chaseRun({ ladderAt = 3, climb = CARRY * k })
		eq(why, "above", `climbing at {k} x carry speed`)
	end
end)
case("chase through the Walker: a beginner (first egg) gets away", function()
	local why = chaseRun({ firstEgg = true })
	if why == "caught" then error("caught on the first egg") end
end)
finish()
