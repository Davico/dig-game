--!strict
-- What the badger sounds like when its state changes. Pure: tests/badger_cue.spec.luau runs it in the Luau CLI.
--   sleep  -> snoring (a loop)
--   waking -> snoring stops, the wake-up call plays (before the eyes open: the server waits Config.BADGER.warn)
--   awake  -> quiet: the open eyes and "FREEZE!" say it
--   chase  -> the wake-up call again, when it starts running from its nest: you hear it go
--   confused, return -> quiet (the ❓ says it); sleep after them snores again
-- The "chase home" probe (Guard/HomeChase) adds:
--   shout -> "MY EGG!"; windup -> the charge warning; trapped -> the fall into a hole; dizzy -> a dizzy twinkle;
--   burrow, home, rumble -> digging; pop -> the wake-up call (it jumps out of the ground)
--   charge, gloat, wait, under, emerge -> quiet (the line, the stars and the bubble say it)

export type Cue = { snore: ("start" | "stop")?, play: string? }

local BadgerCue = {}

local ONCE: { [string]: string } = {
	shout = "badger_shout",
	windup = "badger_charge",
	trapped = "badger_fall",
	dizzy = "badger_dizzy",
	burrow = "badger_burrow",
	home = "badger_burrow",
	rumble = "badger_burrow",
	pop = "badger_wake",
}
local QUIET: { [string]: boolean } = {
	awake = true, confused = true, ["return"] = true, charge = true, gloat = true, wait = true, under = true, emerge = true,
}
-- states it starts running from (back to "chase" after being dizzy, popping out, ... is quiet)
local RESTING: { [string]: boolean } = { sleep = true, waking = true, awake = true }

function BadgerCue.cue(prev: string?, next: string?): Cue
	if next == "sleep" then
		return { snore = if prev == "sleep" then nil else "start" }
	elseif next == "waking" then
		return { snore = "stop", play = if prev == "waking" then nil else "badger_wake" }
	elseif next == "chase" then
		return { snore = "stop", play = if prev ~= "chase" and (prev == nil or RESTING[prev]) then "badger_wake" else nil }
	elseif next and ONCE[next] then
		return { snore = "stop", play = if prev == next then nil else ONCE[next] }
	elseif next and QUIET[next] then
		return { snore = "stop" }
	end
	return {}
end

return BadgerCue
