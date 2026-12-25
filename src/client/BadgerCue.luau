--!strict
-- What the badger sounds like when its state changes. Pure: tests/badger_cue.spec.luau runs it in the Luau CLI.
--   sleep  -> snoring (a loop)
--   waking -> snoring stops, the wake-up call plays (before the eyes open: the server waits Config.BADGER.warn)
--   awake  -> quiet: the open eyes and "FREEZE!" say it
--   chase  -> the wake-up call again: you hear it start running
--   confused, return -> quiet (the ❓ says it); sleep after them snores again

export type Cue = { snore: ("start" | "stop")?, play: string? }

local BadgerCue = {}

function BadgerCue.cue(prev: string?, next: string?): Cue
	if next == "sleep" then
		return { snore = if prev == "sleep" then nil else "start" }
	elseif next == "waking" then
		return { snore = "stop", play = if prev == "waking" then nil else "badger_wake" }
	elseif next == "awake" or next == "confused" or next == "return" then
		return { snore = "stop" }
	elseif next == "chase" then
		return { snore = "stop", play = if prev == "chase" then nil else "badger_wake" }
	end
	return {}
end

return BadgerCue
