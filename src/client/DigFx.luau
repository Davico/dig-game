--!strict
-- What a shovel hit looks like, drawn on this client right away: cracks in 3 stages, little cubes in the
-- block's color, a tiny camera shake when a block breaks and "+N 💰" over it. Everything comes from pools.
-- Digger calls this for our own hits (before the server answers); the DigFx remote brings everyone else's.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local DigMath = require(Shared.DigMath)
local Pool = require(script.Parent.Pool)
local FxBudget = require(script.Parent.FxBudget)
local Layout = require(script.Parent.Layout)

local DigFx = {}
local B = Config.BLOCK
local camera = workspace.CurrentCamera
local AWAY = CFrame.new(0, -300, 0) -- where idle pool parts wait (under the island, above FallenPartsDestroyHeight)
local GRAVITY = 70

local fxFolder: Instance
local blocks: Instance
local sizes: FxBudget.Sizes -- fewer effects on phones

local function quietPart(size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Size = size
	p.CFrame = AWAY
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

-- ---------------- cracks ----------------
-- crack lines on a block face, as polylines in face coordinates (0..1). Each stage adds 3 segments.
local CRACK_LINES: { { Vector2 } } = {
	{ Vector2.new(0.5, 0.5), Vector2.new(0.62, 0.38), Vector2.new(0.7, 0.22) },
	{ Vector2.new(0.5, 0.5), Vector2.new(0.4, 0.62) },
	{ Vector2.new(0.4, 0.62), Vector2.new(0.3, 0.7), Vector2.new(0.22, 0.86) },
	{ Vector2.new(0.62, 0.38), Vector2.new(0.8, 0.42) },
	{ Vector2.new(0.5, 0.5), Vector2.new(0.62, 0.66), Vector2.new(0.78, 0.74) },
	{ Vector2.new(0.7, 0.22), Vector2.new(0.78, 0.08) },
	{ Vector2.new(0.3, 0.7), Vector2.new(0.12, 0.64) },
}
local FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right, Enum.NormalId.Top, Enum.NormalId.Bottom }

type Crack = { part: Part, segments: { { Frame } }, block: BasePart?, color: Color3, stage: number, conn: RBXScriptConnection? }
local crackPool: Pool.Pool<Crack>
local cracks: { [BasePart]: Crack } = {}

local function buildCrack(): Crack
	local part = quietPart(Vector3.new(B + 0.04, B + 0.04, B + 0.04))
	part.Transparency = 1
	part.Name = "Cracks"
	-- segments[i] = the frames of segment i on all six faces
	local segments: { { Frame } } = {}
	for f, face in FACES do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Active = false
		gui.LightInfluence = 1
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 25
		gui.Parent = part
		local i = 0
		for _, line in CRACK_LINES do
			for k = 1, #line - 1 do
				i += 1
				-- mirror every other face so the cracks don't line up around the corners
				local a, b = line[k], line[k + 1]
				if f % 2 == 0 then
					a, b = Vector2.new(1 - a.X, a.Y), Vector2.new(1 - b.X, b.Y)
				end
				local d = b - a
				local seg = Instance.new("Frame")
				seg.Active = false
				seg.BorderSizePixel = 0
				seg.BackgroundColor3 = Color3.fromRGB(35, 22, 15)
				seg.BackgroundTransparency = 0.2
				seg.AnchorPoint = Vector2.new(0.5, 0.5)
				seg.Position = UDim2.fromScale((a.X + b.X) / 2, (a.Y + b.Y) / 2)
				seg.Size = UDim2.new(d.Magnitude, 2, 0, 3)
				seg.Rotation = math.deg(math.atan2(d.Y, d.X))
				seg.Visible = false
				seg.Parent = gui
				segments[i] = segments[i] or {}
				table.insert(segments[i], seg)
			end
		end
	end
	part.Parent = fxFolder
	return { part = part, segments = segments, block = nil, color = Color3.new(), stage = 0, conn = nil }
end

local function showStage(c: Crack, stage: number)
	c.stage = stage
	local lit = stage * 3
	for i, frames in c.segments do
		for _, seg in frames do seg.Visible = i <= lit end
	end
	if c.block then (c.block :: BasePart).Color = c.color:Lerp(Color3.new(0, 0, 0), stage * 0.1) end
end

-- the overlay leaves its block: the block gets its color back if it still exists
local function detach(c: Crack)
	if c.conn then (c.conn :: RBXScriptConnection):Disconnect() end
	c.conn = nil
	local block = c.block
	if block then
		if block.Parent then block.Color = c.color end
		cracks[block] = nil
	end
	c.block = nil
	showStage(c, 0)
	c.part.CFrame = AWAY
