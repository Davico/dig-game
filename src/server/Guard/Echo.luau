--!strict
-- Echo, the blind crystal dragon (a puzzle of patience and space). It cannot see, it only hears.
--   It hovers by its egg. Come near the egg and it hears you: it turns to you, its ears go up, the full bells light up
--   and you read "Echo hears you! Ring a bell" (2 s). Then a gentle push, sideways only, to the chamber's edge, and
--   3 s without a new push.
--   Touch one of the three bells in the chamber's corners: it rings, Echo flies there and sniffs for a while, then
--   the bell slowly fills up again. Only while Echo is away at a bell (flying there or sniffing) can the egg be taken.
--   If its egg is gone when it finishes sniffing: ❓ ❗, then it flies after the thief through the air (ladders do not
--   help). A bell pulls it away again. It never leaves the crystal layer: climb out above it and you are safe.
--   It drops the egg only by touching you (the egg goes back to the nest). After a chase it rests (bells do nothing).
-- Its state is the nest's "Echo" attribute: clients play its sounds from it (EchoCue); every state is also shown
-- without sound (ears, ❓/❗, "sniff sniff", the nest label).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Models = require(Shared.Models)
local Walker = require(script.Parent.Walker)
local ChaseRules = require(script.Parent.ChaseRules)
local EchoRules = require(script.Parent.EchoRules)
local NestShape = require(Shared.NestShape)
local NestKit = require(script.Parent.NestKit)

type Nest = NestKit.Nest
type Bell = { part: BasePart, fill: BasePart, glow: Highlight, home: CFrame, cell: Vector3, rungAt: number?, rings: number, note: TextLabel }
type EchoState = {
	nest: Nest, state: string, model: Model, body: BasePart, ears: { Part }, earSize: Vector3, bubble: TextLabel,
	rest: CFrame, homeCell: Vector3, walker: Walker.Walker, bells: { Bell }, pending: Bell?, restUntil: number,
	hint: boolean, -- it is warning someone: the full bells light up ("ring me!")
	pushedAt: { [Player]: number }, toldAt: { [Player]: number }, -- its last push, and its last "Echo hears you!"
}

local Echo = {}
local K: NestKit.Kit
local B = Config.BLOCK
local HOVER = B / 2 -- it hovers in the middle of a cell
local RETURN_MAX = 10 -- seconds flying home before it just appears there
local GREEN = Color3.fromRGB(140, 255, 150)
local WARN_COLOR = Color3.fromRGB(255, 200, 120)
local HEARS_YOU = "Echo hears you! Ring a bell 🔔"
local TELL_GAP = 4 -- seconds: "Echo hears you!" at most this often for one player (stepping in and out)
local echoes: { [Nest]: EchoState } = {}

local function set(e: EchoState, s: string)
	if e.state == s then return end
	e.state = s
	e.nest.folder:SetAttribute("Echo", s)
end

local function say(e: EchoState, text: string, color: Color3?)
	e.nest.label.Text = text
	e.nest.label.TextColor3 = color or Color3.fromRGB(200, 235, 255)
end

local function bubble(e: EchoState, text: string, color: Color3?)
	e.bubble.Text = text
	e.bubble.TextColor3 = color or Color3.fromRGB(255, 230, 120)
end

-- ears up: it is listening hard
local function ears(e: EchoState, up: boolean)
	for _, ear in e.ears do ear.Size = if up then e.earSize * Vector3.new(1.2, 1.4, 1.2) else e.earSize end
end

local function flat(v: Vector3): number
	return (v * Vector3.new(1, 0, 1)).Magnitude
end

-- the player carrying this nest's egg who has not been chased for it yet
local function thiefOf(n: Nest): Player?
	for p, t in K.thefts do
		if t.nest == n and not t.chased and K.theftOf(p) then return p end
	end
	return nil
end

-- fly to a cell; stops early (false) when stop() says so or the field resets
local function flyTo(e: EchoState, cell: Vector3, speed: number, stop: () -> boolean, maxTime: number?): boolean
	local w = e.walker
	local giveUpAt = os.clock() + (maxTime or math.huge)
	local nextPath = 0
	while true do
		if e.nest.abort or stop() then return false end
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		if now >= giveUpAt then return false end
		if now >= nextPath then
			Walker.path(w, cell)
			nextPath = now + 0.5
		end
		Walker.step(w, dt, speed)
		if Walker.cell(w) == cell and Walker.done(w) then return true end
	end
