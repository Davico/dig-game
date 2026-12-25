--!strict
-- The three big moments of a badger chase, as numbers over time (client/ChaseWow draws them). Pure: tests/chase_wow.spec
-- runs it in the Luau CLI. Everything is smooth: no blinking, no white flashes, nothing sudden.
--   theft: the ground quakes (a gentle, fading wobble of the camera)
--   hole: a little window shows the badger falling into your hole up close; its camera comes closer
--   home: the egg jumps from your head into the incubator in an arc; confetti falls
-- Plus the first chase's tips: the TRAP button pulses ("TAP! 🕳️"), arrows point sideways ("DODGE! ↔️").
local ChaseWowRules = {}

ChaseWowRules.QUAKE = 0.25 -- studs: the strongest camera wobble
ChaseWowRules.QUAKE_CALM = 0.3 -- x QUAKE with the "reduced motion" setting
ChaseWowRules.QUAKE_IN = 0.08 -- seconds to grow to full strength (never a jolt)

-- the camera offset (right, up) in studs, t seconds into a quake of dur seconds: grows quickly, wobbles a few times a
-- second (not a flicker) and fades out. 0 outside 0..dur
function ChaseWowRules.quake(t: number, dur: number, calm: boolean): (number, number)
	if t < 0 or t >= dur or dur <= 0 then return 0, 0 end
	local k = t / dur
	local env = math.min(1, t / ChaseWowRules.QUAKE_IN) * (1 - k) * (1 - k)
	local a = ChaseWowRules.QUAKE * env * (if calm then ChaseWowRules.QUAKE_CALM else 1)
	return a * math.sin(t * math.pi * 2 * 4.5), a * 0.6 * math.sin(t * math.pi * 2 * 6.5)
end

ChaseWowRules.REPLAY = 1.7 -- seconds the hole window stays
ChaseWowRules.REPLAY_FAR, ChaseWowRules.REPLAY_NEAR = 15, 7 -- studs from the badger: the window's camera comes closer
ChaseWowRules.REPLAY_OPEN = 0.25 -- seconds to grow open / shrink closed (no pop, no flash)

local function smooth(k: number): number
	local x = math.clamp(k, 0, 1)
	return x * x * (3 - 2 * x)
end

-- the window's camera: distance to the badger and height above it, t seconds after it fell in
function ChaseWowRules.replayCamera(t: number): (number, number)
	local k = smooth(t / (ChaseWowRules.REPLAY * 0.7))
	local dist = ChaseWowRules.REPLAY_FAR + (ChaseWowRules.REPLAY_NEAR - ChaseWowRules.REPLAY_FAR) * k
	return dist, dist * 0.55
end

-- the window's size (0 closed .. 1 open): opens at the start, closes at the end
function ChaseWowRules.replayOpen(t: number): number
	if t < 0 or t >= ChaseWowRules.REPLAY then return 0 end
	local o = ChaseWowRules.REPLAY_OPEN
	return smooth(math.min(t / o, (ChaseWowRules.REPLAY - t) / o))
end

-- where the jumping egg is, t seconds into a jump of dur seconds from `from` to `to`, at most `height` studs over the
-- straight line between them; lands exactly on `to`
function ChaseWowRules.eggArc(t: number, dur: number, from: Vector3, to: Vector3, height: number): Vector3
	local k = if dur <= 0 then 1 else math.clamp(t / dur, 0, 1)
	return from + (to - from) * k + Vector3.new(0, height * 4 * k * (1 - k), 0)
end

-- the TRAP button's size while its tip shows: a soft, slow breath between 1 and 1.15 (twice a second at most)
function ChaseWowRules.pulse(t: number): number
	return 1 + 0.075 * (1 - math.cos(t * math.pi * 2 * 1.6))
end

-- how far the DODGE arrows slide out sideways (0..1): out and back, again and again during the 0.8 s warning
function ChaseWowRules.dodgeSlide(t: number): number
	return 0.5 - 0.5 * math.cos(t * math.pi * 2 * 2.5)
end

ChaseWowRules.CONFETTI, ChaseWowRules.CONFETTI_TIME = 40, 2.4 -- pieces (half on a phone), seconds they fall

-- one confetti piece's place on the screen (scale 0..1 of the screen), t seconds after it was thrown from the top
-- middle with a random r1, r2 (0..1): out sideways, up a little, then down; nil once it is gone
function ChaseWowRules.confetti(t: number, r1: number, r2: number): (number?, number?)
	if t < 0 or t >= ChaseWowRules.CONFETTI_TIME then return nil, nil end
	local vx = (r1 - 0.5) * 0.9 -- screens per second sideways
	local vy = -0.25 - r2 * 0.35 -- up first
	local drag = 1 - math.exp(-t * 2.5)
	local x = 0.5 + vx * drag / 2.5
	local y = 0.05 + vy * drag / 2.5 + 0.22 * t * t
	return x, y
end

return ChaseWowRules