end

-- show `stage` cracks on a block (0 removes them)
function DigFx.cracks(block: BasePart, stage: number)
	local c = cracks[block]
	if stage <= 0 then
		if c then
			detach(c)
			Pool.give(crackPool, c)
		end
		return
	end
	if not c then
		local nc = Pool.take(crackPool)
		nc.block = block
		nc.color = block.Color
		nc.part.CFrame = block.CFrame
		nc.conn = block.AncestryChanged:Connect(function()
			if block.Parent then return end
			detach(nc)
			Pool.give(crackPool, nc)
		end)
		cracks[block] = nc
		c = nc
	end
	local cr = c :: Crack
	if cr.stage ~= stage then showStage(cr, stage) end
end

-- ---------------- little cubes ----------------
type Bit = { part: Part, pos: Vector3, vel: Vector3, spin: Vector3, born: number, life: number }
local bitPool: Pool.Pool<Part>
local flying: { [Part]: Bit } = {}

local function emit(center: Vector3, normal: Vector3?, color: Color3, material: Enum.Material, count: number, burst: boolean)
	local now = os.clock()
	for _ = 1, count do
		local part = Pool.take(bitPool)
		local s = 0.35 + math.random() * 0.4
		part.Size = Vector3.new(s, s, s)
		part.Color = color
		part.Material = material
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
		local pos, vel
		if burst or not normal then
			-- from all over the block, outward
			pos = center + spread * B * 0.8
			vel = spread.Unit * (10 + math.random() * 10) + Vector3.new(0, 14, 0)
		else
			-- from the face we hit, toward us
			local n = normal :: Vector3
			pos = center + n * (B / 2 + 0.2) + spread * B * 0.6
			vel = n * (8 + math.random() * 6) + spread * 10 + Vector3.new(0, 10, 0)
		end
		flying[part] = {
			part = part, pos = pos, vel = vel, born = now, life = 0.45 + math.random() * 0.25,
			spin = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 20,
		}
	end
end

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}
local function stepBits(dt: number)
	table.clear(moveParts)
	table.clear(moveCFrames)
	local now = os.clock()
	for part, b in flying do
		local age = now - b.born
		if age >= b.life then
			flying[part] = nil
			table.insert(moveParts, part)
			table.insert(moveCFrames, AWAY)
			Pool.give(bitPool, part)
		else
			b.vel -= Vector3.new(0, GRAVITY * dt, 0)
			b.pos += b.vel * dt
			local r = b.spin * age
			table.insert(moveParts, part)
			table.insert(moveCFrames, CFrame.new(b.pos) * CFrame.Angles(r.X, r.Y, r.Z))
		end
	end
	if #moveParts > 0 then workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- ---------------- camera shake ----------------
local SHAKE_TIME, SHAKE_SIZE = 0.12, 0.15
local shakeUntil = 0
local function shake()
	if GuiService.ReducedMotionEnabled then return end
	shakeUntil = os.clock() + SHAKE_TIME
end

-- ---------------- "+N 💰" ----------------
type Pop = { part: Part, text: TextLabel, tweens: { Tween } }
local popPool: Pool.Pool<Pop>

local function buildPop(): Pop
	local part = quietPart(Vector3.new(0.2, 0.2, 0.2))
	part.Transparency = 1
	part.Name = "Pop"
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 44)
	gui.AlwaysOnTop = true
	gui.Active = false
	gui.MaxDistance = 80
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Active = false
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 225, 90)
	t.TextStrokeColor3 = Color3.fromRGB(60, 40, 10)
	t.Parent = gui
	part.Parent = fxFolder
	return { part = part, text = t, tweens = {} }
end

local function stopPop(p: Pop)
	for _, tw in p.tweens do tw:Cancel() end
	table.clear(p.tweens)
	p.part.CFrame = AWAY
end

local function pop(at: Vector3, coins: number)
	local p = Pool.take(popPool)
	stopPop(p)
	p.text.Text = `+{coins} 💰`
	p.text.TextTransparency, p.text.TextStrokeTransparency = 0, 0.2
	p.part.CFrame = CFrame.new(at + Vector3.new(0, B * 0.6, 0))
	local info = TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local up = TweenService:Create(p.part, info, { CFrame = p.part.CFrame + Vector3.new(0, 3, 0) })
	local fade = TweenService:Create(p.text, TweenInfo.new(0.35, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.45), { TextTransparency = 1, TextStrokeTransparency = 1 })
	p.tweens = { up, fade }
	up:Play()
	fade:Play()
	fade.Completed:Connect(function(state)
		if state ~= Enum.PlaybackState.Completed then return end
		p.part.CFrame = AWAY
		table.clear(p.tweens)
		Pool.give(popPool, p)
	end)