end

-- ---------------- bells ----------------
local function ringFx(bell: Bell)
	-- seen without sound: it swings, a ring of light spreads out and notes float over it
	bell.note.Text = "🔔 ♪ ♪"
	task.delay(1.6, function() if bell.note.Text == "🔔 ♪ ♪" then bell.note.Text = "" end end)
	local wave = Models.part({ size = Vector3.new(0.2, 1.5, 1.5), color = Color3.fromRGB(255, 240, 160), cf = bell.home * CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.pi / 2), shape = Enum.PartType.Cylinder, material = Enum.Material.Neon, transparency = 0.3 }, K.fx)
	wave.CanQuery, wave.CanTouch = false, false
	local tw = TweenService:Create(wave, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, 9, 9), Transparency = 1 })
	tw.Completed:Connect(function() wave:Destroy() end)
	tw:Play()
	task.spawn(function()
		local base = bell.home * CFrame.new(0, 2, 0)
		for i = 1, 6 do
			bell.part.CFrame = base * CFrame.Angles(0, 0, (if i % 2 == 0 then 1 else -1) * 0.35 * (1 - i / 7))
			task.wait(0.1)
		end
		bell.part.CFrame = base
	end)
end

local function ring(e: EchoState, bell: Bell)
	local now = os.clock()
	if not EchoRules.bellReady(Config.ECHO, bell.rungAt, now) or not EchoRules.hearsBells(e.state) then return end
	bell.rungAt = now
	bell.rings += 1
	bell.part:SetAttribute("Rung", bell.rings) -- clients play the chime
	ringFx(bell)
	e.pending = bell
end

-- the glowing fill rises while a bell refills; full = bright again. hint: Echo is warning someone, so every full bell
-- lights up clearly (steady, no blinking): "ring me!"
local function showFill(bell: Bell, hint: boolean)
	local f = EchoRules.fill(Config.ECHO, bell.rungAt, os.clock())
	local lit = hint and f >= 1
	local s = if lit then 1.5 else 0.15 + 1.05 * f
	bell.fill.Size = Vector3.new(s, s, s)
	bell.fill.Transparency = if f >= 1 then 0 else 0.35
	bell.part.Color = if lit then Color3.fromRGB(255, 230, 140) elseif f >= 1 then Color3.fromRGB(160, 230, 255) else Color3.fromRGB(150, 150, 165)
	bell.glow.Enabled = lit
end

local function showHint(e: EchoState, on: boolean)
	if e.hint == on then return end
	e.hint = on
	for _, b in e.bells do showFill(b, on) end
end

-- the cell over a bell, where it hovers and sniffs
local function overBell(bell: Bell): Vector3
	return bell.cell - Vector3.new(0, 1, 0)
end

-- sniff at a bell. Whoever stands right there (without its egg) gets a "Boop!"; a thief it touches drops the egg.
-- Returns the thief it touched, if any. Stops early when another bell rings or the field resets.
local function sniff(e: EchoState, bell: Bell): Player?
	local cfg = Config.ECHO
	local n = e.nest
	set(e, "sniff")
	say(e, "👃 sniff sniff...")
	bubble(e, "👃")
	ears(e, true)
	local at = bell.home.Position
	for _, p in K.playersInside(n) do
		local root = K.rootOf(p)
		if root and flat(root.Position - at) < cfg.boop and not K.theftOf(p) then
			K.toast(p, "Boop! 👃 Echo found you!", WARN_COLOR)
			K.nudge(p, at, n, cfg.push, "echo_boop", cfg.boopPush)
			e.pushedAt[p] = os.clock()
		end
	end
	local untilT = os.clock() + cfg.sniff
	local wiggle = 1
	while os.clock() < untilT and not e.pending and not n.abort do
		task.wait(0.15)
		wiggle = -wiggle
		e.body.CFrame = e.body.CFrame * CFrame.Angles(0, wiggle * 0.12, 0)
		for p, t in K.thefts do
			local feet = K.feetOf(p)
			if t.nest == n and K.theftOf(p) and feet and ChaseRules.caught(cfg, e.walker.pos, feet) then
				ears(e, false)
				bubble(e, "")
				return p
			end
		end
	end
	ears(e, false)
	bubble(e, "")
	return nil
