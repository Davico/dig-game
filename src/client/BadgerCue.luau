--!strict
-- What the badger sounds like when its state changes. Pure: tests/badger_cue.spec.luau runs it in the Luau CLI.
--   sleep  -> snoring (a loop)
--   waking -> snoring stops, the wake-up call plays (before the eyes open: the server waits Config.BADGER.warn)
--   awake  -> quiet: the open eyes and "FREEZE!" say it

export type Cue = { snore: ("start" | "stop")?, play: string? }

local BadgerCue = {}

function BadgerCue.cue(prev: string?, next: string?): Cue
	if next == "sleep" then
		return { snore = if prev == "sleep" then nil else "start" }
	elseif next == "waking" then
		return { snore = "stop", play = if prev == "waking" then nil else "badger_wake" }
	elseif next == "awake" then
		return { snore = "stop" }
	end
	return {}
end

return BadgerCue
