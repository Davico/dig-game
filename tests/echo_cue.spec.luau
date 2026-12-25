-- source: src/client/EchoCue.luau
-- Echo's sounds: a sniff at each bell, a chirp when its egg is gone, quiet otherwise.
local C = load({})
case("sniff and alert play once, when they start", function()
	eq(C.cue("bell", "sniff"), "echo_sniff", "sniff")
	eq(C.cue("sniff", "sniff"), nil, "no repeat")
	eq(C.cue("sniff", "alert"), "echo_alert", "alert")
end)
case("everything else is quiet", function()
	for _, s in { "rest", "warn", "bell", "back", "chase", "confused", "return", "nap" } do eq(C.cue("x", s), nil, s) end
end)
finish()
