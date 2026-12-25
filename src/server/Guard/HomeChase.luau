--!strict
-- The "chase home" probe (Config.CHASE_HOME): steal a badger's egg and it chases you to the border of your plot.
-- Running away is the game, digging is the tool. Rules (speeds, charges, touches, where it pops out) live in
-- HomeChaseRules, so tests/home_chase.spec.luau simulates the same thing.
--   theft -> "MY EGG! ❗" -> it runs: through tunnels, up 1-block steps, out on the ground. It never steps on a plot.
--   a floor block you break while it chases you is a trap: it cannot see it, falls in, is dizzy, climbs out.
--   on the surface it may charge: it stops, a red line on the ground shows the exact path, then it runs straight.
--   you climb a ladder: it burrows. You are out: the ground rumbles behind you, it pops out at least popBehind studs
--   behind you, never in front. It does the same when it cannot reach you and gets no closer (it never gets stuck).
--   how hard it is: the chase's level (HomeChaseRules.level: easy for the first eggs, then the egg's rarity floor,
--   one easier after two lost eggs in a row). easy: a touch only makes you stumble; the others: a touch = the egg goes
--   back. rare / epic: after a hole or a miss it burrows and pops out behind you again (the nest's "Level" attribute).
--   your plot = SAFE! It burrows at the edge and comes up in its nest; it never walks back.
--   the first chases teach: the player's "Tip" attribute is "trap" (the badger is close: TAP the TRAP button) or
--   "dodge" (the first charge: step aside), each only until the player has seen it once (saved).
-- Its state is the nest's "Badger" attribute (clients play sounds and the funny bits from it, client/BadgerFx):
--   shout, chase, windup (+ "ChargeFrom"/"ChargeTo"), charge, dizzy, trapped, gloat, wait (at another player's plot),
--   burrow, under, rumble (+ "RumbleAt"), pop, home, emerge
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Walker = require(script.Parent.Walker)
local CellPath = require(script.Parent.CellPath)
local ChaseRules = require(script.Parent.ChaseRules)
local Rules = require(script.Parent.HomeChaseRules)
local SurfaceMap = require(script.Parent.SurfaceMap)
local NestKit = require(script.Parent.NestKit)
local TrapRules = require(Shared.TrapRules)

-- what HomeChase may do to the badger's model (Guard/Badger builds it)
export type Look = {
	rest: CFrame, -- its bed in the nest
	bubble: (text: string, color: Color3?) -> (), -- the big symbol over its head
	angry: (on: boolean) -> (),
}

type Chase = {
	target: Player,
	traps: { [number]: boolean }, -- field cells (Grid.key) it cannot see; each works once
	trail: { Vector3 }, -- the last floor cells the target walked over (the TRAP button digs one of them)
	dug: boolean, -- the target made a trap this chase (the TRAP tip is done)
}

local HomeChase = {}
local K: NestKit.Kit
local base: SurfaceMap.Map
local active: { [Player]: Chase } = {}
local losses: { [Player]: number } = {} -- eggs lost in chases in a row (two make the next chase one level easier)
local ready = false

local RED = Color3.fromRGB(255, 80, 60)
local GREEN = Color3.fromRGB(140, 255, 150)
local TRAIL = 8 -- floor cells remembered per chase
local POP_SEARCH = 8 -- moves from the player where it may pop out
local TRAP_NEAR = 1.8 -- studs from a trap's center (sideways) where it falls in
local HIDE = 60 -- studs under its bed while it is under the ground (out of sight, nothing to bump into)
-- why the egg went back, and what to try next time (one message)
local TIP = "Egg went back! 🥚 Tip: dig a hole behind you! 🕳️"
local CHARGE_TIP = "Egg went back! 🥚 Tip: step out of the red line! ↔️"

local function floorOf(c: Vector3): Vector3
	return Grid.toWorld(c.X, c.Y, c.Z) - Vector3.new(0, Config.BLOCK / 2, 0)
end

local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end

function HomeChase.init(kit: NestKit.Kit)
	K = kit
	if ready then return end
	ready = true
	base = SurfaceMap.new(kit.isAir)
	-- a floor block broken by the player it chases (by the shovel or the TRAP button) becomes a trap
	kit.onBreak(function(player: Player, ix: number, iy: number, iz: number)
		local c = active[player]
		if c and (iy == 0 or kit.isAir(ix, iy - 1, iz)) then
			c.traps[Grid.key(ix, iy, iz)] = true
			c.dug = true
		end
	end)
end

-- the chase this player is in (the TRAP button), nil: none
function HomeChase.chaseOf(player: Player): Chase?
	return active[player]
end

-- the floor cells this player just walked over, newest last
function HomeChase.trailOf(player: Player): { Vector3 }
	local c = active[player]
	return if c then c.trail else {}
end

-- what kind of nap a chase that ended this way earns (ChaseRules.Rest)
function HomeChase.restKind(why: string): ChaseRules.Rest?
	if why == "home" or why == "time" then return "escaped" end
	if why == "lost" then return "caught" end
	return nil
end

-- chase one egg carrier until they are home, lose the egg, or it gives up. Returns why it stopped:
-- "home", "lost", "time", "gone" or "abort" (a field reset). It ends back in its nest.
function HomeChase.run(n: NestKit.Nest, look: Look, walker: Walker.Walker, target: Player): string
	local cfg = Config.CHASE_HOME
	local theft = K.thefts[target]
	if theft then theft.chased = true end
	local takenAt = if theft then theft.at else os.clock()
	K.chasedBy[target] = n
	local c: Chase = { target = target, traps = {}, trail = {}, dug = false }
	active[target] = c
	local function isAir(x: number, y: number, z: number): boolean
		if Grid.inField(x, y, z) and c.traps[Grid.key(x, y, z)] then return false end
		return base.isAir(x, y, z)
	end
	local fieldAir = walker.isAir
	walker.isAir = isAir
	target:SetAttribute("Chased", "badger") -- the goal bar says RUN HOME, digging the floor is instant
	target:SetAttribute("ChasedBy", n.folder.Name) -- clients feel how close it is (ChasePressure)
	local char = target.Character
	local tier = n.folder:GetAttribute("Floor") :: string? -- the rarity floor shown over the nest
	local level = Rules.level(cfg, tier, K.eggsHome(target), losses[target] or 0)
	local lv = Rules.def(cfg, level)
	local st = Rules.new()
	local folder = n.folder
	folder:SetAttribute("Level", level) -- clients time the funny bits by it (BadgerFx)
	local tipShown: { [string]: boolean } = {}
	local function tip(name: string?)
		if target:GetAttribute("Tip") ~= name then target:SetAttribute("Tip", name) end
		if name then tipShown[name] = true end
	end
	local touchHeight, touchBelow = Config.BADGER.catchHeight, Config.BADGER.catchBelow

	local mode = "shout"
	local modeEnd = takenAt + cfg.runAt
	local shouted = false
	local nextPath = 0
	local reached = true
	local bestDist, progressAt = math.huge, os.clock()
	local chargeTo = Vector3.zero
	local spot: Vector3? = nil
	local nextSpot = 0
	local why = "abort"
	local lostBy = "chase" -- what touched you last: a run ("chase") or a charge

	local function state(s: string, bubble: string?, color: Color3?)
		folder:SetAttribute("Badger", s)
		if bubble then look.bubble(bubble, color) end
	end
	local function set(m: string, length: number)
		mode, modeEnd = m, os.clock() + length
	end
	local function toChase()
		set("chase", 0)
		state("chase", "❗", RED)
		nextPath = 0
		bestDist, progressAt = math.huge, os.clock()
	end
	local function startBurrow()
		set("burrow", lv.burrow)
		state("burrow", "")
	end
	-- after a hole or a miss: it comes back (burrows, pops out behind you) or runs after you from where it is
	local function recover()
		if Rules.after(cfg, level) == "burrow" then startBurrow() else toChase() end
	end
	-- the cell under it is a trap: fall in
	local function checkTrap(): boolean
		local below = Walker.cell(walker) + Vector3.new(0, 1, 0)
		if not Grid.inField(below.X, below.Y, below.Z) then return false end
		local k = Grid.key(below.X, below.Y, below.Z)
		if not c.traps[k] then return false end
		if flat(floorOf(below) - walker.pos).Magnitude > TRAP_NEAR then return false end
		c.traps[k] = nil -- used: a real hole for it from now on
		Rules.trapped(st, mode == "charge") -- a hole uses up a charge
		Walker.drop(walker)
		set("trapped", lv.trapped)
		state("trapped", "")
		K.toast(target, "GOT HIM! 🕳️", GREEN, true)
		return true
	end
	-- it touched the target: stumble, or the egg goes back
	local function touch(now: number): boolean
		local what = Rules.touch(cfg, level, st, now)
		if what == "stumble" then
			K.stumble(target, walker.pos)
			K.toast(target, "Oops! 😵 Keep running! 🏃", Color3.fromRGB(255, 200, 120), true)
			set("gloat", cfg.touchPause)
			state("gloat", "HA! 😆", Color3.fromRGB(255, 230, 120))
		elseif what == "lost" then
			lostBy = mode
			return true
		end
		return false
	end
	-- where to pop out: a cell it can stand in near the target, at least popBehind behind them
	local function pickSpot(at: Vector3): Vector3?
		local cells = CellPath.reach(isAir, K.cellOf(at), POP_SEARCH, base.within)
		local points: { Vector3 } = {}
		for _, cell in cells do table.insert(points, floorOf(cell)) end
		return Rules.popSpot(cfg, points, at, K.plotCenter(target))
	end

	while true do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		if n.abort then
			why = "abort"
			break
		end
		local feet = K.feetOf(target)
		if not feet or target.Parent == nil or target.Character ~= char then
			why = "gone"
			break
		end
		if K.onOwnPlot(target) then
			why = "home"
			break
		end
		if K.theftOf(target) == nil then
			why = "gone"
			break
		end
		if now - takenAt >= cfg.maxChase then
			why = "time"
			break
		end
		local at = feet :: Vector3
		local cell = K.cellOf(at)
		local floorCell = cell + Vector3.new(0, 1, 0)
		local last = c.trail[#c.trail]
		if last ~= floorCell then
			table.insert(c.trail, floorCell)
			if #c.trail > TRAIL then table.remove(c.trail, 1) end
		end
		local safe = K.onAnyPlot(target) -- someone else's plot: it waits at the edge
		local onLadder = K.isLadder(cell.X, cell.Y, cell.Z) or K.isLadder(cell.X, cell.Y - 1, cell.Z)
		local canTouch = false

		if mode == "shout" then
			if not shouted and now >= takenAt + cfg.shout then
				shouted = true
				look.angry(true)
				state("shout", "MY EGG! ❗", RED)
			end
			Walker.face(walker, at)
			if now >= modeEnd then toChase() end
		elseif mode == "chase" or mode == "wait" then
			if onLadder then
				startBurrow()
			else
				local here = Walker.cell(walker)
				local onSurface = here.Y < 0 and cell.Y < 0
				if now >= nextPath then
					nextPath = now + Config.BADGER.repath
					local d = flat(at - walker.pos)
					-- open ground between it and you: run straight at you, not along the cell grid
					if onSurface and here.Y == cell.Y and d.Magnitude > 0.5 and SurfaceMap.room(isAir, walker.pos, d.Unit, d.Magnitude) >= d.Magnitude - 0.5 then
						Walker.follow(walker, { Vector3.new(at.X, walker.pos.Y, at.Z) })
						reached = true
					else
						reached = Walker.path(walker, cell, base.within)
					end
				end
				local gap = flat(at - walker.pos).Magnitude
				if safe then
					if mode ~= "wait" then
						set("wait", 0)
						state("wait", "😤", Color3.fromRGB(255, 160, 120))
					end
					Walker.face(walker, at)
				elseif mode == "wait" then
					toChase()
				end
				if mode == "chase" then
					-- no way to you and no closer for a while: burrow and pop out behind you
					if reached or gap < bestDist - 0.5 then bestDist, progressAt = gap, now end
					local len = if Rules.chargeReady(cfg, level, st, gap, onSurface, now)
						then Rules.chargeLength(cfg, gap, SurfaceMap.room(isAir, walker.pos, flat(at - walker.pos).Unit, cfg.chargeDist))
						else nil
					if not reached and now - progressAt >= cfg.stuckTime then
						startBurrow()
					elseif len then
						st.charges += 1
						local dir = flat(at - walker.pos).Unit
						chargeTo = walker.pos + dir * len
						folder:SetAttribute("ChargeFrom", walker.pos)
						folder:SetAttribute("ChargeTo", chargeTo)
						Walker.face(walker, chargeTo)
						set("windup", cfg.windup)
						state("windup", "❗❗", RED)
						if not K.tipSeen(target, "dodge") then tip("dodge") end -- the first charge: step aside!
					else
						Walker.step(walker, dt, Rules.speed(cfg, if here.Y < 0 then "surface" else "tunnel", level))
						canTouch = not checkTrap()
						-- the first chases: it is close behind you on the field: TAP the TRAP button
						local trapTip = not c.dug and not K.tipSeen(target, "trap") and here.Y < 0 and gap <= cfg.tipNear
							and TrapRules.canTrapAt(at)
						tip(if trapTip then "trap" else nil)
					end
				end
			end
		elseif mode == "windup" then
			if now >= modeEnd then
				Walker.follow(walker, { chargeTo })
				set("charge", 0)
				state("charge", "❗", RED)
				tip(nil)
			end
		elseif mode == "charge" then
			Walker.step(walker, dt, cfg.chargeSpeed)
			if not checkTrap() then
				canTouch = true
				if Walker.done(walker) then
					set("dizzy", lv.dizzy) -- it missed you
					state("dizzy", "😵", Color3.fromRGB(255, 230, 120))
					canTouch = false
				end
			end
		elseif mode == "trapped" then
			Walker.step(walker, dt, Config.GUARD.fallSpeed) -- finish the fall; it climbs out on its next path
			if now >= modeEnd then recover() end -- (or burrows from the hole)
		elseif mode == "dizzy" then
			if now >= modeEnd then recover() end
		elseif mode == "gloat" or mode == "pop" then
			if now >= modeEnd then toChase() end
		elseif mode == "burrow" then
			if now >= modeEnd then
				Walker.snap(walker, look.rest - Vector3.new(0, HIDE, 0))
				set("under", 0)
				state("under", "")
			end
		elseif mode == "under" or mode == "rumble" then
			-- wait under the ground until you are at the top of the ladder or stand on something; the mound follows
			-- behind you and it pops out once you are off the ladder
			local nearTop = onLadder and cell.Y <= 0
			if mode == "under" and not safe and (nearTop or (not onLadder and SurfaceMap.stands(isAir, cell.X, cell.Y, cell.Z))) then
				spot = pickSpot(at)
				if spot then
					set("rumble", lv.rumble)
					folder:SetAttribute("RumbleAt", spot)
					state("rumble", "")
					nextSpot = now + 0.1
				end
			elseif mode == "rumble" then
				if now >= nextSpot then
					nextSpot = now + 0.1
					local s = pickSpot(at)
					if s then
						spot = s
						folder:SetAttribute("RumbleAt", s)
					end
				end
				if now >= modeEnd and not onLadder then
					local s = spot :: Vector3
					if flat(s - at).Magnitude >= cfg.popBehind - 0.5 then
						local look2 = flat(at - s)
						local dir = if look2.Magnitude > 0.1 then look2.Unit else Vector3.new(0, 0, -1)
						local up = s + Vector3.new(0, walker.height, 0)
						Walker.snap(walker, CFrame.lookAt(up, up + dir))
						walker.facing = dir
						folder:SetAttribute("RumbleAt", nil)
						set("pop", cfg.popTime)
						state("pop", "❗", RED)
					else
						set("under", 0) -- you walked back onto the spot: look again
					end
				end
			end
		end

		if mode ~= "chase" and target:GetAttribute("Tip") == "trap" then tip(nil) end -- only while it runs at you
		if canTouch and not safe and Rules.touching(cfg, walker.pos, at, touchHeight, touchBelow) and touch(now) then
			why = "lost"
			break
		end
	end

	active[target] = nil
	K.chasedBy[target] = nil
	walker.isAir = fieldAir
	if target.Parent then
		target:SetAttribute("Chased", nil)
		target:SetAttribute("ChasedBy", nil)
		tip(nil)
		for name in tipShown do K.markTip(target, name) end -- each tip only until it was seen once
		if why == "lost" then
			losses[target] = (losses[target] or 0) + 1
		elseif why == "home" or why == "time" then
			losses[target] = 0
		end
	else
		losses[target] = nil
	end
	folder:SetAttribute("ChargeFrom", nil)
	folder:SetAttribute("ChargeTo", nil)
	folder:SetAttribute("RumbleAt", nil)
	look.angry(false)
	look.bubble("")
	if why == "lost" then
		K.bonk(target, walker.pos, n, if lostBy == "charge" then CHARGE_TIP else TIP, "caught")
	elseif why == "time" then
		K.toast(target, "You escaped! 🎉", GREEN, true)
	end
	-- home through the ground: burrow where it is (if it is above ground), come up in its nest
	if why ~= "abort" and mode ~= "under" and mode ~= "burrow" then
		state("home", if why == "home" then "😤" else nil, Color3.fromRGB(255, 160, 120))
		local untilT = os.clock() + cfg.homeBurrow
		while os.clock() < untilT and not n.abort do task.wait(0.05) end
		look.bubble("")
	end
	Walker.snap(walker, look.rest)
	if why ~= "abort" then
		state("emerge", "")
		task.wait(0.4)
	end
	return why
end

return HomeChase
