--!strict
-- Hidden nests in the dig field. Each nest is a small puzzle:
--   badger: it sleeps, then opens its eyes. Move inside the nest while it looks and it pushes you out; carry its
--     egg and it chases you through the tunnels until it touches you (the egg goes back) or gives up.
--     It cannot climb ladders. (patience, timing, space)
--   mole gate: lights flash a color pattern; step on the pads in the same order to open the cage. (memory)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
local Data = require(script.Parent.Data)
local Dig = require(script.Parent.Dig)
local Goals = require(script.Parent.Goals)
local Guard = script.Parent.Parent.Guard
local Walker = require(Guard.Walker)
local ChaseRules = require(Guard.ChaseRules)

local B = Config.BLOCK
local Nests = {}

export type Nest = {
	index: number, def: Config.NestDef, center: Vector3, floorY: number, folder: Folder,
	egg: Model, prompt: ProximityPrompt, present: boolean, respawnAt: number,
	open: boolean, -- for mole gates: the cage is open
	cage: { BasePart }, pads: { BasePart }, label: TextLabel,
	busy: boolean, abort: boolean, -- badger: chasing or walking home; a field reset sends it home at once
}
local nests: { Nest } = {}
-- who carries which nest's egg; chased: this theft already had its one chase
type Theft = { nest: Nest, chased: boolean }
local thefts: { [Player]: Theft } = {}
local chasedBy: { [Player]: Nest } = {} -- one badger chases one player, and a player is chased by one badger
local takeHandler: (Player, Nest) -> () = function() end
local caughtHandler: (Player, Nest) -> () = function() end
function Nests.onTake(fn: (Player, Nest) -> ()) takeHandler = fn end
function Nests.onCaught(fn: (Player, Nest) -> ()) caughtHandler = fn end

local fx = Instance.new("Folder")
fx.Name = "FX"
fx.Parent = workspace

local function chamberCells(d: Config.NestDef): { Vector3 }
	local list = {}
	for y = d.iy - 1, d.iy do
		for z = d.iz - 1, d.iz + 1 do
			for x = d.ix - 1, d.ix + 1 do table.insert(list, Vector3.new(x, y, z)) end
		end
	end
	return list
end

-- the chamber (3x3 cells, 2 high) plus a small margin; a tunnel behind a full wall is always outside
local function isInside(n: Nest, pos: Vector3): boolean
	local d = pos - n.center
	return math.abs(d.X) < B * 1.5 + 1.5 and math.abs(d.Z) < B * 1.5 + 1.5 and pos.Y > n.floorY - 2 and pos.Y < n.floorY + B * 2 + 2
end

local function rootOf(player: Player): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function playersInside(n: Nest): { Player }
	local list = {}
	for _, p in Players:GetPlayers() do
		local root = rootOf(p)
		if root and isInside(n, root.Position) then table.insert(list, p) end
	end
	return list
end

