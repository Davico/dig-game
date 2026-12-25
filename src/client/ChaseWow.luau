--!strict
-- The three big moments of a badger chase, for the player it chases (numbers in ChaseWowRules):
--   THEFT: "MY EGG! ❗": the ground quakes for Config.CHASE_HOME.quake s (the badger jumps out of its bed: BadgerFx;
--     the music starts: ChasePressure)
--   HOLE: the badger falls into your hole: a little window over the toasts shows it up close, its camera comes closer,
--     a slide whistle, dust, "GOT HIM! 🕳️". Only a window: you keep running, the camera and your controls stay yours
--   HOME: "SAFE! 🎉" (the server's toast): the egg jumps from your head into the incubator, confetti falls (the music
--     calms down: ChasePressure)
-- And the first charge's tip (the player's "Tip" attribute is "dodge"): arrows sliding sideways, "DODGE!".
-- (The TRAP tip lives on the TRAP button.) Nothing blinks, nothing flashes white.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local Net = require(Shared.Net)
local Rules = require(script.Parent.ChaseWowRules)
local Layout = require(script.Parent.Layout)
local FxBudget = require(script.Parent.FxBudget)
local Sfx = require(script.Parent.Sfx)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local cfg = Config.CHASE_HOME
local ChaseWow = {}

local FONT = Enum.Font.FredokaOne
local GREEN = Color3.fromRGB(140, 255, 150)
local DIRT = Config.LAYERS[2].color
local REPLAY_RADIUS = 11 -- studs of blocks around the hole copied into the window
local REPLAY_MAX_BLOCKS = 140
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 120, 120), Color3.fromRGB(255, 200, 90), Color3.fromRGB(140, 230, 140),
	Color3.fromRGB(120, 190, 255), Color3.fromRGB(210, 150, 255),
}

local gui: ScreenGui
local phone = false

-- is this nest's badger chasing me?
local function chasingMe(folder: Instance): boolean
	return player:GetAttribute("Chased") == "badger" and player:GetAttribute("ChasedBy") == folder.Name
end

-- ---------------- THEFT: the ground quakes ----------------
local quakeAt = -math.huge
local function quake()
	quakeAt = os.clock()
end

-- ---------------- HOLE: the replay window ----------------
local window: Frame
local windowScale: UIScale
local view: ViewportFrame
local replayCam: Camera
local caption: TextLabel
local replayBusy = false

local function buildWindow()
	window = Instance.new("Frame")
	window.Name = "HoleReplay"
	window.BackgroundColor3 = Color3.fromRGB(40, 30, 25)
	window.BorderSizePixel = 0
	window.Visible = false
	window.ZIndex = 20
	window.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = window
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(255, 200, 90)
	stroke.Parent = window
	windowScale = Instance.new("UIScale")
	windowScale.Scale = 0
	windowScale.Parent = window
	view = Instance.new("ViewportFrame")
	view.Size = UDim2.new(1, -12, 1, -12)
	view.Position = UDim2.fromOffset(6, 6)
	view.BackgroundColor3 = Color3.fromRGB(150, 200, 255)
	view.Ambient = Color3.fromRGB(170, 170, 170)
	view.LightColor = Color3.fromRGB(255, 245, 230)
	view.LightDirection = Vector3.new(-0.4, -1, -0.3)
	view.ZIndex = 21
	view.Parent = window
	local vc = Instance.new("UICorner")
	vc.CornerRadius = UDim.new(0, 14)
	vc.Parent = view
	replayCam = Instance.new("Camera")
	replayCam.FieldOfView = 50
	replayCam.Parent = view
	view.CurrentCamera = replayCam
	caption = Instance.new("TextLabel")
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -8)
	caption.Size = UDim2.new(1, -16, 0.2, 0)
	caption.BackgroundTransparency = 1
	caption.Font = FONT
	caption.Text = "GOT HIM! 🕳️"
	caption.TextColor3 = GREEN
	caption.TextStrokeTransparency = 0.2
	caption.TextScaled = true
	caption.ZIndex = 22
	caption.Parent = window
end

