-- source: src/client/ChasePressureRules.luau
-- with: src/shared/Config.luau
-- with: src/client/SfxRules.luau
-- A chase you feel: closer = stronger, smooth (never blinking), gone after the chase, never covering the view.
local R = load({ Color3 = configEnv().Color3 })
local Config = loadWith("src/shared/Config.luau", configEnv())
local SfxRules = loadWith("src/client/SfxRules.luau", {})
local cfg = Config.PRESSURE
local DT = 1 / 60

case("closeness: nothing far away, full right behind you, growing in between", function()
	eq(R.closeness(cfg, cfg.far), 0, "at far"); eq(R.closeness(cfg, cfg.far + 50), 0, "past far")
	eq(R.closeness(cfg, cfg.near), 1, "at near"); eq(R.closeness(cfg, 0), 1, "touching")
	local last = -1
	for d = cfg.far, cfg.near, -0.5 do
		local k = R.closeness(cfg, d)
		if k < last then error(`weaker when closer at {d} studs`) end
		last = k
	end
end)
case("smooth: no frame jumps more than 5%, it never overshoots, and it gets there in about a second", function()
	local shown, t = 0, 0
	while t < 1 do
		local nextShown = R.approach(cfg, shown, 1, DT)
		if nextShown - shown > 0.05 then error(`jumped {nextShown - shown} in one frame`) end
		if nextShown > 1 then error("overshot") end
		shown = nextShown
		t += DT
	end
	if shown < 0.9 then error(`only {shown} after 1 s`) end
end)
case("after the chase it fades away in a few seconds, without a jump", function()
	local shown, t = 1, 0
	while t < 3 do
		local nextShown = R.approach(cfg, shown, 0, DT)
		if shown - nextShown > 0.05 then error(`dropped {shown - nextShown} in one frame`) end
		if nextShown < 0 then error("below zero") end
		shown = nextShown
		t += DT
	end
	if shown > 0.06 then error(`still {shown} after 3 s`) end
end)
case("the glow never covers the view: at most 45% strong at the very edge", function()
	eq(R.glowTransparency(cfg, 0), 1, "no chase: invisible")
	if R.glowTransparency(cfg, 1) < 0.55 then error(`too strong: {R.glowTransparency(cfg, 1)}`) end
	if R.glowTransparency(cfg, 5) < 0.55 then error("clamped") end
end)
case("Echo: wings and purple; the badger: paws and warm orange; an unknown guard: nothing to play", function()
	eq(R.sound(cfg, "echo"), "echo_wings", "echo sound"); eq(R.sound(cfg, "badger"), "badger_paws", "badger sound")
	eq(R.sound(cfg, "mole"), nil, "mole"); eq(R.sound(cfg, nil), nil, "no chase")
	eq(R.color(cfg, "echo"), Config.CRYSTAL.glowColor, "echo color")
	eq(R.color(cfg, "badger"), cfg.colors.badger, "badger color")
	for _, kind in { "echo", "badger" } do
		local name = R.sound(cfg, kind) :: string
		if not Config.SOUNDS[name] then error(`{name} missing from Config.SOUNDS`) end
	end
end)
case("until an id is chosen the loops are silent (no error)", function()
	for _, name in { "echo_wings", "badger_paws" } do
		if Config.SOUNDS[name].id == "" then eq(SfxRules.normalize(Config.SOUNDS[name].id), nil, name) end
	end
end)
case("a badger about to charge is felt at full strength", function()
	eq(R.boost(0.3, "windup"), 1, "windup")
	eq(R.boost(0.3, "chase"), 0.3, "running")
	eq(R.boost(0.3, nil), 0.3, "no state")
end)
finish()