end

-- ---------------- public ----------------
local function blockColor(ix: number, iy: number, iz: number): (Color3, Enum.Material)
	local layer = Grid.layerAt(iy)
	return (if (ix + iy + iz) % 2 == 0 then layer.color else layer.color2), layer.material
end

-- the face of the block that looks toward a point (the player): where the cubes fly out
local function faceToward(center: Vector3, from: Vector3?): Vector3?
	if not from then return nil end
	local d = (from :: Vector3) - center
	local ax, ay, az = math.abs(d.X), math.abs(d.Y), math.abs(d.Z)
	if ax >= ay and ax >= az then return Vector3.new(math.sign(d.X), 0, 0) end
	if ay >= az then return Vector3.new(0, math.sign(d.Y), 0) end
	return Vector3.new(0, 0, math.sign(d.Z))
end

-- a hit that did not break the block. from: where the digger stands (cubes fly toward them)
function DigFx.hit(block: BasePart, stage: number, from: Vector3?)
	local ix, iy, iz = block:GetAttribute("ix") :: number?, block:GetAttribute("iy") :: number?, block:GetAttribute("iz") :: number?
	if not ix or not iy or not iz then return end
	local color, material = blockColor(ix, iy, iz)
	emit(block.Position, faceToward(block.Position, from), color, material, sizes.hitDebris, false)
	DigFx.cracks(block, stage)
end

-- a block broke at this cell. mine: our own hit (shake + "+N")
function DigFx.broke(ix: number, iy: number, iz: number, mine: boolean)
	local center = Grid.toWorld(ix, iy, iz)
	local color, material = blockColor(ix, iy, iz)
	emit(center, nil, color, material, sizes.breakDebris, true)
	if mine then
		shake()
		local coins = DigMath.coins(Grid.layerAt(iy))
		if coins > 0 then pop(center, coins) end
	end
end

-- find a block part by its cell (for other players' hits)
local byCell: { [number]: BasePart } = {}
-- a puff of dirt (the badger falling into a hole, burrowing, popping out): little cubes flying out of a point.
-- count: on a computer; phones get Config.FX.phoneScale of it
function DigFx.puff(at: Vector3, count: number)
	local dirt = Config.LAYERS[2]
	local phone = sizes.debris < Config.FX.maxDebris
	emit(at, nil, dirt.color, dirt.material, FxBudget.count(Config.FX, count, phone), true)
end

function DigFx.blockAt(ix: number, iy: number, iz: number): BasePart?
	return byCell[Grid.key(ix, iy, iz)]
end

function DigFx.start()
	fxFolder = workspace:WaitForChild("FX")
	blocks = workspace:WaitForChild("Blocks")
	sizes = FxBudget.sizes(Config.FX, Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled))
	crackPool = Pool.new(buildCrack, sizes.cracks, detach)
	bitPool = Pool.new(function(): Part
		local p = quietPart(Vector3.new(0.5, 0.5, 0.5))
		p.Name = "Bit"
		p.Parent = fxFolder
		return p
	end, sizes.debris, function(p: Part)
		flying[p] = nil
	end)
	popPool = Pool.new(buildPop, sizes.pops, stopPop)

	-- cell -> part index, kept up to date as the server reveals and removes blocks
	local function add(c: Instance)
		local ix, iy, iz = c:GetAttribute("ix") :: number?, c:GetAttribute("iy") :: number?, c:GetAttribute("iz") :: number?
		if c:IsA("BasePart") and ix and iy and iz then byCell[Grid.key(ix, iy, iz)] = c end
	end
	for _, c in blocks:GetChildren() do add(c) end
	blocks.ChildAdded:Connect(add)
	blocks.ChildRemoved:Connect(function(c: Instance)
		local ix, iy, iz = c:GetAttribute("ix") :: number?, c:GetAttribute("iy") :: number?, c:GetAttribute("iz") :: number?
		if ix and iy and iz and byCell[Grid.key(ix, iy, iz)] == c then byCell[Grid.key(ix, iy, iz)] = nil end
	end)

	RunService.Heartbeat:Connect(stepBits)
	RunService:BindToRenderStep("DigShake", Enum.RenderPriority.Camera.Value + 1, function()
		local left = shakeUntil - os.clock()
		if left <= 0 then return end
		local a = SHAKE_SIZE * left / SHAKE_TIME
		camera.CFrame *= CFrame.new((math.random() - 0.5) * 2 * a, (math.random() - 0.5) * 2 * a, 0)
	end)
end

return DigFx