-- a copy of the field around the hole and of the badger; the badger copy follows the real one every frame
local function fillReplay(badger: Model): (Model, { BasePart })
	for _, c in view:GetChildren() do
		if not c:IsA("Camera") and not c:IsA("UICorner") then c:Destroy() end
	end
	local at = badger:GetPivot().Position
	local blocks = workspace:FindFirstChild("Blocks")
	local n = 0
	if blocks then
		for _, b in blocks:GetChildren() do
			if n >= REPLAY_MAX_BLOCKS then break end
			if b:IsA("BasePart") and (b.Position - at).Magnitude <= REPLAY_RADIUS then
				local copy = b:Clone()
				for _, d in copy:GetChildren() do d:Destroy() end -- no cracks or decals
				copy.Parent = view
				n += 1
			end
		end
	end
	local copy = badger:Clone()
	for _, d in copy:GetDescendants() do
		if d:IsA("BillboardGui") or d:IsA("Script") or d:IsA("LocalScript") then d:Destroy() end
	end
	copy.Parent = view
	-- a puff of dust in the window
	local dust: { BasePart } = {}
	for _ = 1, FxBudget.count(Config.FX, 10, phone) do
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Color = DIRT
		p.Material = Config.LAYERS[2].material
		p.CFrame = CFrame.new(at)
		p:SetAttribute("vx", (math.random() - 0.5) * 10)
		p:SetAttribute("vy", 6 + math.random() * 6)
		p:SetAttribute("vz", (math.random() - 0.5) * 10)
		p.Parent = view
		table.insert(dust, p)
	end
	return copy, dust
end

local function replay(folder: Instance)
	if replayBusy then return end
	local badger = folder:FindFirstChild("Badger") :: Model?
	if not badger or not badger.PrimaryPart then return end
	replayBusy = true
	local copy, dust = fillReplay(badger)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	-- look from your side, so it is the hole you just dug
	local side = if root then (root.Position - badger:GetPivot().Position) * Vector3.new(1, 0, 1) else Vector3.new(1, 0, 0)
	local dir = if side.Magnitude > 0.5 then side.Unit else Vector3.new(1, 0, 0)
	Sfx.play("badger_whistle")
	window.Visible = true
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - start
		if t >= Rules.REPLAY or not badger.Parent then
			conn:Disconnect()
			window.Visible = false
			windowScale.Scale = 0
			replayBusy = false
			return
		end
		windowScale.Scale = Rules.replayOpen(t)
		local pivot = badger:GetPivot()
		copy:PivotTo(pivot)
		local dist, height = Rules.replayCamera(t)
		local look = pivot.Position - Vector3.new(0, 1, 0)
		replayCam.CFrame = CFrame.lookAt(look + dir * dist + Vector3.new(0, height, 0), look)
		for _, p in dust do
			local vy = (p:GetAttribute("vy") :: number) - 30 * dt
			p:SetAttribute("vy", vy)
			p.Position += Vector3.new(p:GetAttribute("vx") :: number, vy, p:GetAttribute("vz") :: number) * dt
		end
	end)
end

-- ---------------- the first charge: DODGE! ----------------
local dodge: TextLabel
local dodgeLeft: TextLabel
local dodgeRight: TextLabel
local dodgeAt = 0

local function bigLabel(text: string, size: UDim2): TextLabel
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Size = size
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.Text = text
	t.TextColor3 = Color3.fromRGB(255, 235, 120)
	t.TextStrokeTransparency = 0.1
	t.TextStrokeColor3 = Color3.fromRGB(60, 30, 10)
	t.TextScaled = true
	t.Visible = false
	t.ZIndex = 15
	t.Parent = gui
	return t
end

local function buildDodge()
	dodge = bigLabel("DODGE! ↔️", UDim2.fromScale(0.34, 0.09))
	dodgeLeft = bigLabel("⬅️", UDim2.fromScale(0.1, 0.1))
	dodgeRight = bigLabel("➡️", UDim2.fromScale(0.1, 0.1))
	for _, t in { dodge, dodgeLeft, dodgeRight } do
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = 64
		cap.Parent = t
	end
end

local function showDodge(on: boolean)
	if on and not dodge.Visible then dodgeAt = os.clock() end
	dodge.Visible, dodgeLeft.Visible, dodgeRight.Visible = on, on, on
