--!strict
-- Echo, the blind crystal dragon: what it does next. Pure: numbers come in as cfg (Config.ECHO), so
-- tests/echo_rules.spec.luau runs it in the Luau CLI. The chase itself uses Guard/ChaseRules with the same cfg.
--   rest   hovering by its egg. Someone near the egg: warn (it heard you: it turns to you, the full bells light up),
--          then a gentle push, sideways only, to the chamber's edge. Then a rest: no new push for pushRest seconds.
--          The egg can't be taken.
--   bell   a bell rang: it flies there. sniff: it sniffs there. Only in these two can the egg be taken.
--   back   flying home after sniffing. alert: its egg is gone (❓ then ❗), then chase.
--   chase / confused / return: like the badger. nap: resting after a chase, bells do nothing.
export type Cfg = {
	warnRadius: number, warnTime: number, sniff: number, refill: number, alert: number, minLayer: number, leash: number,
	pushRest: number,
}

local EchoRules = {}

-- the egg may be taken only while it is away at a bell
function EchoRules.canTake(state: string): boolean
	return state == "bell" or state == "sniff"
end

-- a bell can make it fly there. Not while it notices a theft, nor after a chase (❓, flying home, resting): the rest
-- after a chase is a calm moment, and a bell can't skip it
function EchoRules.hearsBells(state: string): boolean
	return state ~= "nap" and state ~= "alert" and state ~= "confused" and state ~= "return"
end

-- someone this far (studs, sideways) from the egg is near it
function EchoRules.nearEgg(cfg: Cfg, distance: number): boolean
	return distance < cfg.warnRadius
end

-- just pushed (sincePush seconds ago): no new warning or push yet, the player gets a moment to step away
function EchoRules.resting(cfg: Cfg, sincePush: number): boolean
	return sincePush < cfg.pushRest
end

-- what happens to someone who has been near the egg for `nearFor` seconds while it is home
-- (sincePush: seconds since Echo last pushed them, math.huge if never)
function EchoRules.warn(cfg: Cfg, nearFor: number, sincePush: number): "none" | "warn" | "push"
	if nearFor <= 0 or EchoRules.resting(cfg, sincePush) then return "none" end
	if nearFor < cfg.warnTime then return "warn" end
	return "push"
end

EchoRules.BODY = 1.5 -- studs: a push stops this far inside the chamber's edge (the player's body still fits)

-- a gentle push: which way (sideways, away from `from`) and how far, so the player slides to the chamber's edge and
-- never past it. center: the chamber's center; edge: studs from the center to a side wall; maxDist: a shorter push
-- (a boop at a bell). Already at the edge (or outside): 0.
function EchoRules.pushPath(from: Vector3, pos: Vector3, center: Vector3, edge: number, maxDist: number?): (Vector3, number)
	local away = (pos - from) * Vector3.new(1, 0, 1)
	local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
	local stop = edge - EchoRules.BODY
	local rel = (pos - center) * Vector3.new(1, 0, 1)
	-- how far along dir until x or z reaches the stop line (the chamber is square)
	local function along(d: number, p: number): number
		if math.abs(d) < 1e-6 then return math.huge end
		return (math.sign(d) * stop - p) / d
	end
	local dist = math.max(0, math.min(along(dir.X, rel.X), along(dir.Z, rel.Z)))
	if maxDist then dist = math.min(dist, maxDist) end
	return dir, dist
end

-- how full a bell is (0 just rung .. 1 ready); never rung = ready
function EchoRules.fill(cfg: Cfg, rungAt: number?, now: number): number
	if not rungAt then return 1 end
	if cfg.refill <= 0 then return 1 end
	return math.clamp((now - rungAt) / cfg.refill, 0, 1)
end

function EchoRules.bellReady(cfg: Cfg, rungAt: number?, now: number): boolean
	return EchoRules.fill(cfg, rungAt, now) >= 1
end

-- where it may fly in a chase: only in the crystal layer, and on its leash around the nest
function EchoRules.within(cfg: Cfg, cell: Vector3, home: Vector3): boolean
	local far = math.max(math.abs(cell.X - home.X), math.abs(cell.Y - home.Y), math.abs(cell.Z - home.Z))
	return cell.Y >= cfg.minLayer and far <= cfg.leash
end

-- after sniffing: chase if its egg was taken, otherwise fly home
function EchoRules.afterSniff(eggTaken: boolean): "alert" | "back"
	return if eggTaken then "alert" else "back"
end

return EchoRules
