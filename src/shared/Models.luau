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
	local light = Instance.new("PointLight")
	light.Color = def.color
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = shell
	m.PrimaryPart = shell
	return m
end

-- a pet built from balls; the shape adds ears, beak, spikes or wings
function Models.pet(def: Config.PetDef, rarity: Config.Rarity, at: CFrame): Model
	local m = Instance.new("Model")
	m.Name = def.name
	local body = ball(m, Vector3.new(3, 2.6, 3.2), def.body, at)
	body.Name = "Body"
	local head = ball(m, Vector3.new(2.2, 2.2, 2.2), def.body, at * CFrame.new(0, 1.6, -1.3))
	for _, s in { -1, 1 } do
		ball(m, Vector3.new(0.55, 0.55, 0.3), Color3.new(1, 1, 1), at * CFrame.new(s * 0.45, 1.85, -2.3))
		ball(m, Vector3.new(0.3, 0.3, 0.2), Color3.fromRGB(30, 30, 40), at * CFrame.new(s * 0.45, 1.85, -2.45))
	end
	local shape = def.shape
	if shape == "bird" then
		Models.part({ size = Vector3.new(0.5, 0.4, 0.8), color = def.accent, cf = at * CFrame.new(0, 1.45, -2.55) }, m)
		for _, s in { -1, 1 } do ball(m, Vector3.new(0.6, 1.6, 2), def.accent, at * CFrame.new(s * 1.5, 0.2, 0) * CFrame.Angles(0, 0, s * 0.3)) end
	elseif shape == "bunny" or shape == "fox" or shape == "deer" then
		for _, s in { -1, 1 } do
			local h = shape == "bunny" and 2 or 1
			Models.part({ size = Vector3.new(0.45, h, 0.25), color = shape == "bunny" and def.accent or def.body, cf = at * CFrame.new(s * 0.55, 2.7 + h / 2 - 0.4, -1.2) * CFrame.Angles(0, 0, -s * 0.2) }, m)
		end
		if shape == "deer" then
			for _, s in { -1, 1 } do Models.part({ size = Vector3.new(0.25, 1.6, 0.25), color = def.accent, cf = at * CFrame.new(s * 0.7, 3.4, -1.1) * CFrame.Angles(0, 0, -s * 0.5) }, m) end
		end
		if shape == "fox" then ball(m, Vector3.new(1.4, 1.4, 2.6), def.body, at * CFrame.new(0, 0.6, 2)) end
	elseif shape == "frog" then
		for _, s in { -1, 1 } do ball(m, Vector3.new(0.9, 0.9, 0.9), def.body, at * CFrame.new(s * 0.6, 2.6, -1.5)) end
	elseif shape == "mole" then
		ball(m, Vector3.new(0.7, 0.6, 0.7), def.accent, at * CFrame.new(0, 1.3, -2.4))
	elseif shape == "hedgehog" then
		for i = 1, 10 do
			local a = i * 0.63
			Models.part({ size = Vector3.new(0.3, 1.1, 0.3), color = def.body:Lerp(Color3.new(0, 0, 0), 0.25), cf = at * CFrame.new(math.cos(a) * 1.1, 1.2, math.sin(a) * 1.1 + 0.3) * CFrame.Angles(math.sin(a) * 0.6, 0, -math.cos(a) * 0.6) }, m)
		end
	elseif shape == "armadillo" then
		for i = -1, 1 do Models.part({ size = Vector3.new(3.2, 0.3, 0.9), color = def.accent, cf = at * CFrame.new(0, 1.25, i * 1) }, m) end
	elseif shape == "dragon" then
		for _, s in { -1, 1 } do
			Models.part({ size = Vector3.new(2.4, 0.2, 1.6), color = def.accent, cf = at * CFrame.new(s * 2, 1.2, 0.2) * CFrame.Angles(0, 0, s * 0.5) }, m)
			Models.part({ size = Vector3.new(0.3, 0.9, 0.3), color = def.accent, cf = at * CFrame.new(s * 0.5, 2.9, -1.1) }, m)
		end
	end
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
	head.Name = "Head"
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