end

-- ---------------- HOME: the egg jumps in, confetti ----------------
local function eggHome(eggId: string, from: Vector3, to: Vector3)
	local egg = Models.egg(eggId, CFrame.new(from))
	for _, p in egg:GetDescendants() do
		if p:IsA("BasePart") then p.CanCollide, p.CanQuery, p.CanTouch = false, false, false end
	end
	egg.Parent = workspace:FindFirstChild("FX") or workspace
	local dur = cfg.eggJump
	local start = os.clock()
	local spin = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - start
		spin += dt * 9
		egg:PivotTo(CFrame.new(Rules.eggArc(t, dur, from, to, 5)) * CFrame.Angles(0, spin, math.sin(spin) * 0.3))
		if t >= dur then
			conn:Disconnect()
			egg:Destroy()
		end
	end)
	Sfx.play("safe")
	-- confetti falling from the top middle of the screen
	local pieces: { { f: Frame, r1: number, r2: number, spin: number } } = {}
	for _ = 1, FxBudget.count(Config.FX, Rules.CONFETTI, phone) do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Size = UDim2.fromOffset(if phone then 8 else 12, if phone then 12 else 18)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = CONFETTI_COLORS[math.random(1, #CONFETTI_COLORS)]
		f.ZIndex = 30
		f.Parent = gui
		table.insert(pieces, { f = f, r1 = math.random(), r2 = math.random(), spin = (math.random() - 0.5) * 400 })
	end
	local cStart = os.clock()
	local cConn: RBXScriptConnection
	cConn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - cStart
		local alive = false
		for _, c in pieces do
			local x, y = Rules.confetti(t, c.r1, c.r2)
			if x and y then
				alive = true
				c.f.Position = UDim2.fromScale(x, y)
				c.f.Rotation = c.spin * t
			elseif c.f.Parent then
				c.f:Destroy()
			end
		end
		if not alive then cConn:Disconnect() end
	end)
end

-- ---------------- wiring ----------------
local function watchNest(folder: Instance)
	if not folder:IsA("Folder") or not string.match(folder.Name, "^Nest%d+$") then return end
	folder:GetAttributeChangedSignal("Badger"):Connect(function()
		if not chasingMe(folder) then return end
		local state = folder:GetAttribute("Badger")
		if state == "shout" then
			quake()
		elseif state == "trapped" then
			replay(folder)
		end
	end)
end

function ChaseWow.start(hudGui: ScreenGui)
	gui = hudGui
	phone = Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
	buildWindow()
	buildDodge()
	if not cfg.on then return end
	for _, c in workspace:GetChildren() do watchNest(c) end
	workspace.ChildAdded:Connect(watchNest)
	Net.get("EggHome").OnClientEvent:Connect(eggHome)
	player:GetAttributeChangedSignal("Tip"):Connect(function()
		showDodge(player:GetAttribute("Tip") == "dodge")
	end)
	RunService:BindToRenderStep("ChaseQuake", Enum.RenderPriority.Camera.Value + 2, function()
		local x, y = Rules.quake(os.clock() - quakeAt, cfg.quake, GuiService.ReducedMotionEnabled)
		if x ~= 0 or y ~= 0 then camera.CFrame *= CFrame.new(x, y, 0) end
	end)
	RunService.RenderStepped:Connect(function()
		if not dodge.Visible then return end
		local s = Rules.dodgeSlide(os.clock() - dodgeAt)
		dodgeLeft.Position = UDim2.fromScale(0.5 - 0.22 - 0.06 * s, 0.42)
		dodgeRight.Position = UDim2.fromScale(0.5 + 0.22 + 0.06 * s, 0.42)
		dodge.Position = UDim2.fromScale(0.5, 0.42)
	end)
end

-- the replay window's place (Layout: over the toasts, under the goal bar)
function ChaseWow.apply(s: Layout.Sizes)
	if not window then return end
	local r = s.replay
	window.AnchorPoint = Vector2.new(0.5, 0.5) -- it grows open from its middle
	window.Position = UDim2.fromOffset(r.x + r.w / 2, r.y + r.h / 2)
	window.Size = UDim2.fromOffset(r.w, r.h)
end

return ChaseWow
