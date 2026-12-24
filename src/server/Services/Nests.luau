--!strict
-- Hidden nests in the dig field. Each nest is a small puzzle:
--   badger: it sleeps, then opens its eyes. Move while it looks and it bonks you out. (patience, timing)
--   mole gate: lights flash a color pattern; step on the pads in the same order to open the cage. (memory)
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local Models = require(script.Parent.Models)
local Dig = require(script.Parent.Dig)
local Goals = require(script.Parent.Goals)

local B = Config.BLOCK
local Nests = {}

export type Nest = {
	index: number, def: Config.NestDef, center: Vector3, floorY: number, folder: Folder,
	egg: Model, prompt: ProximityPrompt, present: boolean, respawnAt: number,
	open: boolean, -- for mole gates: the cage is open
	cage: { BasePart }, pads: { BasePart }, label: TextLabel,
}
local nests: { Nest } = {}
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

-- cue: the sound the bonked player hears ("caught" by the badger, "wrong" order at a mole gate)
local function bonk(player: Player, from: Vector3, n: Nest, msg: string, cue: string)
	local root = rootOf(player)
	if not root then return end
	local away = (root.Position - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(1, 0, 0)
	root.AssemblyLinearVelocity = away * Config.BADGER.push + Vector3.new(0, 45, 0)
	Goals.toast(player, msg, Color3.fromRGB(255, 120, 100))
	Net.get("Fx"):FireClient(player, cue)
	caughtHandler(player, n)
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

function Nests.eggTaken(n: Nest)
	Nests.setEggVisible(n, false)
	n.respawnAt = os.clock() + Config.EGG_RESPAWN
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

-- the badger's state is the nest's "Badger" attribute (sleep, waking, awake): clients play its sounds from it.
-- "waking" starts cfg.warn seconds before the eyes open, so the wake-up sound is always heard first.
-- Without sound it is just as clear: it wiggles, squints and shows a big ❗ before its eyes open.
local function runBadger(n: Nest, lids: BasePart, eyes: BasePart, badger: Model)
	local cfg = Config.BADGER
	local rest = badger:GetPivot()
	local eyeSize = eyes.Size
	local cap = n.label:FindFirstChildOfClass("UITextSizeConstraint")
	local function say(text: string, color: Color3, size: number)
		n.label.Text = text
		n.label.TextColor3 = color
		if cap then cap.MaxTextSize = size end
	end
	while true do
		-- asleep
		n.folder:SetAttribute("Badger", "sleep")
		lids.Transparency, eyes.Transparency = 0, 1
		eyes.Size = eyeSize
		badger:PivotTo(rest)
		say("💤 Zzz...", Color3.fromRGB(190, 220, 255), 24)
		task.wait(cfg.sleepMin + math.random() * (cfg.sleepMax - cfg.sleepMin))
		-- waking up: heard now, and seen (wiggle, squinting eyes, big ❗)
		n.folder:SetAttribute("Badger", "waking")
		say("❗ waking up...", Color3.fromRGB(255, 160, 40), 34)
		lids.Transparency, eyes.Transparency = 1, 0
		eyes.Size = Vector3.new(eyeSize.X, 0.16, eyeSize.Z)
		local wakeEnd = os.clock() + cfg.warn
		local side = 1
		while os.clock() < wakeEnd do
			badger:PivotTo(rest * CFrame.Angles(0, 0, side * math.rad(5)))
			side = -side
			task.wait(0.15)
		end
		badger:PivotTo(rest)
		-- awake: anyone who moves gets bonked
		n.folder:SetAttribute("Badger", "awake")
		eyes.Size = eyeSize
		say("👀 FREEZE!", Color3.fromRGB(255, 110, 90), 30)
		local untilT = os.clock() + cfg.awakeMin + math.random() * (cfg.awakeMax - cfg.awakeMin)
		task.wait(0.25) -- a moment to react
		while os.clock() < untilT do
			for _, p in playersInside(n) do
				local root = (p.Character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart
				local v = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
				if v.Magnitude > cfg.moveTolerance then
					bonk(p, (badger.PrimaryPart :: BasePart).Position, n, "The badger saw you move! FREEZE when its eyes open 👀", "caught")
				end
			end
			task.wait(0.1)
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
	local n: Nest = { index = i, def = d, center = center, floorY = floorY, folder = folder, egg = egg, prompt = prompt, present = true, respawnAt = 0, open = d.kind ~= "mole", cage = {}, pads = {}, label = gui:FindFirstChild("Text") :: TextLabel }
	if d.kind == "badger" then
		local badger, lids, eyes = Models.badger(at * CFrame.new(3.6, 1.5, 3.6) * CFrame.Angles(0, math.rad(45), 0))
		badger.Parent = folder
		task.spawn(runBadger, n, lids, eyes, badger)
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
		for _, n in nests do Nests.returnEgg(n) end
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
