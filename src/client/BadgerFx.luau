--!strict
-- The badger's funny moments in the "chase home" probe, drawn on each client from the nest's "Badger" attribute
-- (the server only moves it and sets states; Guard/HomeChase):
--   trapped: it flails two paws over its head, dust puffs, stars circle, then it peeks out of the hole
--   dizzy: stars circle its swaying head; gloat: a happy hop
--   shout ("MY EGG!"): it jumps up out of its bed with a puff of dust
--   windup: a red band on the ground from the badger through you and on, the exact path of its charge, as wide as its
--     touch (2 x Config.CHASE_HOME.reach): outside the band it cannot touch you. The bright part grows to the end in
--     the warning's 0.8 s (ChasePressure also makes the screen's edges glow stronger)
--   burrow/home: it sinks into the ground with dust; rumble: a dirt mound shakes behind you ("RumbleAt");
--   pop: it comes up out of the ground there; emerge: it comes up in its nest
-- Poses come from BadgerFxRules and go on top of GuardView's smoothing. Phones get fewer dust cubes (DigFx.puff).
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Rules = require(script.Parent.BadgerFxRules)
local GuardView = require(script.Parent.GuardView)
local DigFx = require(script.Parent.DigFx)

local BadgerFx = {}
local cfg = Config.CHASE_HOME
local BAND = cfg.reach * 2 -- the band is exactly as wide as its touch
local fx = workspace:WaitForChild("FX")
local LINE_RED = Color3.fromRGB(255, 60, 50)
local DIRT = Config.LAYERS[2].color

type Nest = {
	folder: Folder,
	root: BasePart?,
	state: string?,
	since: number,
	paws: { Part },
	stars: { Part },
	line: Part?,
	fill: Part?,
	mound: Part?,
	nextPuff: number,
}
local nests: { [Folder]: Nest } = {}

local function quiet(size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function rootOf(n: Nest): BasePart?
	if n.root and n.root.Parent then return n.root end
	local m = n.folder:FindFirstChild("Badger") :: Model?
	n.root = m and m.PrimaryPart
	return n.root
end

local function clear(list: { Part })
	for _, p in list do p:Destroy() end
	table.clear(list)
end

local function star(parent: Instance): Part
	local p = quiet(Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), parent)
	p.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(34, 34)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 80
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = "⭐"
	t.TextScaled = true
	t.Parent = gui
	return p
end

-- this chase's times (the nest's "Level" attribute: easy, common, rare, epic)
local function timing(n: Nest): Rules.Cfg
	local level = n.folder:GetAttribute("Level") :: string?
	return Rules.timing(cfg, cfg.levels[level or "common"] or cfg.levels.common)
end

-- the badger's state changed
local function onState(n: Nest)
	local state = n.folder:GetAttribute("Badger") :: string?
	n.state = state
	n.since = os.clock()
	local root = rootOf(n)
	local count = Rules.puff(state)
	if root and count > 0 then DigFx.puff(root.Position - Vector3.new(0, 1, 0), count) end
	if root then
		local tm = timing(n)
		local pose = Rules.pose(tm, state, 0)
		local active = state ~= nil and (pose.y ~= 0 or state == "shout" or state == "trapped" or state == "dizzy" or state == "gloat" or state == "windup" or state == "burrow" or state == "home" or state == "pop" or state == "emerge")
		if active then
			local started = n.since
			local s = state
			GuardView.setPose(root, function(): CFrame
				local p = Rules.pose(tm, s, os.clock() - started)
				return CFrame.new(0, p.y, 0) * CFrame.Angles(p.pitch, 0, p.roll)
			end)
		else
			GuardView.setPose(root, nil)
		end
	end
end

