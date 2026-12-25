--!strict
-- The "chase home" probe's rules: how hard a chase is (its level), how fast the badger runs, when it charges, what a
-- touch does, what it does after a hole or a miss, where it pops out of the ground. Pure: numbers come in as cfg
-- (Config.CHASE_HOME), so tests/home_chase.spec.luau runs these same rules in its simulation and the server
-- (Guard/HomeChase) plays them for real.
-- The levels (cfg.levels), so that running straight home never wins and every trick counts:
--   easy (the first cfg.easyEggs eggs): at most one charge, a touch only makes you stumble: the egg is never lost
--   common (🦡): one charge; a touch = the egg goes back. One trick (a hole, or stepping out of the charge) = home
--   rare (🦡🦡) / epic (🦡🦡🦡): two charges, and after a hole or a miss it burrows and pops out behind you again.
--     One trick is not enough, two are. Epic runs faster and comes back sooner.
-- A hole uses up one of its charges (it is one trick, like a dodge). After cfg.loseStreak lost eggs in a row the next
-- chase is one level easier.
export type Level = {
	speed: number, -- x tunnel/surface
	charges: number, -- at most this many charges per chase
	keepEgg: boolean, -- a touch only makes you stumble (easy)
	comeBack: boolean, -- after a hole or a miss it burrows and pops out behind you
	dizzy: number, -- seconds of ⭐ after a miss
	burrow: number, -- seconds to dig into the ground
	rumble: number, -- seconds the mound follows you before it pops out
	trapped: number, -- seconds in a hole before it climbs out or burrows
}
export type Cfg = {
	tunnel: number, surface: number,
	windup: number, chargeSpeed: number, overshoot: number, chargeDist: number, chargeMin: number, chargeMax: number,
	stumble: number, touchPause: number, protect: number, popBehind: number,
	easyEggs: number, loseStreak: number,
	levels: { [string]: Level }, levelOrder: { string },
}

-- one chase: touches so far, charges used (a hole counts as one), until when touches and charges wait
export type State = { touches: number, charges: number, protectUntil: number }

local HomeChaseRules = {}

function HomeChaseRules.new(): State
	return { touches = 0, charges = 0, protectUntil = -math.huge }
end

-- which level this chase is. tier: the egg's rarity floor ("common", "rare", "epic"; nil = common); eggsHome: eggs the
-- player brought home so far; losses: eggs lost in a row (in chases) just before this one
function HomeChaseRules.level(cfg: Cfg, tier: string?, eggsHome: number, losses: number): string
	if eggsHome < cfg.easyEggs then return "easy" end
	local order = cfg.levelOrder
	local i = table.find(order, tier or "common") or table.find(order, "common") or 1
	if losses >= cfg.loseStreak then i = math.max(1, i - 1) end
	return order[i]
end

function HomeChaseRules.def(cfg: Cfg, level: string): Level
	return cfg.levels[level] or cfg.levels.common
end

-- studs/s on this ground ("tunnel" or "surface"). Always a little slower than someone carrying an egg: only a charge,
-- or standing still, gets you touched.
function HomeChaseRules.speed(cfg: Cfg, ground: string, level: string): number
	local base = if ground == "surface" then cfg.surface else cfg.tunnel
	return base * HomeChaseRules.def(cfg, level).speed
end

-- may it start a charge now? gap: studs to the player; both of them stand on the surface. Never while the protection
-- after a touch lasts.
function HomeChaseRules.chargeReady(cfg: Cfg, level: string, st: State, gap: number, onSurface: boolean, now: number): boolean
	if not onSurface or now < st.protectUntil then return false end
	if st.charges >= HomeChaseRules.def(cfg, level).charges then return false end
	return gap >= cfg.chargeMin and gap <= cfg.chargeMax
end

-- how long the charge line is: through the player and overshoot past them, at most chargeDist and only as far as the
-- ground lets it (room: studs of level ground ahead, never onto a plot). nil: it would stop before the player
function HomeChaseRules.chargeLength(cfg: Cfg, gap: number, room: number): number?
	local len = math.min(gap + cfg.overshoot, cfg.chargeDist, room)
	if len < gap + 2 then return nil end
	return len
end

-- it touched the player: "stumble" (easy: the egg stays, then a protection), "lost" (the egg goes back) or nil
-- (protected right after a stumble). Changes st.
function HomeChaseRules.touch(cfg: Cfg, level: string, st: State, now: number): string?
	if now < st.protectUntil then return nil end
	st.touches += 1
	if not HomeChaseRules.def(cfg, level).keepEgg then return "lost" end
	st.protectUntil = now + cfg.protect
	return "stumble"
end

-- it touches the player: closer than cfg.reach sideways (the red band is 2 x reach wide), and the player's feet at
-- most `height` above / `below` under its feet (Config.BADGER.catchHeight / catchBelow)
function HomeChaseRules.touching(cfg: { reach: number }, guardFloor: Vector3, feet: Vector3, height: number, below: number): boolean
	local dx, dz = feet.X - guardFloor.X, feet.Z - guardFloor.Z
	local dy = feet.Y - guardFloor.Y
	return math.sqrt(dx * dx + dz * dz) <= cfg.reach and dy <= height and dy >= -below
end

-- it fell into a hole: the hole uses up a charge (unless it fell in during a charge, which already counted)
function HomeChaseRules.trapped(st: State, charging: boolean)
	if not charging then st.charges += 1 end
end

-- what it does after a hole or a missed charge: "burrow" (it comes back: pops out behind you) or "dizzy" (it stays
-- behind and runs after you)
function HomeChaseRules.after(cfg: Cfg, level: string): string
	return if HomeChaseRules.def(cfg, level).comeBack then "burrow" else "dizzy"
end

-- where it pops out of the ground: one of the candidate points (on the floor, places it can stand), at least
-- popBehind studs from the player and never in front of them. home: where the player is going (their plot); behind
-- means away from it. Prefers straight behind and close to popBehind. nil: no candidate is far enough behind.
function HomeChaseRules.popSpot(cfg: Cfg, candidates: { Vector3 }, player: Vector3, home: Vector3?): Vector3?
	local ahead: Vector3? = nil
	if home then
		local h = (home - player) * Vector3.new(1, 0, 1)
		if h.Magnitude > 0.5 then ahead = h.Unit end
	end
	local best: Vector3? = nil
	local bestScore = -math.huge
	for _, c in candidates do
		local d = (c - player) * Vector3.new(1, 0, 1)
		local dist = d.Magnitude
		if dist >= cfg.popBehind then
			local behind = if ahead then -(d.Unit.X * ahead.X + d.Unit.Z * ahead.Z) else 0
			if behind >= 0 then
				local score = behind - math.abs(dist - (cfg.popBehind + 2)) / 12
				if score > bestScore then best, bestScore = c, score end
			end
		end
	end
	return best
end

-- the badgers shown over a nest with its rarity: one per level above easy ("🦡🦡" for rare)
function HomeChaseRules.badgers(cfg: Cfg, tier: string?): string
	local i = table.find(cfg.levelOrder, tier or "common") or 2
	return string.rep("🦡", math.max(1, i - 1))
end

return HomeChaseRules
