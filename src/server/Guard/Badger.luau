--!strict
-- The badger guard: it sleeps, then opens its eyes. Move inside the nest while it looks and it pushes you out; carry
-- its egg and it chases you through the tunnels until it touches you (the egg goes back) or gives up.
-- It cannot climb ladders. (patience, timing, space)
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Walker = require(script.Parent.Walker)
local ChaseRules = require(script.Parent.ChaseRules)
local NestKit = require(script.Parent.NestKit)
local HomeChase = require(script.Parent.HomeChase)

type Nest = NestKit.Nest
local Badger = {}
local K: NestKit.Kit
-- the "chase home" probe: every theft starts a chase to the thief's plot (Guard/HomeChase), even while it sleeps
local PROBE = Config.CHASE_HOME.on

-- the badger's state is the nest's "Badger" attribute (sleep, waking, awake, chase, confused, return):
-- clients play its sounds from it. "waking" starts cfg.warn seconds before the eyes open, so the wake-up sound is
-- always heard first; "chase" plays it again, so you hear it start running.
-- Without sound it is just as clear: it wiggles, squints and shows a big ❗ before its eyes open; chasing it looks
-- angry with a ❗ over its head, and when it gives up a ❓.
type BadgerModel = { model: Model, body: BasePart, lids: BasePart, eyes: BasePart, brows: { Part }, bubble: TextLabel, rest: CFrame }
local EYES = Color3.fromRGB(255, 240, 120)
local ANGRY_EYES = Color3.fromRGB(255, 70, 50)
local BODY_HEIGHT = 1.5 -- the body's center above the floor
local RETURN_MAX = 8 -- seconds walking home before it just appears there

local function angry(b: BadgerModel, on: boolean)
	b.eyes.Color = if on then ANGRY_EYES else EYES
	for _, brow in b.brows do brow.Transparency = if on then 0 else 1 end
end

local function nestCell(n: Nest): Vector3
	return Vector3.new(n.def.ix, n.def.iy, n.def.iz)
end

-- the egg was stolen while it slept: the thief, if near enough and outside the nest (inside, standing still is safe)
local function thiefNearby(n: Nest): Player?
	for p, t in K.thefts do
		local feet = K.feetOf(p)
		local root = K.rootOf(p)
		if t.nest == n and not t.chased and not K.chasedBy[p] and K.theftOf(p) and feet and root then
			if not K.isInside(n, root.Position) and ChaseRules.cells(K.cellOf(feet), nestCell(n)) <= Config.BADGER.leash then
				return p
			end
		end
	end
	return nil
end

-- the probe: its egg was just taken and nobody chased the thief yet (wherever they are now)
local function pendingThief(n: Nest): Player?
	for p, t in K.thefts do
		if t.nest == n and not t.chased and not K.chasedBy[p] and K.theftOf(p) then return p end
	end
	return nil
end

-- wait, but wake up at once when the probe's egg is stolen
local function nap(n: Nest, seconds: number)
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		if PROBE and pendingThief(n) then return end
		task.wait(0.1)
	end
end

