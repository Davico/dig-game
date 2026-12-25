--!strict
-- Hidden nests in the dig field: the egg, its light beam, the prompt and who carries which egg.
-- Each nest is a small puzzle run by its guard (server/Guard): Badger (patience), MoleGate (memory) and
-- Echo (patience and space).
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
local NestShape = require(Shared.NestShape)
local TrapRules = require(Shared.TrapRules)
local EggFloor = require(Shared.EggFloor)
local Data = require(script.Parent.Data)
local Dig = require(script.Parent.Dig)
local Goals = require(script.Parent.Goals)
local Plots = require(script.Parent.Plots)
local Guard = script.Parent.Parent.Guard
local NestKit = require(Guard.NestKit)
local EchoRules = require(Guard.EchoRules)
local HomeChase = require(Guard.HomeChase)
local HomeChaseRules = require(Guard.HomeChaseRules)

local GUARDS: { [string]: NestKit.Guard } = {
	badger = require(Guard.Badger) :: NestKit.Guard,
	mole = require(Guard.MoleGate) :: NestKit.Guard,
	echo = require(Guard.Echo) :: NestKit.Guard,
}

local B = Config.BLOCK
local Nests = {}

export type Nest = NestKit.Nest
type Theft = NestKit.Theft
local nests: { Nest } = {}
local thefts: { [Player]: Theft } = {}
local chasedBy: { [Player]: Nest } = {}
local takeHandler: (Player, Nest) -> () = function() end
-- returns true if the player dropped a carried egg (and was told so)
local caughtHandler: (Player, Nest, string?) -> boolean = function() return false end
function Nests.onTake(fn: (Player, Nest) -> ()) takeHandler = fn end
function Nests.onCaught(fn: (Player, Nest, string?) -> boolean) caughtHandler = fn end

local fx = Instance.new("Folder")
fx.Name = "FX"
fx.Parent = workspace

