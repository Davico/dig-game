--!strict
-- The "chase home" probe's rules: how fast the badger runs, when it charges, what a touch does, where it pops out of
-- the ground. Pure: numbers come in as cfg (Config.CHASE_HOME), so tests/home_chase.spec.luau runs these same rules
-- in its simulation and the server (Guard/HomeChase) plays them for real.
export type Cfg = {
	tunnel: number, surface: number, firstEggScale: number, tierSpeed: { [string]: number },
	windup: number, chargeSpeed: number, overshoot: number, chargeDist: number, chargeMin: number, chargeMax: number,
	charges: number, missDizzy: number, trapDizzy: number,
	stumble: number, touchPause: number, protect: number, popBehind: number,
}

-- one chase: touches so far, charges used, until when touches do not count
export type State = { touches: number, charges: number, protectUntil: number }

local HomeChaseRules = {}

function HomeChaseRules.new(): State
	return { touches = 0, charges = 0, protectUntil = -math.huge }
end

-- studs/s on this ground ("tunnel" or "surface"). tier: the egg's rarity floor (nil = common).
-- Always a little slower than someone carrying an egg: only a charge, or standing still, gets you touched.
function HomeChaseRules.speed(cfg: Cfg, ground: string, tier: string?, firstEgg: boolean): number
	local base = if ground == "surface" then cfg.surface else cfg.tunnel
	local k = cfg.tierSpeed[tier or "common"] or 1
	if firstEgg then k *= cfg.firstEggScale end
	return base * k
end

-- may it start a charge now? gap: studs to the player; both of them stand on the surface
function HomeChaseRules.chargeReady(cfg: Cfg, st: State, gap: number, onSurface: boolean, firstEgg: boolean): boolean
	if firstEgg or not onSurface then return false end
	if st.touches > 0 or st.charges >= cfg.charges then return false end
	return gap >= cfg.chargeMin and gap <= cfg.chargeMax
end

-- how long the charge line is: through the player and overshoot past them, at most chargeDist and only as far as the
-- ground lets it (room: studs of level ground ahead, never onto a plot). nil: it would stop before the player
function HomeChaseRules.chargeLength(cfg: Cfg, gap: number, room: number): number?
	local len = math.min(gap + cfg.overshoot, cfg.chargeDist, room)
	if len < gap + 2 then return nil end
	return len
end

-- it touched the player: "stumble" (the first time: the egg stays), "lost" (the second: the egg goes back) or nil
-- (protected right after a stumble). Changes st.
function HomeChaseRules.touch(cfg: Cfg, st: State, now: number): string?
	if now < st.protectUntil then return nil end
	st.touches += 1
	if st.touches >= 2 then return "lost" end
	st.protectUntil = now + cfg.protect
	return "stumble"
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

return HomeChaseRules
