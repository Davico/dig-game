--!strict
-- Every model is built from parts in code: no asset uploads needed for the prototype.
-- Shared: the server builds the world with it, the client builds the egg and pet for the egg opening.
local Config = require(script.Parent.Config)

local Models = {}

type PartProps = { size: Vector3, color: Color3, cf: CFrame, shape: Enum.PartType?, material: Enum.Material?, collide: boolean?, transparency: number?, name: string? }
function Models.part(p: PartProps, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = p.collide == true
	part.Size = p.size
	part.Color = p.color
	part.CFrame = p.cf
	part.Shape = p.shape or Enum.PartType.Block
	part.Material = p.material or Enum.Material.SmoothPlastic
	part.Transparency = p.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if p.name then
		part.Name = p.name
	end
	part.Parent = parent
	return part
end

local function ball(model: Model, size: Vector3, color: Color3, cf: CFrame, mat: Enum.Material?): Part
	return Models.part({ size = size, color = color, cf = cf, shape = Enum.PartType.Ball, material = mat }, model)
end

function Models.label(adornee: Instance, text: string, color: Color3?, offset: number?, size: number?): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 70)
	gui.StudsOffset = Vector3.new(0, offset or 3, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextWrapped = true
	t.Name = "Text"
	t.Parent = gui
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size or 28
	c.Parent = t
	gui.Adornee = adornee
	gui.Parent = adornee
	return gui
end

-- an egg: an elongated ball with spots
function Models.egg(eggId: string, at: CFrame): Model
	local def = Config.EGGS[eggId]
	local m = Instance.new("Model")
	m.Name = "Egg"
	local shell = ball(m, Vector3.new(2.6, 3.4, 2.6), def.color, at, Enum.Material.SmoothPlastic)
	shell.Name = "Shell"
	for i = 1, 6 do
		local a = i * 1.05
		ball(m, Vector3.new(0.7, 0.7, 0.7), def.spots, at * CFrame.new(math.cos(a) * 1.15, math.sin(i * 2.3) * 0.9, math.sin(a) * 1.15))
	end
	if def.shards then
		-- a crystal egg: little glowing crystals stick out of the shell
		for i = 1, 4 do
			local a = i * math.pi / 2 + 0.4
			Models.part({ size = Vector3.new(0.35, 0.9, 0.35), color = def.spots:Lerp(Color3.new(1, 1, 1), 0.3), cf = at * CFrame.new(math.cos(a) * 1.25, (i % 2) * 0.8 - 0.3, math.sin(a) * 1.25) * CFrame.Angles(math.sin(a) * 0.7, 0, -math.cos(a) * 0.7), material = Enum.Material.Neon }, m)
		end
	end
	local light = Instance.new("PointLight")
	light.Color = def.color
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = shell
	m.PrimaryPart = shell
	return m
end

-- eyes looking forward (-Z), centered at `at`
local function eyes(m: Model, at: CFrame, spread: number, size: number?)
	local k = size or 1
	for _, s in { -1, 1 } do
		ball(m, Vector3.new(0.55, 0.55, 0.3) * k, Color3.new(1, 1, 1), at * CFrame.new(s * spread, 0, 0))
		ball(m, Vector3.new(0.3, 0.3, 0.2) * k, Color3.fromRGB(30, 30, 40), at * CFrame.new(s * spread, 0, -0.15 * k))
	end
end

local function neon(m: Model, size: Vector3, color: Color3, cf: CFrame): Part
	return Models.part({ size = size, color = color, cf = cf, material = Enum.Material.Neon }, m)
end

-- the round body and head most pets share
local function standard(m: Model, def: Config.PetDef, at: CFrame): (Part, Part)
	local body = ball(m, Vector3.new(3, 2.6, 3.2), def.body, at)
	local head = ball(m, Vector3.new(2.2, 2.2, 2.2), def.body, at * CFrame.new(0, 1.6, -1.3))
	eyes(m, at * CFrame.new(0, 1.85, -2.3), 0.45)
	return body, head
end

-- each shape builds its own silhouette and returns its body (the PrimaryPart) and head
type Builder = (m: Model, def: Config.PetDef, at: CFrame) -> (Part, Part)
local SHAPES: { [string]: Builder } = {}

SHAPES.bird = function(m, def, at)
	local body, head = standard(m, def, at)
	Models.part({ size = Vector3.new(0.5, 0.4, 0.8), color = def.accent, cf = at * CFrame.new(0, 1.45, -2.55) }, m)
	for _, s in { -1, 1 } do ball(m, Vector3.new(0.6, 1.6, 2), def.accent, at * CFrame.new(s * 1.5, 0.2, 0) * CFrame.Angles(0, 0, s * 0.3)) end
	return body, head
end

local function earred(m: Model, def: Config.PetDef, at: CFrame, shape: string): (Part, Part)
	local body, head = standard(m, def, at)
	for _, s in { -1, 1 } do
		local h = shape == "bunny" and 2 or 1
		Models.part({ size = Vector3.new(0.45, h, 0.25), color = shape == "bunny" and def.accent or def.body, cf = at * CFrame.new(s * 0.55, 2.7 + h / 2 - 0.4, -1.2) * CFrame.Angles(0, 0, -s * 0.2) }, m)
	end
	if shape == "deer" then
		for _, s in { -1, 1 } do Models.part({ size = Vector3.new(0.25, 1.6, 0.25), color = def.accent, cf = at * CFrame.new(s * 0.7, 3.4, -1.1) * CFrame.Angles(0, 0, -s * 0.5) }, m) end
	end
	if shape == "fox" then ball(m, Vector3.new(1.4, 1.4, 2.6), def.body, at * CFrame.new(0, 0.6, 2)) end
	return body, head
end
SHAPES.bunny = function(m, def, at) return earred(m, def, at, "bunny") end
SHAPES.fox = function(m, def, at) return earred(m, def, at, "fox") end
SHAPES.deer = function(m, def, at) return earred(m, def, at, "deer") end

SHAPES.frog = function(m, def, at)
	local body, head = standard(m, def, at)
	for _, s in { -1, 1 } do ball(m, Vector3.new(0.9, 0.9, 0.9), def.body, at * CFrame.new(s * 0.6, 2.6, -1.5)) end
	return body, head
end

SHAPES.mole = function(m, def, at)
	local body, head = standard(m, def, at)
	ball(m, Vector3.new(0.7, 0.6, 0.7), def.accent, at * CFrame.new(0, 1.3, -2.4))
	return body, head
end

SHAPES.hedgehog = function(m, def, at)
	local body, head = standard(m, def, at)
	for i = 1, 10 do
		local a = i * 0.63
		Models.part({ size = Vector3.new(0.3, 1.1, 0.3), color = def.body:Lerp(Color3.new(0, 0, 0), 0.25), cf = at * CFrame.new(math.cos(a) * 1.1, 1.2, math.sin(a) * 1.1 + 0.3) * CFrame.Angles(math.sin(a) * 0.6, 0, -math.cos(a) * 0.6) }, m)
	end
	return body, head
end

SHAPES.armadillo = function(m, def, at)
	local body, head = standard(m, def, at)
	for i = -1, 1 do Models.part({ size = Vector3.new(3.2, 0.3, 0.9), color = def.accent, cf = at * CFrame.new(0, 1.25, i * 1) }, m) end
	return body, head
end

SHAPES.dragon = function(m, def, at)
	local body, head = standard(m, def, at)
	for _, s in { -1, 1 } do
		Models.part({ size = Vector3.new(2.4, 0.2, 1.6), color = def.accent, cf = at * CFrame.new(s * 2, 1.2, 0.2) * CFrame.Angles(0, 0, s * 0.5) }, m)
		Models.part({ size = Vector3.new(0.3, 0.9, 0.3), color = def.accent, cf = at * CFrame.new(s * 0.5, 2.9, -1.1) }, m)
	end
	return body, head
end

-- Glow Snail: low and long, a big round shell with a glowing spiral, eyes on stalks
SHAPES.snail = function(m, def, at)
	local body = ball(m, Vector3.new(1.7, 1.1, 4.4), def.body, at * CFrame.new(0, -0.7, -0.2))
	local head = ball(m, Vector3.new(1.4, 1.3, 1.4), def.body, at * CFrame.new(0, -0.3, -2.1))
	for _, s in { -1, 1 } do
		Models.part({ size = Vector3.new(0.18, 1, 0.18), color = def.body, cf = at * CFrame.new(s * 0.35, 0.6, -2.2) * CFrame.Angles(0, 0, -s * 0.2) }, m)
	end
	eyes(m, at * CFrame.new(0, 1.15, -2.3), 0.45, 0.8)
	ball(m, Vector3.new(2.4, 2.6, 2.6), def.accent, at * CFrame.new(0, 0.6, 0.6))
	for i, r in { 2, 1.3, 0.6 } do
		local ring = neon(m, Vector3.new(0.2, r, r), Color3.fromRGB(150, 255, 230), at * CFrame.new(1.2 + i * 0.02, 0.6 + (2 - r) * 0.15, 0.6 + (2 - r) * 0.1))
		ring.Shape = Enum.PartType.Cylinder
	end
	return body, head
end

-- Crystal Bat: small body, huge pointed wings and tall ears
SHAPES.bat = function(m, def, at)
	local body = ball(m, Vector3.new(1.8, 2.1, 1.8), def.body, at)
	local head = ball(m, Vector3.new(1.7, 1.6, 1.6), def.body, at * CFrame.new(0, 1.5, -0.3))
	eyes(m, at * CFrame.new(0, 1.65, -1.1), 0.38)
	for _, s in { -1, 1 } do
		Models.part({ size = Vector3.new(0.4, 1.3, 0.25), color = def.body, cf = at * CFrame.new(s * 0.5, 2.6, -0.3) * CFrame.Angles(0, 0, -s * 0.25) }, m)
		Models.part({ size = Vector3.new(2.6, 0.15, 1.9), color = def.accent, cf = at * CFrame.new(s * 2, 0.8, 0) * CFrame.Angles(0, 0, s * 0.35) }, m)
		Models.part({ size = Vector3.new(1.8, 0.15, 1.2), color = def.accent, cf = at * CFrame.new(s * 3.7, 1.6, 0.2) * CFrame.Angles(0, 0, s * 0.6) }, m)
		neon(m, Vector3.new(0.25, 0.6, 0.25), Color3.fromRGB(190, 240, 255), at * CFrame.new(s * 4.5, 2.2, 0.2) * CFrame.Angles(0, 0, s * 0.6))
	end
	return body, head
end

-- Gem Crab: flat and wide, two big claws with gem tips, eyes on short stalks
SHAPES.crab = function(m, def, at)
	local body = ball(m, Vector3.new(3.8, 1.4, 2.6), def.body, at * CFrame.new(0, -0.6, 0))
	local head = body
	for _, s in { -1, 1 } do
		Models.part({ size = Vector3.new(0.2, 0.7, 0.2), color = def.body, cf = at * CFrame.new(s * 0.5, 0.3, -1) }, m)
		ball(m, Vector3.new(1.5, 1.2, 1.7), def.body, at * CFrame.new(s * 2.6, -0.2, -1.6))
		neon(m, Vector3.new(0.5, 0.5, 0.9), def.accent, at * CFrame.new(s * 2.9, 0.15, -2.6) * CFrame.Angles(0, s * 0.3, 0))
		neon(m, Vector3.new(0.4, 0.4, 0.7), def.accent, at * CFrame.new(s * 2.3, -0.45, -2.5) * CFrame.Angles(0, -s * 0.3, 0))
		for k = -1, 1 do
			Models.part({ size = Vector3.new(1.4, 0.2, 0.2), color = def.body, cf = at * CFrame.new(s * 2, -1.1, k * 0.7) * CFrame.Angles(0, 0, -s * 0.4) }, m)
		end
	end
	eyes(m, at * CFrame.new(0, 0.75, -1), 0.5, 0.8)
	return body, head
end

-- Star Axolotl: long and round, three glowing gills on each side of a wide head, a tail fin
SHAPES.axolotl = function(m, def, at)
	local body = ball(m, Vector3.new(2, 1.6, 4.2), def.body, at * CFrame.new(0, -0.4, 0.5))
	local head = ball(m, Vector3.new(2.7, 2, 2.2), def.body, at * CFrame.new(0, 0.3, -1.7))
	eyes(m, at * CFrame.new(0, 0.55, -2.75), 0.65)
	for _, s in { -1, 1 } do
		for k = -1, 1 do
			neon(m, Vector3.new(0.28, 1.5, 0.28), def.accent, at * CFrame.new(s * 1.75, 0.6 + k * 0.45, -1.6) * CFrame.Angles(0, 0, -s * (0.9 + k * 0.45)))
		end
		ball(m, Vector3.new(0.5, 0.4, 0.8), def.body, at * CFrame.new(s * 1, -1.1, -0.4))
	end
	Models.part({ size = Vector3.new(0.2, 1.6, 2.6), color = def.accent, cf = at * CFrame.new(0, -0.2, 3.4), transparency = 0.2 }, m)
	return body, head
end

-- Prism Phoenix: bigger than every other pet, rainbow crystal wings spread high, a long tail and a crown
local RAINBOW = { Color3.fromRGB(255, 90, 90), Color3.fromRGB(255, 170, 60), Color3.fromRGB(255, 235, 90), Color3.fromRGB(110, 230, 120), Color3.fromRGB(90, 190, 255), Color3.fromRGB(190, 120, 255) }
SHAPES.phoenix = function(m, def, at)
	local k = 1.3
	local body = ball(m, Vector3.new(3, 3.4, 3) * k, def.body, at * CFrame.new(0, 0.3, 0))
	local head = ball(m, Vector3.new(2.2, 2.2, 2.2) * k, def.body, at * CFrame.new(0, 2.9, -1))
	eyes(m, at * CFrame.new(0, 3.2, -2.35), 0.5, 1.1)
	Models.part({ size = Vector3.new(0.5, 0.45, 0.9), color = Color3.fromRGB(255, 200, 60), cf = at * CFrame.new(0, 2.75, -2.7) }, m)
	for i = 1, 5 do
		local a = (i - 3) * 0.35
		neon(m, Vector3.new(0.3, 0.9 + (if i == 3 then 0.5 else 0), 0.3), RAINBOW[i], at * CFrame.new(math.sin(a) * 0.9, 4.6, -1) * CFrame.Angles(0, 0, -a))
	end
	for _, s in { -1, 1 } do
		for i = 1, 5 do
			local a = 0.25 + i * 0.22
			local len = 3.4 + (3 - math.abs(i - 3)) * 0.5
			neon(m, Vector3.new(0.45, len, 0.8), RAINBOW[i], at * CFrame.new(s * (1.9 + math.sin(a) * len / 2), 1.6 + math.cos(a) * len / 2, 0.3) * CFrame.Angles(0, 0, -s * a))
		end
	end
	for i = 1, 3 do
		neon(m, Vector3.new(0.4, 0.4, 3.4), RAINBOW[i + 3], at * CFrame.new((i - 2) * 0.6, -0.4 - math.abs(i - 2) * 0.3, 3.3) * CFrame.Angles(0.3, (i - 2) * 0.35, 0))
	end
	local l = Instance.new("PointLight")
	l.Color = Color3.fromRGB(255, 230, 160)
	l.Range = 14
	l.Brightness = 1.5
	l.Parent = head
	return body, head
end

Models.SHAPES = SHAPES

-- a pet; its shape decides the silhouette (Models.SHAPES)
function Models.pet(def: Config.PetDef, rarity: Config.Rarity, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = def.name
	local build: Builder = SHAPES[def.shape] or standard
	local body, head = build(m, def, at)
	body.Name = "Body"
	if rarity.id == "legendary" or rarity.id == "epic" then
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = rarity.color
		sp.Parent = body
		local l = Instance.new("PointLight")
		l.Color = rarity.color
		l.Range = 12
		l.Parent = body
	end
	m.PrimaryPart = body
	if head ~= body then head.Name = "Head" end
	return m
end

function Models.nestRing(parent: Instance, at: CFrame, color: Color3)
	for i = 1, 10 do
		local a = i / 10 * math.pi * 2
		Models.part({ size = Vector3.new(1.4, 0.8, 2.2), color = color, cf = at * CFrame.new(math.cos(a) * 2.2, 0.4, math.sin(a) * 2.2) * CFrame.Angles(0, -a, 0.3), material = Enum.Material.Wood }, parent)
	end
end

-- the badger: only its body is anchored, everything else is welded to it, so moving the body moves it all
-- (the server moves only that part, clients smooth it). Brows: hidden, shown when it is angry (chasing).
function Models.badger(at: CFrame): (Model, Part, Part, { Part })
	local m = Instance.new("Model")
	m.Name = "Badger"
	local grey, white, black = Color3.fromRGB(120, 120, 130), Color3.fromRGB(245, 245, 245), Color3.fromRGB(35, 35, 45)
	local body = ball(m, Vector3.new(4.5, 3, 5.5), grey, at)
	body.Name = "Body"
	local head = ball(m, Vector3.new(2.8, 2.4, 3), white, at * CFrame.new(0, 0.6, -3))
	Models.part({ size = Vector3.new(0.6, 0.5, 3), color = black, cf = at * CFrame.new(-0.6, 1.3, -3) }, m)
	Models.part({ size = Vector3.new(0.6, 0.5, 3), color = black, cf = at * CFrame.new(0.6, 1.3, -3) }, m)
	-- eyes: closed lids (sleep) or open eyes (awake)
	local lids = Models.part({ size = Vector3.new(1.8, 0.15, 0.2), color = black, cf = at * CFrame.new(0, 1.05, -4.45) }, m)
	lids.Name = "Lids"
	local eyes = Models.part({ size = Vector3.new(1.8, 0.55, 0.2), color = Color3.fromRGB(255, 240, 120), cf = at * CFrame.new(0, 1.05, -4.45), material = Enum.Material.Neon, transparency = 1 }, m)
	eyes.Name = "Eyes"
	local brows = {}
	for _, side in { -1, 1 } do
		local brow = Models.part({ size = Vector3.new(0.9, 0.18, 0.2), color = black, cf = at * CFrame.new(side * 0.5, 1.55, -4.5) * CFrame.Angles(0, 0, side * 0.45), transparency = 1 }, m)
		brow.Name = "Brow"
		table.insert(brows, brow)
	end
	m.PrimaryPart = body
	head.Name = "Head"
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= body then
			p.Anchored = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = body, p
			w.Parent = p
		end
	end
	m:AddTag("Guard") -- clients smooth its movement (GuardView)
	return m, lids, eyes, brows
end

-- Echo, the blind crystal dragon: round and small (it fits a 1-block tunnel), big ears (it hears everything), happy
-- closed eyes "^ ^", little wings and a soft glow. Only the body is anchored, the rest is welded to it (like the badger).
-- Returns the model and its two ears (they grow when it listens).
function Models.echo(at: CFrame): (Model, { Part })
	local m = Instance.new("Model")
	m.Name = "Echo"
	local crystal, light, dark = Color3.fromRGB(120, 220, 255), Color3.fromRGB(200, 245, 255), Color3.fromRGB(40, 50, 90)
	local body = ball(m, Vector3.new(2.2, 2, 2.6), crystal, at)
	body.Name = "Body"
	local head = ball(m, Vector3.new(1.9, 1.7, 1.8), crystal, at * CFrame.new(0, 0.7, -1.4))
	head.Name = "Head"
	ball(m, Vector3.new(0.9, 0.6, 0.8), light, at * CFrame.new(0, 0.45, -2.25)) -- snout: sniff sniff
	for _, s in { -1, 1 } do
		-- closed eyes: a little "^"
		Models.part({ size = Vector3.new(0.4, 0.1, 0.1), color = dark, cf = at * CFrame.new(s * 0.45 - 0.1, 1.05, -2.25) * CFrame.Angles(0, 0, 0.5) }, m)
		Models.part({ size = Vector3.new(0.4, 0.1, 0.1), color = dark, cf = at * CFrame.new(s * 0.45 + 0.1, 1.05, -2.25) * CFrame.Angles(0, 0, -0.5) }, m)
		-- wings
		Models.part({ size = Vector3.new(1.6, 0.12, 1.2), color = light, cf = at * CFrame.new(s * 1.5, 0.6, 0.2) * CFrame.Angles(0, 0, s * 0.5), material = Enum.Material.Neon, transparency = 0.25 }, m)
	end
	local ears = {}
	for _, s in { -1, 1 } do
		local ear = ball(m, Vector3.new(0.35, 1.4, 1), light, at * CFrame.new(s * 0.75, 1.65, -1.2) * CFrame.Angles(0, 0, -s * 0.35))
		ear.Name = "Ear"
		table.insert(ears, ear)
	end
	ball(m, Vector3.new(0.6, 0.6, 1.6), crystal, at * CFrame.new(0, -0.1, 1.6)) -- tail
	Models.part({ size = Vector3.new(0.3, 0.6, 0.3), color = light, cf = at * CFrame.new(0, 0.3, 2.45), material = Enum.Material.Neon }, m)
	local glow = Instance.new("PointLight")
	glow.Color = crystal
	glow.Range = 8
	glow.Brightness = 0.8
	glow.Parent = body
	m.PrimaryPart = body
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= body then
			p.Anchored = false
			p.Massless = true
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = body, p
			w.Parent = p
		end
	end
	m:SetAttribute("Hover", true) -- clients add a gentle bob (GuardView)
	m:AddTag("Guard")
	return m, ears
end

-- a crystal bell on a short post, standing on the floor at `at`. Its glowing fill rises while it refills.
-- Touching the bell part rings it. Returns the bell and the fill.
function Models.bell(parent: Instance, at: CFrame): (Part, Part)
	Models.part({ size = Vector3.new(0.4, 1.2, 0.4), color = Color3.fromRGB(110, 90, 150), cf = at * CFrame.new(0, 0.6, 0), name = "BellPost" }, parent)
	local bell = Models.part({ size = Vector3.new(1.8, 1.8, 1.8), color = Color3.fromRGB(160, 230, 255), cf = at * CFrame.new(0, 2, 0), shape = Enum.PartType.Ball, material = Enum.Material.Glass, transparency = 0.35, collide = false, name = "Bell" }, parent)
	bell.CanTouch = true
	local fill = Models.part({ size = Vector3.new(1.2, 1.2, 1.2), color = Color3.fromRGB(255, 230, 120), cf = at * CFrame.new(0, 2, 0), shape = Enum.PartType.Ball, material = Enum.Material.Neon, name = "BellFill" }, parent)
	fill.CanTouch = false
	return bell, fill
end

function Models.mole(at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Mole"
	local body = ball(m, Vector3.new(3, 3.4, 3), Color3.fromRGB(95, 80, 90), at)
	body.Name = "Body"
	ball(m, Vector3.new(1, 0.8, 1), Color3.fromRGB(255, 160, 170), at * CFrame.new(0, 0.6, -1.5))
	for _, s in { -1, 1 } do
		Models.part({ size = Vector3.new(0.5, 0.15, 0.1), color = Color3.new(0, 0, 0), cf = at * CFrame.new(s * 0.5, 1.2, -1.45) }, m)
		ball(m, Vector3.new(0.9, 0.4, 1.2), Color3.fromRGB(255, 160, 170), at * CFrame.new(s * 1.4, -0.5, -0.9))
	end
	local hat = Models.part({ size = Vector3.new(2.2, 0.8, 2.2), color = Color3.fromRGB(255, 210, 60), cf = at * CFrame.new(0, 1.9, 0), shape = Enum.PartType.Cylinder }, m)
	hat.CFrame = at * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.pi / 2)
	m.PrimaryPart = body
	return m
end

function Models.incubator(at: CFrame, parent: Instance): (Part, Part)
	local base = Models.part({ size = Vector3.new(1.2, 5, 5), color = Color3.fromRGB(190, 160, 255), cf = at * CFrame.Angles(0, 0, math.pi / 2), shape = Enum.PartType.Cylinder, collide = true }, parent)
	base.CFrame = at * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local dome = Models.part({ size = Vector3.new(4.6, 4.6, 4.6), color = Color3.fromRGB(210, 240, 255), cf = at * CFrame.new(0, 2.4, 0), shape = Enum.PartType.Ball, material = Enum.Material.Glass, transparency = 0.55 }, parent)
	dome.Name = "Dome"
	return base, dome
end

return Models