-- chase one egg carrier until it touches them, they get away or the field resets. Returns why it stopped.
local function chase(n: Nest, b: BadgerModel, walker: Walker.Walker, target: Player): string
	local cfg = Config.BADGER
	local theft = K.thefts[target]
	if theft then theft.chased = true end
	K.chasedBy[target] = n
	target:SetAttribute("Chased", "badger") -- the goal bar says RUN
	target:SetAttribute("ChasedBy", n.folder.Name) -- clients feel how close it is (ChasePressure)
	local char = target.Character
	local firstEgg = K.firstEgg(target)
	local home = nestCell(n)
	local function within(c: Vector3): boolean return ChaseRules.cells(c, home) <= cfg.leash end
	n.folder:SetAttribute("Badger", "chase")
	n.label.Text = ""
	b.bubble.Text = "❗"
	b.bubble.TextColor3 = Color3.fromRGB(255, 80, 60)
	angry(b, true)
	local runAt = os.clock() + cfg.headStart
	local nextPath = 0
	local reached = true
	local aboveFor = 0
	local why = "abort"
	while true do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		local feet = K.feetOf(target)
		if n.abort then
			why = "abort"
			break
		end
		if not feet or target.Parent == nil or target.Character ~= char or K.theftOf(target) == nil then
			why = "gone"
			break
		end
		local at = feet :: Vector3
		if now < runAt then
			Walker.face(walker, at) -- ❗: it looks at you, you get a head start
		else
			local cell = K.cellOf(at)
			if now >= nextPath then
				reached = Walker.path(walker, cell, within)
				nextPath = now + cfg.repath
			end
			local above = Walker.cell(walker).Y - cell.Y
			aboveFor = if ChaseRules.outOfReach(cfg, above, reached) then aboveFor + dt else 0
			local stop = ChaseRules.giveUp(cfg, {
				gone = false, elapsed = now - runAt, far = ChaseRules.cells(cell, home),
				above = above, reached = reached, aboveFor = aboveFor,
			})
			if stop then
				why = stop
				break
			end
			Walker.step(walker, dt, ChaseRules.speed(cfg, now - runAt, firstEgg))
			if ChaseRules.caught(cfg, walker.pos, at) then
				why = "caught"
				break
			end
		end
	end
	K.chasedBy[target] = nil
	if target.Parent then
		target:SetAttribute("Chased", nil)
		target:SetAttribute("ChasedBy", nil)
	end
	angry(b, false)
	b.bubble.Text = ""
	if why == "caught" then
		K.bonk(target, walker.pos, n, nil, "caught") -- Eggs says the egg went back to the nest
	elseif why == "time" or why == "far" or why == "above" then
		-- why it worked: up a ladder it cannot follow, or it gave up
		local text = if why == "above" then "You escaped! Badgers can't climb ladders 🪜🎉" else "You escaped! 🎉"
		K.toast(target, text, Color3.fromRGB(140, 255, 150))
	end
	return why
end

-- after a chase: ❓ (if it lost you), then walk home; a field reset puts it home at once
local function goHome(n: Nest, b: BadgerModel, walker: Walker.Walker, why: string)
	local cfg = Config.BADGER
	if why ~= "caught" and why ~= "abort" then
		n.folder:SetAttribute("Badger", "confused")
		b.bubble.Text = "❓"
		b.bubble.TextColor3 = Color3.fromRGB(255, 230, 120)
		local straight = b.body.CFrame
		b.body.CFrame = straight * CFrame.Angles(0, 0, math.rad(15)) -- head tilted: huh?
		local untilT = os.clock() + cfg.confused
		while os.clock() < untilT and not n.abort do task.wait(0.1) end
		b.body.CFrame = straight
		b.bubble.Text = ""
	end
	if not n.abort then
		n.folder:SetAttribute("Badger", "return")
		local homeCell = K.cellOf(b.rest.Position - Vector3.new(0, BODY_HEIGHT, 0))
		local giveUpAt = os.clock() + RETURN_MAX
		local nextPath = 0
		while not n.abort and os.clock() < giveUpAt do
			local dt = RunService.Heartbeat:Wait()
			if os.clock() >= nextPath then
				Walker.path(walker, homeCell)
				nextPath = os.clock() + 0.5
			end
			Walker.step(walker, dt, cfg.returnSpeed)
			if Walker.cell(walker) == homeCell and Walker.done(walker) then break end
		end
	end
	Walker.snap(walker, b.rest)
end