end

-- fly to the pending bell (or the next one, if another rings on the way) and sniff there. Returns a touched thief.
local function answerBells(e: EchoState): Player?
	while e.pending and not e.nest.abort do
		local bell = e.pending :: Bell
		e.pending = nil
		set(e, "bell")
		say(e, "🔔 Echo flies to the bell!")
		bubble(e, "👂")
		if flyTo(e, overBell(bell), Config.ECHO.flySpeed, function() return e.pending ~= nil end) then
			local touched = sniff(e, bell)
			if touched then return touched end
		end
	end
	return nil
end

-- ---------------- chase ----------------
local CAUGHT_MSG = "Echo caught you! The egg went back 🥚 Out of the crystals ⬆️ is safe 💎"

local function chase(e: EchoState, target: Player): string
	local cfg = Config.ECHO
	local n = e.nest
	local w = e.walker
	local theft = K.thefts[target]
	if theft then theft.chased = true end
	K.chasedBy[target] = n
	target:SetAttribute("Chased", "echo") -- the goal bar says RUN UP, the arrow points up
	target:SetAttribute("ChasedBy", n.folder.Name) -- clients feel how close it is (ChasePressure)
	local char = target.Character
	local home = e.homeCell
	local function within(c: Vector3): boolean return EchoRules.within(cfg, c, home) end
	set(e, "chase")
	say(e, "")
	bubble(e, "❗", Color3.fromRGB(255, 80, 60))
	ears(e, true)
	local start = os.clock()
	local nextPath = 0
	local reached = true
	local aboveFor = 0
	local why = "abort"
	while true do
		local dt = RunService.Heartbeat:Wait()
		local now = os.clock()
		if n.abort then
			why = "abort"
			break
		end
		local feet = K.feetOf(target)
		if not feet or target.Parent == nil or target.Character ~= char or K.theftOf(target) == nil then
			why = "gone"
			break
		end
		if e.pending then
			-- a bell pulls it away (the chase clock keeps running), then it listens for the thief again
			local touched = answerBells(e)
			if touched == target then
				why = "caught"
				break
			end
			set(e, "chase")
			bubble(e, "❗", Color3.fromRGB(255, 80, 60))
			nextPath = 0
			continue
		end
		local at = feet :: Vector3
		local cell = K.cellOf(at)
		if now >= nextPath then
			reached = Walker.path(w, cell, within)
			nextPath = now + cfg.repath
		end
		local above = Walker.cell(w).Y - cell.Y
		aboveFor = if ChaseRules.outOfReach(cfg, above, reached) then aboveFor + dt else 0
		local stop = ChaseRules.giveUp(cfg, {
			gone = false, elapsed = now - start, far = ChaseRules.cells(cell, home),
			above = above, reached = reached, aboveFor = aboveFor,
		})
		if stop then
			why = stop
			break
		end
		Walker.step(w, dt, ChaseRules.speed(cfg, now - start, false))
		if ChaseRules.caught(cfg, w.pos, at) then
			why = "caught"
			break
		end
	end
	K.chasedBy[target] = nil
	if target.Parent then
		target:SetAttribute("Chased", nil)
		target:SetAttribute("ChasedBy", nil)
	end
	ears(e, false)
	bubble(e, "")
	if why == "caught" then
		K.bonk(target, w.pos + Vector3.new(0, HOVER, 0), n, CAUGHT_MSG, "echo_caught", cfg.catchPush)
	elseif why == "above" then
		K.toast(target, "You escaped! Echo never leaves the crystals 💎🎉", GREEN)
	elseif why == "time" or why == "far" then
		K.toast(target, "You escaped! 🎉", GREEN)
	end
	return why
end

-- after a chase: ❓ (if it lost you), then fly home; a field reset puts it home at once
local function goHome(e: EchoState, why: string)
	local cfg = Config.ECHO
	local n = e.nest
	if why ~= "caught" and why ~= "abort" and not n.abort then
		set(e, "confused")
		bubble(e, "❓")
		local untilT = os.clock() + cfg.confused
		while os.clock() < untilT and not n.abort do task.wait(0.1) end
		bubble(e, "")
	end
	if not n.abort then
		set(e, "return")
		flyTo(e, e.homeCell, cfg.returnSpeed, function() return false end, RETURN_MAX)
	end
	Walker.snap(e.walker, e.rest)
