--!strict
-- What Echo sounds like when its state changes. Pure: tests/echo_cue.spec.luau runs it in the Luau CLI.
-- Every one of these is also clear without sound: the ears, ❓/❗ and "sniff sniff" over its head say it.
--   sniff -> a sniff, once per bell; alert -> a surprised chirp (its egg is gone); the rest is quiet
local EchoCue = {}

function EchoCue.cue(prev: string?, next: string?): string?
	if next == prev then return nil end
	if next == "sniff" then return "echo_sniff" end
	if next == "alert" then return "echo_alert" end
	return nil
end

return EchoCue
