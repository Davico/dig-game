--!strict
-- Where the goal arrow points. Pure logic: Guide.luau gathers the world, this picks the target.

export type NestInfo = { index: number, pos: Vector3, hasEgg: boolean, kind: string }
export type IncubatorInfo = { pos: Vector3, hasEgg: boolean, ready: boolean }
export type World = {
	goal: number?,
	carrying: boolean,
	me: Vector3,
	inField: boolean, -- standing over the dig field
	pit: Vector3,
	plot: Vector3?,
	incubators: { IncubatorInfo },
	shop: Vector3?,
	nests: { NestInfo },
	stickyNest: number?, -- the nest we pointed at last time
	chased: string?, -- which kind of guard chases us ("badger", "echo"), nil: none
	inCrystal: boolean, -- standing in the crystal layer (where Echo can fly)
}

local GuideTarget = {}
GuideTarget.UP = 20 -- studs: "straight up" is a point this far above us

-- the nearest nest of this kind with an egg (onboarding: the badger ones, goal 3 talks about the badger;
-- goal 8: Echo's). Sticks to the nest it pointed at last time while that one still has its egg.
local function pickNest(w: World, kind: string): (Vector3?, number?)
	for _, n in w.nests do
		if n.index == w.stickyNest and n.hasEgg and n.kind == kind then return n.pos, n.index end
	end
	local best: NestInfo? = nil
	local bestD = math.huge
	for _, n in w.nests do
		if n.hasEgg and n.kind == kind then
			local d = (n.pos - w.me).Magnitude
			if d < bestD then best, bestD = n, d end
		end
	end
	if best then return best.pos, best.index end
	return nil, nil
end

local function incubator(w: World, want: (IncubatorInfo) -> boolean): Vector3?
	for _, inc in w.incubators do
		if want(inc) then return inc.pos end
	end
	return nil
end

-- returns the target (nil = hide the arrow) and the nest to stick to next time
function GuideTarget.pick(w: World): (Vector3?, number?)
	local goal = w.goal
	-- Echo flies after us: the way out is up, out of the crystals (it never leaves them); then home as usual
	if w.carrying and w.chased == "echo" and w.inCrystal then return w.me + Vector3.new(0, GuideTarget.UP, 0), nil end
	if w.carrying then
		return incubator(w, function(i) return not i.hasEgg end) or w.plot, nil
	end
	if goal == 1 then
		return if w.inField then nil else w.pit, nil
	end
	-- goal 4 without an egg: it was dropped and went back, so go get one again
	if goal == 2 or goal == 3 or goal == 4 then return pickNest(w, "badger") end
	if goal == 5 then
		return incubator(w, function(i) return i.ready end) or incubator(w, function(i) return i.hasEgg end), nil
	end
	if goal == 6 or goal == 7 then return w.shop, nil end
	if goal == 8 then
		local ready = incubator(w, function(i) return i.ready end)
		if ready then return ready, nil end -- an egg to open first: one thing at a time
		return pickNest(w, "echo")
	end
	-- onboarding done: only point when there is something to do right now
	return incubator(w, function(i) return i.ready end), nil
end

return GuideTarget
