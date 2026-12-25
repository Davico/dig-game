-- source: src/client/GuideTarget.luau
-- Where the goal arrow points for every goal, including a dropped egg on goal 4.
local G = load({ Vector3 = Vector3 })

local PIT, PLOT, SHOP = v3(0, 2, 0), v3(90, 0, 0), v3(100, 4, 10)
local function world(t)
	return {
		goal = t.goal, carrying = t.carrying or false, me = t.me or v3(80, 3, 0), inField = t.inField or false,
		pit = PIT, plot = PLOT, shop = SHOP, stickyNest = t.sticky, chased = t.chased, inCrystal = t.inCrystal or false,
		incubators = t.incubators or {
			{ pos = v3(81, 2, -9), hasEgg = false, ready = false },
			{ pos = v3(90, 2, -12), hasEgg = false, ready = false },
			{ pos = v3(99, 2, -9), hasEgg = false, ready = false },
		},
		nests = t.nests or {
			{ index = 1, pos = v3(-30, -18, -30), hasEgg = true, kind = "badger" },
			{ index = 2, pos = v3(22, -22, -22), hasEgg = true, kind = "badger" },
			{ index = 5, pos = v3(5, -54, -30), hasEgg = true, kind = "mole" },
			{ index = 8, pos = v3(-2, -102, -2), hasEgg = true, kind = "echo" },
			{ index = 9, pos = v3(30, -106, -6), hasEgg = true, kind = "echo" },
		},
	}
end

case("goal 1 points at the pit and hides over the field", function()
	eq(G.pick(world({ goal = 1 })), PIT, "pit")
	eq(G.pick(world({ goal = 1, inField = true })), nil, "hidden")
end)
case("goal 2 picks the nearest badger nest with an egg, never a mole gate", function()
	local t, s = G.pick(world({ goal = 2, me = v3(20, -5, -20) }))
	eq(s, 2, "sticky"); eq(t, v3(22, -22, -22), "target")
end)
case("sticky: keeps the current nest while it has an egg, even if another is closer", function()
	local t, s = G.pick(world({ goal = 3, me = v3(-28, -5, -28), sticky = 2 }))
	eq(s, 2, "kept"); eq(t, v3(22, -22, -22), "target")
end)
case("the sticky nest loses its egg: switch to the nearest one with an egg", function()
	local w = world({ goal = 3, me = v3(20, -5, -20), sticky = 2 })
	w.nests[2].hasEgg = false
	local t, s = G.pick(w)
	eq(s, 1, "switched"); eq(t, v3(-30, -18, -30), "target")
end)
case("no badger nest has an egg: hide", function()
	local w = world({ goal = 2 })
	w.nests[1].hasEgg = false; w.nests[2].hasEgg = false
	eq(G.pick(w), nil, "hidden")
end)
case("take the egg, get caught, take it again, carry it home", function()
	local t, s = G.pick(world({ goal = 4, carrying = true, sticky = 2 }))
	eq(t, v3(81, 2, -9), "carrying: first free incubator"); eq(s, nil, "sticky cleared")
	t, s = G.pick(world({ goal = 4, carrying = false, me = v3(21, -20, -21) }))
	eq(t, v3(22, -22, -22), "dropped: back to the nest"); eq(s, 2, "nest 2")
	t = G.pick(world({ goal = 4, carrying = true, sticky = 2 }))
	eq(t, v3(81, 2, -9), "carrying again: home")
end)
case("carrying with every incubator full: the plot", function()
	local full = {
		{ pos = v3(81, 2, -9), hasEgg = true, ready = false },
		{ pos = v3(90, 2, -12), hasEgg = true, ready = false },
		{ pos = v3(99, 2, -9), hasEgg = true, ready = false },
	}
	eq(G.pick(world({ goal = 7, carrying = true, incubators = full })), PLOT, "plot")
end)
case("goal 5: a ready incubator first, else one with an egg", function()
	local incs = {
		{ pos = v3(81, 2, -9), hasEgg = true, ready = false },
		{ pos = v3(90, 2, -12), hasEgg = true, ready = true },
		{ pos = v3(99, 2, -9), hasEgg = false, ready = false },
	}
	eq(G.pick(world({ goal = 5, incubators = incs })), v3(90, 2, -12), "ready")
	incs[2].ready = false
	eq(G.pick(world({ goal = 5, incubators = incs })), v3(81, 2, -9), "with an egg")
end)
case("goal 6: the shop; after onboarding only a ready egg", function()
	eq(G.pick(world({ goal = 6 })), SHOP, "shop")
	eq(G.pick(world({ goal = 9 })), nil, "nothing to do")
	eq(G.pick(world({ goal = 9, incubators = { { pos = v3(81, 2, -9), hasEgg = true, ready = true } } })), v3(81, 2, -9), "ready egg")
end)
case("goal 7 points at the shop, goal 8 at the nearest Echo nest (a ready egg first)", function()
	eq(G.pick(world({ goal = 7 })), SHOP, "shop")
	eq(G.pick(world({ goal = 8, me = v3(0, 3, 0) })), v3(-2, -102, -2), "nearest Echo nest")
	local inc = { { pos = v3(81, 2, -9), hasEgg = true, ready = true } }
	eq(G.pick(world({ goal = 8, incubators = inc })), v3(81, 2, -9), "open the ready egg first")
	eq(G.pick(world({ goal = 9 })), nil, "after goal 8: nothing to do")
end)
case("Echo chases us in the crystal layer: straight up; out of the crystals: home again", function()
	local me = v3(0, -100, 0)
	eq(G.pick(world({ goal = 7, carrying = true, chased = "echo", inCrystal = true, me = me })), me + v3(0, G.UP, 0), "up")
	eq(G.pick(world({ goal = 7, carrying = true, chased = "echo", inCrystal = false, me = v3(0, -70, 0) })), v3(81, 2, -9), "out: the free incubator")
	eq(G.pick(world({ goal = 7, carrying = true, chased = "badger", inCrystal = false })), v3(81, 2, -9), "badger: home as before")
end)
finish()