local function step(n: Nest, now: number)
	local root = rootOf(n)
	local state = n.state
	local t = now - n.since
	local tm = timing(n)
	local pose = Rules.pose(tm, state, t)
	-- paws flailing over its head
	if root and pose.paws > 0 then
		if #n.paws == 0 then
			for _ = 1, 2 do
				local paw = quiet(Vector3.new(0.9, 0.9, 0.9), Color3.fromRGB(70, 70, 80), fx)
				paw.Shape = Enum.PartType.Ball
				table.insert(n.paws, paw)
			end
		end
		local cf = root.CFrame
		for i, paw in n.paws do
			local side = if i == 1 then -1 else 1
			local wave = math.sin(t * 28 + i * 1.7) * 0.8 * pose.paws
			paw.CFrame = cf * CFrame.new(side * (1.2 + math.abs(wave) * 0.4), 2.2 + wave, -1.6)
		end
	elseif #n.paws > 0 then
		clear(n.paws)
	end
	-- stars around its head
	if root and pose.stars then
		if #n.stars == 0 then
			for _ = 1, 3 do table.insert(n.stars, star(fx)) end
		end
		local head = root.Position + Vector3.new(0, 2.6, 0)
		for i, s in n.stars do
			local a = t * 4 + i * math.pi * 2 / 3
			s.Position = head + Vector3.new(math.cos(a) * 1.7, math.sin(t * 3 + i) * 0.2, math.sin(a) * 1.7)
		end
	elseif #n.stars > 0 then
		clear(n.stars)
	end
	-- the charge's red line on the ground
	local from = n.folder:GetAttribute("ChargeFrom") :: Vector3?
	local to = n.folder:GetAttribute("ChargeTo") :: Vector3?
	if state == "windup" and from and to and (to - from).Magnitude > 0.5 then
		if not n.line then
			local line = quiet(Vector3.new(BAND, 0.12, 1), LINE_RED, fx)
			line.Material = Enum.Material.Neon
			line.Transparency = 0.55
			n.line = line
			local fill = quiet(Vector3.new(BAND * 0.5, 0.16, 1), LINE_RED, fx)
			fill.Material = Enum.Material.Neon
			fill.Transparency = 0.1
			n.fill = fill
		end
		local len = (to - from).Magnitude
		local up = Vector3.new(0, 0.1, 0)
		local line, fill = n.line :: Part, n.fill :: Part
		line.Size = Vector3.new(BAND, 0.12, len)
		line.CFrame = CFrame.lookAt((from + to) / 2 + up, to + up)
		local k = math.max(0.05, Rules.lineFill(tm, t))
		fill.Size = Vector3.new(BAND * 0.5, 0.16, len * k)
		local dir = (to - from).Unit
		local mid = from + dir * (len * k / 2)
		fill.CFrame = CFrame.lookAt(mid + up, mid + dir + up)
		if now >= n.nextPuff and root then
			n.nextPuff = now + 0.25
			DigFx.puff(root.Position - Vector3.new(0, 1.2, 0), 2) -- scraping the ground
		end
	elseif n.line then
		(n.line :: Part):Destroy()
		if n.fill then (n.fill :: Part):Destroy() end
		n.line, n.fill = nil, nil
	end
	-- the mound that follows you while it is under the ground
	local rumble = n.folder:GetAttribute("RumbleAt") :: Vector3?
	if state == "rumble" and rumble then
		if not n.mound then
			local m = quiet(Vector3.new(3.4, 1.2, 3.4), DIRT, fx)
			m.Shape = Enum.PartType.Ball
			m.Material = Config.LAYERS[2].material
			m.Position = rumble
			n.mound = m
		end
		local m = n.mound :: Part
		local at = m.Position:Lerp(rumble + Vector3.new(0, 0.2 + math.sin(t * 40) * 0.15, 0), 0.35)
		m.Position = at
		m.Size = Vector3.new(3.4, 1 + math.abs(math.sin(t * 25)) * 0.5, 3.4)
		if now >= n.nextPuff then
			n.nextPuff = now + 0.15
			DigFx.puff(at, 3)
		end
	elseif n.mound then
		(n.mound :: Part):Destroy()
		n.mound = nil
	end
end

local function watch(folder: Instance)
	if not folder:IsA("Folder") or not string.match(folder.Name, "^Nest%d+$") then return end
	local f = folder :: Folder
	local n: Nest = { folder = f, root = nil, state = nil, since = 0, paws = {}, stars = {}, line = nil, fill = nil, mound = nil, nextPuff = 0 }
	nests[f] = n
	f:GetAttributeChangedSignal("Badger"):Connect(function() onState(n) end)
end

function BadgerFx.start()
	if not cfg.on then return end
	for _, c in workspace:GetChildren() do watch(c) end
	workspace.ChildAdded:Connect(watch)
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		for _, n in nests do
			local busy = n.state and n.state ~= "sleep" and n.state ~= "awake" and n.state ~= "waking"
			-- also once more after it went back to sleep, to clear what is left (paws, stars, the line, the mound)
			if busy or #n.paws > 0 or #n.stars > 0 or n.line or n.mound then step(n, now) end
		end
	end)
end

return BadgerFx