end

-- ---------------- at home ----------------
-- someone near the egg while Echo is home: it turns to them, ears up, the full bells light up and they read
-- "Echo hears you! Ring a bell" (the one message); after Config.ECHO.warnTime a gentle push to the chamber's edge
-- (no message of its own, just the boop), then pushRest seconds without a new push
local function listen(e: EchoState, near: { [Player]: number }, dt: number)
	local cfg = Config.ECHO
	local n = e.nest
	local now = os.clock()
	local at: { [Player]: Vector3 } = {}
	for _, p in K.playersInside(n) do
		local root = K.rootOf(p)
		if root and EchoRules.nearEgg(cfg, flat(root.Position - n.center)) then
			if EchoRules.resting(cfg, now - (e.pushedAt[p] or -math.huge)) then
				near[p] = nil -- just pushed: a moment to step away
			else
				at[p] = root.Position
				near[p] = (near[p] or 0) + dt
			end
		end
	end
	local face: Vector3? = nil
	local longest = 0
	for p, t in near do
		local pos = at[p]
		if not pos then
			near[p] = nil
		else
			local r = EchoRules.warn(cfg, t, now - (e.pushedAt[p] or -math.huge))
			if r == "push" then
				K.nudge(p, e.body.Position, n, cfg.push, "echo_boop")
				e.pushedAt[p] = now
				near[p] = nil
			elseif r == "warn" then
				if now - (e.toldAt[p] or -math.huge) >= TELL_GAP then
					e.toldAt[p] = now
					K.toast(p, HEARS_YOU, WARN_COLOR)
				end
				if t > longest then face, longest = pos, t end
			end
		end
	end
	local napping = now < e.restUntil
	if face then
		set(e, "warn")
		Walker.face(e.walker, face) -- it turns to the one it hears
		say(e, "👂 " .. HEARS_YOU, WARN_COLOR)
		bubble(e, "❓")
		ears(e, true)
		showHint(e, true)
		return
	end
	if e.state == "warn" then Walker.snap(e.walker, e.rest) end -- back to facing its egg
	showHint(e, false)
	if napping then
		set(e, "nap")
		say(e, "💤 Echo is resting...")
		bubble(e, "")
		ears(e, false)
	else
		set(e, "rest")
		say(e, "👂 Echo hears everything...")
		bubble(e, "")
		ears(e, false)
	end
end

local function runEcho(e: EchoState)
	local cfg = Config.ECHO
	local n = e.nest
	local near: { [Player]: number } = {}
	while true do
		-- home: listening
		n.busy, n.abort = false, false
		while not e.pending do
			listen(e, near, task.wait(0.1))
		end
		table.clear(near)
		showHint(e, false)
		n.busy = true
		local touched = answerBells(e)
		if n.abort then
			Walker.snap(e.walker, e.rest)
			continue
		end
		if touched then
			-- a thief came too close while it sniffed: the egg goes back, then a short rest
			K.bonk(touched, e.walker.pos, n, CAUGHT_MSG, "echo_caught", cfg.catchPush)
			local t = K.thefts[touched]
			if t then t.chased = true end
			goHome(e, "caught")
			e.restUntil = os.clock() + cfg.restAfterCatch
			continue
		end
		local thief = thiefOf(n)
		if EchoRules.afterSniff(thief ~= nil) == "alert" then
			set(e, "alert")
			say(e, "")
			bubble(e, "❓")
			task.wait(cfg.alert / 2)
			bubble(e, "❗", Color3.fromRGB(255, 80, 60))
			task.wait(cfg.alert / 2)
			local target = thiefOf(n)
			local why: string = if target then chase(e, target) else "gone"
			goHome(e, why)
			local rest: ChaseRules.Rest? = ChaseRules.restKind(why)
			if rest then e.restUntil = os.clock() + ChaseRules.sleepFor(cfg, rest, 0) end
		else
			set(e, "back")
			say(e, "🐉 Echo is coming back...")
			flyTo(e, e.homeCell, cfg.flySpeed, function() return e.pending ~= nil end, RETURN_MAX)
			if not e.pending then Walker.snap(e.walker, e.rest) end
		end
	end
