--!strict
-- The TRAP button in the "chase home" probe: one press digs the floor block you just ran over (never the one under your
-- feet, so you do not fall in yourself), and the badger falls into it. Shared by the server (which picks the block) and
-- the client (which greys the button where nothing can be dug). Pure: tests/trap_rules.spec.luau runs it.
local Config = require(script.Parent.Config)
local Grid = require(script.Parent.Grid)

local TrapRules = {}
TrapRules.CLEAR = 1.2 -- studs between your feet and the block's edge (sideways), so you never stand over it

-- grass or dirt in the field: the only blocks a trap is made of
function TrapRules.usable(ix: number, iy: number, iz: number): boolean
	if not Grid.inField(ix, iy, iz) then return false end
	local name = Grid.layerAt(iy).name
	return name == "Grass" or name == "Dirt"
end

-- the block under a point on the floor (your feet)
function TrapRules.floorCell(feet: Vector3): Vector3
	local ix, iy, iz = Grid.fromWorld(feet - Vector3.new(0, 1, 0))
	return Vector3.new(ix, iy, iz)
end

-- the button works here: you stand on grass or dirt in the field
function TrapRules.canTrapAt(feet: Vector3): boolean
	local c = TrapRules.floorCell(feet)
	return TrapRules.usable(c.X, c.Y, c.Z)
end

-- your feet are over this block, or too close to its edge
local function under(c: Vector3, feet: Vector3): boolean
	local center = Grid.toWorld(c.X, c.Y, c.Z)
	local h = Config.BLOCK / 2 + TrapRules.CLEAR
	return math.abs(feet.X - center.X) < h and math.abs(feet.Z - center.Z) < h
end

-- which block to dig: the newest floor block on your trail (floor cells you walked over, oldest first) that is grass or
-- dirt, still a floor (isFloor: solid with air above it) and not under your feet. nil: none
function TrapRules.pick(trail: { Vector3 }, feet: Vector3, isFloor: (x: number, y: number, z: number) -> boolean): Vector3?
	for i = #trail, 1, -1 do
		local c = trail[i]
		if TrapRules.usable(c.X, c.Y, c.Z) and not under(c, feet) and isFloor(c.X, c.Y, c.Z) then return c end
	end
	return nil
end

-- what the button shows: 0 = ready, up to 1 = just used (the share of the recharge left)
function TrapRules.charging(readyAt: number, cooldown: number, now: number): number
	if cooldown <= 0 or now >= readyAt then return 0 end
	return math.clamp((readyAt - now) / cooldown, 0, 1)
end

return TrapRules