local function runBadger(n: Nest, b: BadgerModel)
	local cfg = Config.BADGER
	local rest = b.rest
	local eyeSize = b.eyes.Size
	local walker = Walker.new(b.model, BODY_HEIGHT, K.isAir)
	local after: ChaseRules.Rest? = nil -- the next sleep after a chase: a calm moment
	local cap = n.label:FindFirstChildOfClass("UITextSizeConstraint")
	local function say(text: string, color: Color3, size: number)
		n.label.Text = text
		n.label.TextColor3 = color
		if cap then cap.MaxTextSize = size end
	end
	local look: HomeChase.Look = {
		rest = rest,
		bubble = function(text: string, color: Color3?)
			b.bubble.Text = text
			if color then b.bubble.TextColor3 = color end
		end,
		angry = function(on: boolean) angry(b, on) end,
	}
	-- awake: who moves inside is pushed out, an egg carrier is chased. Returns who to chase, if anyone
	local function watch(): Player?
		n.folder:SetAttribute("Badger", "awake")
		b.eyes.Size = eyeSize
		say("👀 FREEZE!", Color3.fromRGB(255, 110, 90), 30)
		local untilT = os.clock() + cfg.awakeMin + math.random() * (cfg.awakeMax - cfg.awakeMin)
		local target = if PROBE then pendingThief(n) else thiefNearby(n) -- its egg is gone: one chase per theft
		if not target then task.wait(cfg.react) end -- a moment to react
		while not target and os.clock() < untilT do
			if PROBE then target = pendingThief(n) end
			if target then break end
			local movers: { ChaseRules.Mover } = {}
			for _, p in K.playersInside(n) do
				local root = K.rootOf(p) :: BasePart
				local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if v.Magnitude > cfg.moveTolerance then
					local theft = K.theftOf(p)
					local chasable = theft ~= nil and not theft.chased and not K.chasedBy[p]
					table.insert(movers, { player = p, carrying = theft ~= nil, chasable = chasable, dist = (root.Position - b.body.Position).Magnitude })
				end
			end
			local pick, pushed = ChaseRules.pick(movers)
			for _, m in pushed do K.push(m.player, b.body.Position, "The badger saw you move! FREEZE when its eyes open 👀", "caught") end
			if pick then
				target = pick.player
			else
				task.wait(0.1)
			end
		end
		return target
	end
	while true do
		-- asleep
		n.folder:SetAttribute("Badger", "sleep")
		b.lids.Transparency, b.eyes.Transparency = 0, 1
		b.eyes.Size = eyeSize
		b.body.CFrame = rest
		say("💤 Zzz...", Color3.fromRGB(190, 220, 255), 24)
		nap(n, ChaseRules.sleepFor(cfg, after, math.random()))
		after = nil
		local target = if PROBE then pendingThief(n) else nil -- the probe: a theft wakes it at once
		b.lids.Transparency, b.eyes.Transparency = 1, 0
		if not target then
			-- waking up: heard now, and seen (wiggle, squinting eyes, big ❗)
			n.folder:SetAttribute("Badger", "waking")
			say("❗ waking up...", Color3.fromRGB(255, 160, 40), 34)
			b.eyes.Size = Vector3.new(eyeSize.X, 0.16, eyeSize.Z)
			local wakeEnd = os.clock() + cfg.warn
			local side = 1
			while os.clock() < wakeEnd and not (PROBE and pendingThief(n)) do
				b.body.CFrame = rest * CFrame.Angles(0, 0, side * math.rad(5))
				side = -side
				task.wait(0.15)
			end
			b.body.CFrame = rest
			target = watch()
		end
		b.eyes.Size = eyeSize
		if target then
			n.busy, n.abort = true, false
			if PROBE then
				n.label.Text = ""
				local why = HomeChase.run(n, look, walker, target)
				after = HomeChase.restKind(why)
			else
				local why = chase(n, b, walker, target)
				goHome(n, b, walker, why)
				after = ChaseRules.restKind(why)
			end
			n.busy, n.abort = false, false
		end
	end
end

function Badger.build(n: Nest, kit: NestKit.Kit, at: CFrame)
	K = kit
	if PROBE then HomeChase.init(kit) end
	local rest = at * CFrame.new(3.6, BODY_HEIGHT, 3.6) * CFrame.Angles(0, math.rad(45), 0)
	local badger, lids, eyes, brows = Models.badger(rest)
	badger.Parent = n.folder
	local body = badger.PrimaryPart :: BasePart
	local bubble = Models.label(body, "", Color3.new(1, 1, 1), 4, 48)
	bubble.MaxDistance = 60
	local b: BadgerModel = { model = badger, body = body, lids = lids, eyes = eyes, brows = brows, bubble = bubble:FindFirstChild("Text") :: TextLabel, rest = rest }
	task.spawn(runBadger, n, b)
end

return Badger