-- the chamber (its size depends on the kind) plus a small margin; a tunnel behind a full wall is always outside
local function isInside(n: Nest, pos: Vector3): boolean
	return NestShape.inside(n.def, n.center, n.floorY, pos)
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
-- ("caught" by a guard, "wrong" order at a mole gate); power: studs/s sideways (default Config.BADGER.push),
-- the hop up grows with it
local LIFT = 45 -- studs/s up at Config.BADGER.push
local function push(player: Player, from: Vector3, msg: string?, cue: string, power: number?): boolean
	local root = rootOf(player)
	if not root then return false end
	local away = (root.Position - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
	local strength = power or Config.BADGER.push
	root.AssemblyLinearVelocity = away * strength + Vector3.new(0, LIFT * strength / Config.BADGER.push, 0)
	if msg then Goals.toast(player, msg, Color3.fromRGB(255, 120, 100)) end
	Net.get("Fx"):FireClient(player, cue)
	return true
end

-- a gentle push: the player slides sideways (never up), away from a point, to the chamber's edge and not past it
-- (maxDist: a shorter slide). speed: studs/s. A short LinearVelocity does it, then goes away.
local NUDGE_FORCE = 100000
local function nudge(player: Player, from: Vector3, n: Nest, speed: number, cue: string, maxDist: number?): boolean
	local root = rootOf(player)
	if not root then return false end
	local s = NestShape.of(n.def.kind)
	local dir, dist = EchoRules.pushPath(from, root.Position, n.center, B * (s.half + 0.5), maxDist)
	if dist > 0.2 and speed > 0 then
		local old = root:FindFirstChild("Nudge")
		if old then old:Destroy() end
		local att = Instance.new("Attachment")
		att.Name = "Nudge"
		att.Parent = root
		local lv = Instance.new("LinearVelocity")
		lv.Attachment0 = att
		lv.RelativeTo = Enum.ActuatorRelativeTo.World
		lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane -- sideways only: falling still works
		lv.PrimaryTangentAxis = Vector3.new(1, 0, 0)
		lv.SecondaryTangentAxis = Vector3.new(0, 0, 1)
		lv.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
		lv.MaxForce = NUDGE_FORCE
		lv.Parent = att
		task.delay(dist / speed, function() att:Destroy() end)
	end
	Net.get("Fx"):FireClient(player, cue)
	return true
end

-- pushed, and a carried egg goes back to its nest. One message: msg, or Eggs' "You dropped the egg!"
local function bonk(player: Player, from: Vector3, n: Nest, msg: string?, cue: string, power: number?)
	if push(player, from, nil, cue, power) and not caughtHandler(player, n, msg) and msg then
		Goals.toast(player, msg, Color3.fromRGB(255, 120, 100))
	end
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

-- a first touch in the "chase home" probe: a little bump, a moment without walking, and the egg stays
local function stumble(player: Player, from: Vector3)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	push(player, from, nil, "caught", 22)
	hum.WalkSpeed = 0
	task.delay(Config.CHASE_HOME.stumble, function()
		if hum.Parent then hum.WalkSpeed = if player:GetAttribute("Carrying") ~= nil then Config.CARRY_SPEED else 16 end
	end)
end

local kit: NestKit.Kit = {
	fx = fx,
	thefts = thefts,
	chasedBy = chasedBy,
	isInside = isInside,
	rootOf = rootOf,
	feetOf = feetOf,
	cellOf = cellOf,
	playersInside = playersInside,
	push = push,
	nudge = nudge,
	bonk = bonk,
	theftOf = theftOf,
	toast = Goals.toast,
	firstEgg = function(player: Player): boolean
		local d = Data.get(player)
		return d ~= nil and d.hatched == 0
	end,
	eggsHome = function(player: Player): number
		local d = Data.get(player)
		if not d then return 0 end
		local n = d.hatched
		for _ in d.incubators do n += 1 end
		return n
	end,
	tipSeen = function(player: Player, name: string): boolean
		local d = Data.get(player)
		return d == nil or d.tips[name] == true
	end,
	markTip = function(player: Player, name: string)
		local d = Data.get(player)
		if d then d.tips[name] = true end
	end,
	isAir = Dig.isAir,
	isLadder = Dig.isLadder,
	onOwnPlot = function(player: Player): boolean
		local plot = Plots.get(player)
		local root = rootOf(player)
		return plot ~= nil and root ~= nil and Plots.isOnPlot(plot, root.Position)
	end,
	onAnyPlot = function(player: Player): boolean
		local root = rootOf(player)
		return root ~= nil and Plots.onAnyPlot(root.Position)
	end,
	plotCenter = function(player: Player): Vector3?
		local plot = Plots.get(player)
		return plot and plot.cf.Position
	end,
	stumble = stumble,
	onBreak = Dig.onBreak,
	breakBlock = Dig.breakFor,
}

-- the "chase home" probe: a badger's egg shows its rarity floor before you take it (EggFloor): "💎 Rare+" over it in
-- that rarity's color, a soft light and an outline. The nest's "Floor" attribute keeps it (the badger runs a little
-- faster for rarer eggs; the carried egg takes it along to the incubator).
type FloorView = { label: BillboardGui, text: TextLabel, light: PointLight, outline: Highlight }
local floorViews: { [Nest]: FloorView } = {}
local FLOOR_LIGHT: { [string]: number } = { common = 0.4, rare = 1.4, epic = 2.4 }

local function hasFloor(n: Nest): boolean
	return Config.CHASE_HOME.on and n.def.kind == "badger"
end

local function showFloor(n: Nest, on: boolean)
	local v = floorViews[n]
	if not v then return end
	v.label.Enabled = on
	v.light.Enabled = on
	v.outline.Enabled = on
end

-- show this floor over the nest: "🦡🦡 💎 Rare+" (one badger per level: how hard the chase is)
local function setFloor(n: Nest, floor: string)
	if not hasFloor(n) then return end
	local v = floorViews[n]
	if not v then
		local core = n.egg.PrimaryPart :: BasePart
		local label = Models.label(core, "", Color3.new(1, 1, 1), 2.6, 30)
		label.MaxDistance = 45
		local light = Instance.new("PointLight")
		light.Range = 10
		light.Shadows = false
		light.Parent = core
		local outline = Instance.new("Highlight")
		outline.DepthMode = Enum.HighlightDepthMode.Occluded -- never through walls: the beam shows where it is
		outline.FillTransparency = 0.75
		outline.OutlineTransparency = 0.1
		outline.Adornee = n.egg
		outline.Parent = n.egg
		v = { label = label, text = label:FindFirstChild("Text") :: TextLabel, light = light, outline = outline }
		floorViews[n] = v
	end
	local view = v :: FloorView
	local color = Color3.new(1, 1, 1)
	for _, r in Config.RARITIES do
		if r.id == floor then color = r.color end
	end
	n.folder:SetAttribute("Floor", floor)
	view.text.Text = HomeChaseRules.badgers(Config.CHASE_HOME, floor) .. " " .. EggFloor.label(Config.RARITIES :: any, floor)
	view.text.TextColor3 = color
	view.light.Color = color
	view.light.Brightness = FLOOR_LIGHT[floor] or 0.4
	view.outline.FillColor = color
	view.outline.OutlineColor = color
end

-- a new egg: a new floor
local function rollFloor(n: Nest)
	if hasFloor(n) then setFloor(n, EggFloor.pick(Config.CHASE_HOME.tierWeights, math.random())) end
end

-- the dev command /egg rare: the nearest badger nest to a point gets this floor and its egg back. false: no such nest
function Nests.forceFloor(at: Vector3, floor: string): boolean
	local best: Nest? = nil
	for _, n in nests do
		if hasFloor(n) and not n.busy and (not best or (n.center - at).Magnitude < ((best :: Nest).center - at).Magnitude) then best = n end
	end
	if not best then return false end
	local n = best :: Nest
	setFloor(n, floor)
	local carried = false
	for p, t in thefts do
		if t.nest == n and theftOf(p) then carried = true end
	end
	if not n.present and not carried then Nests.setEggVisible(n, true) end
	n.respawnAt = 0
	return true
end

function Nests.setEggVisible(n: Nest, on: boolean)
	n.present = on
	n.folder:SetAttribute("HasEgg", on)
	for _, p in n.egg:GetDescendants() do
		if p:IsA("BasePart") then p.Transparency = on and 0 or 1 end
	end
	n.prompt.Enabled = on and n.open
	showFloor(n, on)
end

-- an egg goes back into its nest (dropped, or its carrier left: the same egg). fresh: a new egg (respawn, field
-- reset), with a new rarity floor
function Nests.returnEgg(n: Nest, fresh: boolean?)
	if fresh then rollFloor(n) end
	Nests.setEggVisible(n, true)
	n.respawnAt = 0
end

-- player: who took it (the guard may chase them once for this theft)
function Nests.eggTaken(n: Nest, player: Player?)
	Nests.setEggVisible(n, false)
	n.respawnAt = os.clock() + Config.EGG_RESPAWN
	if player then thefts[player] = { nest = n, chased = false, at = os.clock() } end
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
	-- a light beam up to the surface (and well above it) shows where the nest is, however deep
	local beamLength = -floorY + 45
	local beam = Models.part({ size = Vector3.new(1.2, beamLength, 1.2), color = Config.EGGS[d.egg].color, cf = at * CFrame.new(0, beamLength / 2, 0), material = Enum.Material.Neon, transparency = 0.7 }, fx)
	beam.CanQuery, beam.CanTouch = false, false
	local labelPart = Models.part({ size = Vector3.new(1, 1, 1), color = Color3.new(1, 1, 1), cf = at * CFrame.new(0, 6.5, 0), transparency = 1 }, folder)
	labelPart.CanQuery = false
	local gui = Models.label(labelPart, "", Color3.new(1, 1, 1), 0, 24)
	gui.MaxDistance = 40
	local n: Nest = { index = i, def = d, center = center, floorY = floorY, folder = folder, egg = egg, prompt = prompt, present = true, respawnAt = 0, open = true, cage = {}, pads = {}, label = gui:FindFirstChild("Text") :: TextLabel, busy = false, abort = false }
	GUARDS[d.kind].build(n, kit, at)
	-- nest props never block the prompt's line of sight (CanQuery is ignored while a part collides, e.g. a closed cage)
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then p.CanQuery = false end
	end
	folder:SetAttribute("HasEgg", true)
	return n
end

-- chambers must be reserved before the field is built; no ladder ever goes where an egg or a bell stands
function Nests.reserveChambers()
	for _, d in Config.NESTS do
		Dig.reserve(NestShape.cells(d))
		Dig.noLadders(NestShape.noLadder(d))
	end
end

-- the TRAP button (the "chase home" probe): dig the floor block the player just ran over, once per trapCooldown.
-- The server picks the block; the client only says "now". Breaking it makes it a trap (HomeChase listens to Dig).
local trapReady: { [Player]: number } = {}
local function onTrap(player: Player)
	local cfg = Config.CHASE_HOME
	local now = os.clock()
	if not cfg.on or now < (trapReady[player] or 0) or not HomeChase.chaseOf(player) then return end
	local feet = feetOf(player)
	if not feet then return end
	local cell = TrapRules.pick(HomeChase.trailOf(player), feet, function(x: number, y: number, z: number): boolean
		return not Dig.isAir(x, y, z) and (y == 0 or Dig.isAir(x, y - 1, z))
	end)
	if cell and Dig.breakFor(player, cell.X, cell.Y, cell.Z) then
		trapReady[player] = now + cfg.trapCooldown
		Net.get("Trap"):FireClient(player, cfg.trapCooldown, cell.X, cell.Y, cell.Z) -- the client shows it breaking
	else
		Net.get("Trap"):FireClient(player, 0) -- nothing to dig here (the client shows it)
	end
end

function Nests.start()
	for i, d in Config.NESTS do
		local n = buildNest(i, d)
		table.insert(nests, n)
		rollFloor(n)
		n.prompt.Triggered:Connect(function(player)
			if not n.present then return end
			local root = rootOf(player)
			if not root or not isInside(n, root.Position) then
				Goals.toast(player, "Go inside the nest to take the egg! 🕳️")
				return
			end
			local canTake = GUARDS[d.kind].canTake
			local refusal = canTake and canTake(n, player)
			if refusal then
				Goals.toast(player, refusal, Color3.fromRGB(255, 200, 120))
				return
			end
			takeHandler(player, n)
		end)
	end
	Dig.onReset(function()
		for _, n in nests do
			Nests.returnEgg(n, true)
			if n.busy then n.abort = true end -- a chasing guard goes home at once
		end
	end)
	Net.get("Trap").OnServerEvent:Connect(onTrap)
	Players.PlayerRemoving:Connect(function(p)
		thefts[p] = nil
		chasedBy[p] = nil
		trapReady[p] = nil
	end)
	-- respawn eggs and notice players arriving in a nest
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, n in nests do
				if not n.present and n.respawnAt > 0 and os.clock() >= n.respawnAt then Nests.returnEgg(n, true) end
				for _, p in playersInside(n) do Goals.done(p, 2) end
			end
		end
	end)
end

return Nests
