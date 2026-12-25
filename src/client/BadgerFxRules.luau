--!strict
-- How the badger looks in each moment of the "chase home" probe, on top of where the server puts it (client/BadgerFx).
-- Pure: tests/badger_fx.spec.luau runs it. Times come from Config.CHASE_HOME (cfg), so it always fits the server.
-- The falling-into-a-hole moment is the game's big joke, so it gets the most: it flails its paws, a puff of dust, it
-- sits dizzy under circling stars, then peeks out of the hole before it climbs out (on levels that come back it
-- burrows from the hole instead). The theft: it jumps up out of its bed. Nothing flashes, nothing is scary.
-- Times: BadgerFxRules.timing(Config.CHASE_HOME, Config.CHASE_HOME.levels[level]), the chase's level from the nest's
-- "Level" attribute.
export type Cfg = { trapped: number, burrow: number, popTime: number, homeBurrow: number, windup: number }
export type ChaseCfg = { popTime: number, homeBurrow: number, windup: number }
-- y: studs up (negative: into the ground); roll/pitch: radians; paws: flailing paws over its head (0 = none, 1 = wild);
-- stars: stars circle its head; dust: a puff of dirt now (the first frame of the state)
export type Pose = { y: number, roll: number, pitch: number, paws: number, stars: boolean }

local BadgerFxRules = {}
BadgerFxRules.FLAIL = 0.9 -- seconds of flailing after it falls in
BadgerFxRules.PEEK_AT = 1.0 -- seconds after the fall when its head comes up out of the hole
BadgerFxRules.PEEK = 2.2 -- studs it rises to peek (its eyes come over the edge of a 1-block hole)
BadgerFxRules.SINK = 3.8 -- studs into the ground when it burrows (out of sight)
BadgerFxRules.EMERGE = 0.4 -- seconds to come up in its nest

local function smooth(k: number): number
	local x = math.clamp(k, 0, 1)
	return x * x * (3 - 2 * x)
end

local NONE: Pose = { y = 0, roll = 0, pitch = 0, paws = 0, stars = false }
BadgerFxRules.HOP, BadgerFxRules.HOP_TIME = 1.6, 0.45 -- "MY EGG!": it jumps this high out of its bed, in this long

-- the times of a chase at this level (lv: Config.CHASE_HOME.levels[level])
function BadgerFxRules.timing(chase: ChaseCfg, lv: { trapped: number, burrow: number }): Cfg
	return { trapped = lv.trapped, burrow = lv.burrow, popTime = chase.popTime, homeBurrow = chase.homeBurrow, windup = chase.windup }
end

function BadgerFxRules.pose(cfg: Cfg, state: string?, t: number): Pose
	if state == "shout" then
		-- it jumps up out of its bed: one hop, legs kicking (a little roll)
		local k = math.clamp(t / BadgerFxRules.HOP_TIME, 0, 1)
		return { y = BadgerFxRules.HOP * 4 * k * (1 - k), roll = math.sin(k * math.pi * 3) * 0.15 * (1 - k), pitch = -0.2 * (1 - k), paws = 0, stars = false }
	elseif state == "trapped" then
		local flail = math.max(0, 1 - t / BadgerFxRules.FLAIL)
		local peek = smooth((t - BadgerFxRules.PEEK_AT) / 0.25)
		return {
			y = BadgerFxRules.PEEK * peek + math.abs(math.sin(t * 6)) * 0.15 * peek,
			roll = math.sin(t * 30) * 0.3 * flail + math.sin(t * 5) * 0.12 * peek,
			pitch = -0.25 * flail,
			paws = flail,
			stars = t > 0.35,
		}
	elseif state == "dizzy" then
		return { y = 0, roll = math.sin(t * 5) * 0.18, pitch = 0, paws = 0, stars = true }
	elseif state == "gloat" then
		return { y = math.abs(math.sin(t * 9)) * 0.7, roll = 0, pitch = 0, paws = 0, stars = false }
	elseif state == "windup" then
		-- scraping the ground with a foot before the run
		return { y = 0, roll = 0, pitch = math.sin(t * 22) * 0.12, paws = 0, stars = false }
	elseif state == "burrow" or state == "home" then
		local dur = if state == "burrow" then cfg.burrow else cfg.homeBurrow
		return { y = -BadgerFxRules.SINK * smooth(t / dur), roll = math.sin(t * 35) * 0.15, pitch = 0.2, paws = 0, stars = false }
	elseif state == "under" then
		return { y = -BadgerFxRules.SINK, roll = 0, pitch = 0, paws = 0, stars = false }
	elseif state == "pop" then
		return { y = -BadgerFxRules.SINK * (1 - smooth(t / cfg.popTime)), roll = 0, pitch = -0.2, paws = 0, stars = false }
	elseif state == "emerge" then
		return { y = -BadgerFxRules.SINK * (1 - smooth(t / BadgerFxRules.EMERGE)), roll = 0, pitch = 0, paws = 0, stars = false }
	end
	return NONE
end

-- how many dirt cubes puff out when it enters this state (0: none)
function BadgerFxRules.puff(state: string?): number
	if state == "trapped" or state == "pop" then return 10 end
	if state == "shout" then return 8 end
	if state == "burrow" or state == "home" then return 8 end
	if state == "emerge" then return 6 end
	return 0
end

-- the red line during the charge warning: the bright part grows from the badger to the end in cfg.windup seconds
-- (0..1 of the line), so the line also shows how soon it runs
function BadgerFxRules.lineFill(cfg: Cfg, t: number): number
	return math.clamp(t / cfg.windup, 0, 1)
end

return BadgerFxRules