-- knock a player away from a point. msg: a toast (nil: none); cue: the sound they hear
-- ("caught" by the badger, "wrong" order at a mole gate)
local function push(player: Player, from: Vector3, msg: string?, cue: string): boolean
	local root = rootOf(player)
	if not root then return false end
	local away = (root.Position - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
	root.AssemblyLinearVelocity = away * Config.BADGER.push + Vector3.new(0, 45, 0)
	if msg then Goals.toast(player, msg, Color3.fromRGB(255, 120, 100)) end
	Net.get("Fx"):FireClient(player, cue)
	return true
end

-- pushed, and a carried egg goes back to its nest (Eggs tells the player)
local function bonk(player: Player, from: Vector3, n: Nest, msg: string?, cue: string)
	if push(player, from, msg, cue) then caughtHandler(player, n) end
end

-- the theft this player is carrying right now (nil once the egg is delivered, dropped or gone)
local function theftOf(player: Player): Theft?
	local t = thefts[player]
	if t and player.Parent and player:GetAttribute("Carrying") ~= nil then return t end
	return nil
end

-- where the player's feet are (nil: no character, or dead), and the cell just above them
local function feetOf(player: Player): Vector3?
	local char = player.Character
	local root = rootOf(player)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then return nil end
	local legs = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight else 2
	return root.Position - Vector3.new(0, legs + root.Size.Y / 2, 0)
end
local function cellOf(p: Vector3): Vector3
	local ix, iy, iz = Grid.fromWorld(p + Vector3.new(0, 1, 0))
	return Vector3.new(ix, iy, iz)
end

function Nests.setEggVisible(n: Nest, on: boolean)
	n.present = on
	n.folder:SetAttribute("HasEgg", on)
	for _, p in n.egg:GetDescendants() do
		if p:IsA("BasePart") then p.Transparency = on and 0 or 1 end
	end
	n.prompt.Enabled = on and (n.def.kind ~= "mole" or n.open)
end

-- an egg goes back into its nest (dropped, or its carrier left)
function Nests.returnEgg(n: Nest)
	Nests.setEggVisible(n, true)
	n.respawnAt = 0
end

-- player: who took it (the badger may chase them once for this theft)
function Nests.eggTaken(n: Nest, player: Player?)
	Nests.setEggVisible(n, false)
	n.respawnAt = os.clock() + Config.EGG_RESPAWN
	if player then thefts[player] = { nest = n, chased = false } end
end

local function setCage(n: Nest, open: boolean)
	n.open = open
	n.folder:SetAttribute("Open", open) -- clients play the "open" sound
	for _, w in n.cage do
		w.Transparency = open and 1 or 0.45
		w.CanCollide = not open
	end
	n.prompt.Enabled = n.present and (n.def.kind ~= "mole" or open)
end

-- the badger's state is the nest's "Badger" attribute (sleep, waking, awake, chase, confused, return):
-- clients play its sounds from it. "waking" starts cfg.warn seconds before the eyes open, so the wake-up sound is
-- always heard first; "chase" plays it again, so you hear it start running.
-- Without sound it is just as clear: it wiggles, squints and shows a big ❗ before its eyes open; chasing it looks
-- angry with a ❗ over its head, and when it gives up a ❓.
type Badger = { model: Model, body: BasePart, lids: BasePart, eyes: BasePart, brows: { Part }, bubble: TextLabel, rest: CFrame }
local EYES = Color3.fromRGB(255, 240, 120)
local ANGRY_EYES = Color3.fromRGB(255, 70, 50)
local BODY_HEIGHT = 1.5 -- the body's center above the floor
local RETURN_MAX = 8 -- seconds walking home before it just appears there

local function angry(b: Badger, on: boolean)
	b.eyes.Color = if on then ANGRY_EYES else EYES
	for _, brow in b.brows do brow.Transparency = if on then 0 else 1 end
end

local function nestCell(n: Nest): Vector3
	return Vector3.new(n.def.ix, n.def.iy, n.def.iz)
end

-- the egg was stolen while it slept: the thief, if near enough and outside the nest (inside, standing still is safe)
local function thiefNearby(n: Nest): Player?
	for p, t in thefts do
		local feet = feetOf(p)
		local root = rootOf(p)
		if t.nest == n and not t.chased and not chasedBy[p] and theftOf(p) and feet and root then
			if not isInside(n, root.Position) and ChaseRules.cells(cellOf(feet), nestCell(n)) <= Config.BADGER.leash then
				return p
			end
		end
	end
	return nil
end

-- chase one egg carrier until it touches them, they get away or the field resets. Returns why it stopped.
local function chase(n: Nest, b: Badger, walker: Walker.Walker, target: Player): string
	local cfg = Config.BADGER
	local theft = thefts[target]
	if theft then theft.chased = true end
	chasedBy[target] = n
	target:SetAttribute("Chased", true) -- the goal bar says RUN
	local char = target.Character
	local d = Data.get(target)
	local firstEgg = d ~= nil and d.hatched == 0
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
		local feet = feetOf(target)
		if n.abort then
			why = "abort"
			break
		end
		if not feet or target.Parent == nil or target.Character ~= char or theftOf(target) == nil then
			why = "gone"
			break
		end
		local at = feet :: Vector3
		if now < runAt then
			Walker.face(walker, at) -- ❗: it looks at you, you get a head start
		else
			local cell = cellOf(at)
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
	chasedBy[target] = nil
	if target.Parent then target:SetAttribute("Chased", nil) end
	angry(b, false)
	b.bubble.Text = ""
	if why == "caught" then
		bonk(target, walker.pos, n, nil, "caught") -- Eggs says the egg went back to the nest
	elseif why == "time" or why == "far" or why == "above" then
		-- why it worked: up a ladder it cannot follow, or it gave up
		local text = if why == "above" then "You escaped! Badgers can't climb ladders 🪜🎉" else "You escaped! 🎉"
		Goals.toast(target, text, Color3.fromRGB(140, 255, 150))
	end
	return why
end

-- after a chase: ❓ (if it lost you), then walk home; a field reset puts it home at once
local function goHome(n: Nest, b: Badger, walker: Walker.Walker, why: string)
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
		local homeCell = cellOf(b.rest.Position - Vector3.new(0, BODY_HEIGHT, 0))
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

local function runBadger(n: Nest, b: Badger)
	local cfg = Config.BADGER
	local rest = b.rest
	local eyeSize = b.eyes.Size
	local walker = Walker.new(b.model, BODY_HEIGHT, Dig.isAir)
	local afterChase = false -- the next sleep is a long one: a calm moment after a chase
	local cap = n.label:FindFirstChildOfClass("UITextSizeConstraint")
	local function say(text: string, color: Color3, size: number)
		n.label.Text = text
		n.label.TextColor3 = color
		if cap then cap.MaxTextSize = size end
	end
	while true do
		-- asleep
		n.folder:SetAttribute("Badger", "sleep")
		b.lids.Transparency, b.eyes.Transparency = 0, 1
		b.eyes.Size = eyeSize
		b.body.CFrame = rest
		say("💤 Zzz...", Color3.fromRGB(190, 220, 255), 24)
		task.wait(ChaseRules.sleepFor(cfg, afterChase, math.random()))
		afterChase = false
		-- waking up: heard now, and seen (wiggle, squinting eyes, big ❗)
		n.folder:SetAttribute("Badger", "waking")
		say("❗ waking up...", Color3.fromRGB(255, 160, 40), 34)
		b.lids.Transparency, b.eyes.Transparency = 1, 0
		b.eyes.Size = Vector3.new(eyeSize.X, 0.16, eyeSize.Z)
		local wakeEnd = os.clock() + cfg.warn
		local side = 1
		while os.clock() < wakeEnd do
			b.body.CFrame = rest * CFrame.Angles(0, 0, side * math.rad(5))
			side = -side
			task.wait(0.15)
		end
		b.body.CFrame = rest
		-- awake: who moves inside is pushed out, an egg carrier is chased
		n.folder:SetAttribute("Badger", "awake")
		b.eyes.Size = eyeSize
		say("👀 FREEZE!", Color3.fromRGB(255, 110, 90), 30)
		local untilT = os.clock() + cfg.awakeMin + math.random() * (cfg.awakeMax - cfg.awakeMin)
		local target = thiefNearby(n) -- its egg is gone and the thief is near: one chase per theft
		if not target then task.wait(cfg.react) end -- a moment to react
		while not target and os.clock() < untilT do
			local movers: { ChaseRules.Mover } = {}
			for _, p in playersInside(n) do
				local root = rootOf(p) :: BasePart
				local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if v.Magnitude > cfg.moveTolerance then
					local theft = theftOf(p)
					local chasable = theft ~= nil and not theft.chased and not chasedBy[p]
					table.insert(movers, { player = p, carrying = theft ~= nil, chasable = chasable, dist = (root.Position - b.body.Position).Magnitude })
				end
			end
			local pick, pushed = ChaseRules.pick(movers)
			for _, m in pushed do push(m.player, b.body.Position, "The badger saw you move! FREEZE when its eyes open 👀", "caught") end
			if pick then
				target = pick.player
			else
				task.wait(0.1)
			end
		end
		if target then
			n.busy, n.abort = true, false
			local why = chase(n, b, walker, target)
			goHome(n, b, walker, why)
			afterChase = true
			n.busy, n.abort = false, false
		end
	end
end

local PAD_COLORS = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(80, 150, 255), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 220, 110) }
local function runMoleGate(n: Nest, mole: Model)
	local cfg = Config.MOLE
	local pressed: { number } = {}
	local seq: { number } = {}
	local state = "idle"
	local function light(i: number, on: boolean)
		local pad = n.pads[i]
		pad.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		pad.Color = on and PAD_COLORS[i]:Lerp(Color3.new(1, 1, 1), 0.3) or PAD_COLORS[i]:Lerp(Color3.new(0, 0, 0), 0.35)
		pad:SetAttribute("Lit", on) -- clients play this pad's note
	end
	for i, pad in n.pads do
		light(i, false)
		local debounce = 0
		pad.Touched:Connect(function(hit)
			if state ~= "input" or os.clock() < debounce then return end
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if not player then return end
			debounce = os.clock() + 0.6
			table.insert(pressed, i)
			light(i, true)
			task.delay(0.3, light, i, false)
			if seq[#pressed] ~= i then
				state = "wrong"
				local molePos = (mole.PrimaryPart :: BasePart).Position
				mole:PivotTo(mole:GetPivot() + Vector3.new(0, 2, 0))
				for _, p in playersInside(n) do bonk(p, molePos, n, "Oops, wrong order! Watch the lights again 👀", "wrong") end
				task.delay(0.6, function() mole:PivotTo(mole:GetPivot() - Vector3.new(0, 2, 0)) end)
			elseif #pressed == #seq then
				state = "solved"
			end
		end)
	end
	while true do
		task.wait(0.3)
		if state == "solved" then
			n.label.Text = "🔓 OPEN! Grab the egg!"
			n.label.TextColor3 = Color3.fromRGB(120, 255, 140)
			setCage(n, true)
			local t = os.clock() + cfg.open
			while os.clock() < t and n.present do task.wait(0.3) end
			if not n.present then
				-- wait until the egg is back before closing the cage again
				while not n.present do task.wait(0.5) end
			end
			setCage(n, false)
			state = "idle"
		elseif state == "wrong" then
			task.wait(1.5)
			state = "idle"
		elseif state == "idle" then
			n.label.Text = "🔒 Watch the lights, then step on them in order!"
			n.label.TextColor3 = Color3.fromRGB(255, 230, 150)
			if n.present and #playersInside(n) > 0 then
				state = "show"
				table.clear(pressed); table.clear(seq)
				for _ = 1, cfg.seqLength do table.insert(seq, math.random(1, 4)) end
				task.wait(0.8)
				for _, i in seq do
					light(i, true)
					task.wait(cfg.flash)
					light(i, false)
					task.wait(0.2)
				end
				n.label.Text = "👣 Your turn! Step on the pads in the same order"
				state = "input"
			end
		end
	end
end

local function buildNest(i: number, d: Config.NestDef): Nest
	local center = Grid.toWorld(d.ix, d.iy, d.iz)
	local floorY = center.Y - B / 2
	local at = CFrame.new(center.X, floorY, center.Z)
	local folder = Instance.new("Folder")
	folder.Name = `Nest{i}`
	folder.Parent = workspace
	local egg = Models.egg(d.egg, at * CFrame.new(0, 2, 0))
	egg.Parent = folder
	Models.nestRing(folder, at, Color3.fromRGB(160, 110, 60))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Take Egg"
	prompt.ObjectText = Config.EGGS[d.egg].name
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 9
	-- line of sight from the camera: a wall or the chamber floor hides the prompt (nest parts don't block, see below)
	prompt.RequiresLineOfSight = true
	local promptAt = Instance.new("Attachment")
	promptAt.Parent = egg.PrimaryPart
	prompt.Parent = promptAt
	-- a light beam up to the surface shows where the nest is
	local beam = Models.part({ size = Vector3.new(1.2, 90, 1.2), color = Config.EGGS[d.egg].color, cf = at * CFrame.new(0, 45, 0), material = Enum.Material.Neon, transparency = 0.7 }, fx)
	beam.CanQuery, beam.CanTouch = false, false
	local labelPart = Models.part({ size = Vector3.new(1, 1, 1), color = Color3.new(1, 1, 1), cf = at * CFrame.new(0, 6.5, 0), transparency = 1 }, folder)
	labelPart.CanQuery = false
	local gui = Models.label(labelPart, "", Color3.new(1, 1, 1), 0, 24)
	gui.MaxDistance = 40
	local n: Nest = { index = i, def = d, center = center, floorY = floorY, folder = folder, egg = egg, prompt = prompt, present = true, respawnAt = 0, open = d.kind ~= "mole", cage = {}, pads = {}, label = gui:FindFirstChild("Text") :: TextLabel, busy = false, abort = false }
	if d.kind == "badger" then
		local rest = at * CFrame.new(3.6, BODY_HEIGHT, 3.6) * CFrame.Angles(0, math.rad(45), 0)
		local badger, lids, eyes, brows = Models.badger(rest)
		badger.Parent = folder
		local body = badger.PrimaryPart :: BasePart
		local bubble = Models.label(body, "", Color3.new(1, 1, 1), 4, 48)
		bubble.MaxDistance = 60
		local b: Badger = { model = badger, body = body, lids = lids, eyes = eyes, brows = brows, bubble = bubble:FindFirstChild("Text") :: TextLabel, rest = rest }
		task.spawn(runBadger, n, b)
	else
		for k, off in { Vector3.new(0, 0, 2.4), Vector3.new(0, 0, -2.4), Vector3.new(2.4, 0, 0), Vector3.new(-2.4, 0, 0) } do
			local size = if k <= 2 then Vector3.new(5, 5, 0.3) else Vector3.new(0.3, 5, 5)
			local w = Models.part({ size = size, color = Color3.fromRGB(190, 235, 255), cf = at * CFrame.new(off + Vector3.new(0, 2.5, 0)), material = Enum.Material.Glass, transparency = 0.45, collide = true }, folder)
			table.insert(n.cage, w)
		end
		for k, off in { Vector3.new(-4, 0, -4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, 4) } do
			local pad = Models.part({ size = Vector3.new(3, 0.4, 3), color = PAD_COLORS[k], cf = at * CFrame.new(off + Vector3.new(0, 0.2, 0)), collide = false }, folder)
			pad.CanTouch = true
			pad.Name = `Pad{k}`
			pad:SetAttribute("Note", k) -- which tone (Config.MOLE.notes)
			table.insert(n.pads, pad)
		end
		local mole = Models.mole(at * CFrame.new(0, 1, 4.6) * CFrame.Angles(0, math.pi, 0))
		mole.Parent = folder
		task.spawn(runMoleGate, n, mole)
	end
	-- nest props never block the prompt's line of sight (CanQuery is ignored while a part collides, e.g. a closed cage)
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then p.CanQuery = false end
	end
	folder:SetAttribute("HasEgg", true)
	return n
end

-- chambers must be reserved before the field is built
function Nests.reserveChambers()
	for _, d in Config.NESTS do Dig.reserve(chamberCells(d)) end
end

function Nests.start()
	for i, d in Config.NESTS do
		local n = buildNest(i, d)
		table.insert(nests, n)
		n.prompt.Triggered:Connect(function(player)
			if not n.present then return end
			local root = rootOf(player)
			if not root or not isInside(n, root.Position) then
				Goals.toast(player, "Go inside the nest to take the egg! 🕳️")
				return
			end
			takeHandler(player, n)
		end)
	end
	Dig.onReset(function()
		for _, n in nests do
			Nests.returnEgg(n)
			if n.busy then n.abort = true end -- a chasing badger goes home at once
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		thefts[p] = nil
		chasedBy[p] = nil
	end)
	-- respawn eggs and notice players arriving in a nest
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, n in nests do
				if not n.present and n.respawnAt > 0 and os.clock() >= n.respawnAt then Nests.returnEgg(n) end
				for _, p in playersInside(n) do Goals.done(p, 2) end
			end
		end
	end)
end

return Nests