end

-- ---------------- building ----------------
function Echo.build(n: Nest, kit: NestKit.Kit, at: CFrame)
	K = kit
	local d = n.def
	local function cellAt(dx: number, dz: number): CFrame
		local c = Grid.toWorld(d.ix + dx, d.iy, d.iz + dz)
		return CFrame.new(c.X, n.floorY, c.Z)
	end
	-- Echo hovers by the egg, in the cell next to it toward its crystal bed
	local restPos = Grid.toWorld(d.ix + 1, d.iy, d.iz + 1)
	local rest = CFrame.lookAt(restPos, Vector3.new(n.center.X, restPos.Y, n.center.Z))
	local model, earParts = Models.echo(rest)
	model.Parent = n.folder
	local body = model.PrimaryPart :: BasePart
	local bubbleGui = Models.label(body, "", Color3.new(1, 1, 1), 3, 44)
	bubbleGui.MaxDistance = 60
	-- its crystal bed in the fourth corner
	for k = 1, 4 do
		local a = k * 1.6
		local shard = Models.part({ size = Vector3.new(0.6, 1.4 + k * 0.3, 0.6), color = Config.CRYSTAL.glowColor:Lerp(Color3.new(1, 1, 1), k * 0.12), cf = cellAt(2, 2) * CFrame.new(math.cos(a) * 1.1, 0.7 + k * 0.15, math.sin(a) * 1.1) * CFrame.Angles(math.sin(a) * 0.3, 0, math.cos(a) * 0.3), material = Enum.Material.Neon }, n.folder)
		shard.CanTouch = false
	end
	local e: EchoState = {
		nest = n, state = "", model = model, body = body, ears = earParts, earSize = earParts[1].Size,
		bubble = bubbleGui:FindFirstChild("Text") :: TextLabel, rest = rest,
		homeCell = Vector3.new(d.ix + 1, d.iy, d.iz + 1), walker = Walker.new(model, HOVER, K.isAir, true),
		bells = {}, pending = nil, restUntil = 0, hint = false, pushedAt = {}, toldAt = {},
	}
	for _, cell in NestShape.bells(d) do
		local home = cellAt(cell.X - d.ix, cell.Z - d.iz)
		local part, fill = Models.bell(n.folder, home)
		local glow = Instance.new("Highlight") -- lights up while Echo warns someone (showFill)
		glow.Adornee = part
		glow.FillColor = Color3.fromRGB(255, 230, 140)
		glow.FillTransparency = 0.5
		glow.OutlineColor = Color3.new(1, 1, 1)
		glow.OutlineTransparency = 0
		glow.DepthMode = Enum.HighlightDepthMode.Occluded
		glow.Enabled = false
		glow.Parent = part
		local noteGui = Models.label(part, "", Color3.fromRGB(255, 240, 160), 2.2, 30)
		noteGui.MaxDistance = 50
		local bell: Bell = { part = part, fill = fill, glow = glow, home = home, cell = cell, rungAt = nil, rings = 0, note = noteGui:FindFirstChild("Text") :: TextLabel }
		table.insert(e.bells, bell)
		part.Touched:Connect(function(hit: BasePart)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then ring(e, bell) end
		end)
	end
	echoes[n] = e
	Players.PlayerRemoving:Connect(function(p)
		e.pushedAt[p] = nil
		e.toldAt[p] = nil
	end)
	set(e, "rest")
	-- bells refill (and a field reset fills them at once)
	task.spawn(function()
		while true do
			task.wait(0.2)
			if n.abort then
				for _, b in e.bells do b.rungAt = nil end
				e.pending = nil
			end
			for _, b in e.bells do showFill(b, e.hint) end
		end
	end)
	task.spawn(runEcho, e)
end

-- the egg can be taken only while Echo is away at a bell
function Echo.canTake(n: Nest, _player: Player): string?
	local e = echoes[n]
	if e and EchoRules.canTake(e.state) then return nil end
	return "Echo is right there! Ring a bell 🔔"
end

return Echo
