--!strict
-- When a nest guard chases, how fast, when it catches you and when it gives up. Pure: numbers come in as cfg
-- (Config.BADGER), so tests/chase_rules.spec.luau runs it in the Luau CLI.
export type Cfg = {
	sleepMin: number, sleepMax: number, restAfterEscape: number, restAfterCatch: number,
	speedStart: number, speedGain: number, speedMax: number, firstEggSpeed: number,
	chaseTime: number, leash: number, giveUpAbove: number, aboveHold: number,
	catchRange: number, catchHeight: number, catchBelow: number,
}

-- what the guard knows each frame of a chase
export type Situation = {
	gone: boolean, -- left, died, new character, or no egg any more
	elapsed: number, -- seconds since it started running (after the head start)
	far: number, -- the player's distance from the nest, in cells
	above: number, -- how many blocks the player is above the guard (negative: below)
	reached: boolean, -- CellPath can walk all the way to the player's cell
	aboveFor: number, -- seconds the player has been out of reach above (see ChaseRules.outOfReach)
}

export type Mover = { player: any, carrying: boolean, chasable: boolean, dist: number }

local ChaseRules = {}

export type Rest = "escaped" | "caught"

-- what kind of rest a chase that stopped for this reason earns (nil: just a normal nap, e.g. the player left)
function ChaseRules.restKind(why: string): Rest?
	if why == "time" or why == "far" or why == "above" then return "escaped" end
	if why == "caught" then return "caught" end
	return nil
end

-- how long it sleeps before it wakes up again (r: a random number 0..1). After an escape it sleeps long:
-- tension, then relief, and a calm moment. After a catch a bit shorter, so the next try comes sooner.
function ChaseRules.sleepFor(cfg: Cfg, after: Rest?, r: number): number
	if after == "escaped" then return cfg.restAfterEscape end
	if after == "caught" then return cfg.restAfterCatch end
	return cfg.sleepMin + r * (cfg.sleepMax - cfg.sleepMin)
end

-- starts a little slower than someone carrying an egg and slowly gets a little faster.
-- On the very first egg (nothing hatched yet) it never gets faster than firstEggSpeed, so a beginner gets away.
function ChaseRules.speed(cfg: Cfg, t: number, firstEgg: boolean): number
	local max = if firstEgg then math.min(cfg.firstEggSpeed, cfg.speedMax) else cfg.speedMax
	return math.min(cfg.speedStart + cfg.speedGain * math.max(t, 0), max)
end

-- distance in cells (the larger of the three steps): the leash around the nest
function ChaseRules.cells(a: Vector3, b: Vector3): number
	return math.max(math.abs(a.X - b.X), math.abs(a.Y - b.Y), math.abs(a.Z - b.Z))
end

-- up high where it cannot walk (a ladder): stairs it can walk up do not count, however high
function ChaseRules.outOfReach(cfg: Cfg, above: number, reached: boolean): boolean
	return above >= cfg.giveUpAbove and not reached
end

-- a reason to stop chasing, or nil to keep going
function ChaseRules.giveUp(cfg: Cfg, s: Situation): string?
	if s.gone then return "gone" end
	if s.elapsed >= cfg.chaseTime then return "time" end
	if s.far > cfg.leash then return "far" end
	if ChaseRules.outOfReach(cfg, s.above, s.reached) and s.aboveFor >= cfg.aboveHold then return "above" end
	return nil
end

-- the guard touches the player: close sideways, and the player's feet not above its back (or far below it)
function ChaseRules.caught(cfg: Cfg, guardFloor: Vector3, targetFeet: Vector3): boolean
	local dx, dz = targetFeet.X - guardFloor.X, targetFeet.Z - guardFloor.Z
	local dy = targetFeet.Y - guardFloor.Y
	return math.sqrt(dx * dx + dz * dz) <= cfg.catchRange and dy <= cfg.catchHeight and dy >= -cfg.catchBelow
end

-- of the players who moved while it looked: the nearest egg carrier it may chase, and everyone else to push out
function ChaseRules.pick(movers: { Mover }): (Mover?, { Mover })
	local target: Mover? = nil
	for _, m in movers do
		if m.carrying and m.chasable and (not target or m.dist < (target :: Mover).dist) then target = m end
	end
	local push: { Mover } = {}
	for _, m in movers do
		if m ~= target then table.insert(push, m) end
	end
	return target, push
end

return ChaseRules
