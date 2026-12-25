--!strict
-- A floating arrow next to the player that points at the current goal: pit, nest, plot, incubator, shop.
-- Client only; drawn on top of everything, so it also shows through dirt. GuideTarget picks where it points.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local GuideTarget = require(script.Parent.GuideTarget)
local Reveal = require(script.Parent.Reveal)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Guide = {}

local DISTANCE = 5 -- studs from the player
local HIDE_WITHIN = 8 -- close enough: no arrow
local COLOR = Color3.fromRGB(255, 220, 60)
local FIELD_HALF = Config.FIELD.size * Config.BLOCK / 2
local CRYSTAL_TOP = (function(): number
	for _, l in Config.LAYERS do
		if l.glow then return -l.from * Config.BLOCK end
	end
	return -math.huge
end)()

local function myPlot(): Folder?
	for _, f in workspace:GetChildren() do
		if f:IsA("Folder") and f:GetAttribute("OwnerId") == player.UserId then return f end
	end
	return nil
end

local function gather(root: BasePart, sticky: number?): GuideTarget.World
	local me = root.Position
	local plot = myPlot()
	local incubators: { GuideTarget.IncubatorInfo } = {}
	local plotPos: Vector3? = nil
	local shopPos: Vector3? = nil
	if plot then
		local floor = plot:FindFirstChild("Floor") :: BasePart?
		plotPos = floor and floor.Position
		local shop = plot:FindFirstChild("Shop") :: BasePart?
		shopPos = shop and shop.Position
		for k = 1, Config.INCUBATORS do
			local dome = plot:FindFirstChild(`Incubator{k}`) :: BasePart?
			if dome then
				table.insert(incubators, { pos = dome.Position, hasEgg = dome:GetAttribute("HasEgg") == true, ready = dome:GetAttribute("Ready") == true })
			end
		end
	end
	local nests: { GuideTarget.NestInfo } = {}
	for i, d in Config.NESTS do
		local folder = workspace:FindFirstChild(`Nest{i}`)
		table.insert(nests, { index = i, pos = Grid.toWorld(d.ix, d.iy, d.iz), hasEgg = folder ~= nil and folder:GetAttribute("HasEgg") == true, kind = d.kind })
	end
	return {
		goal = player:GetAttribute("Goal") :: number?,
		carrying = player:GetAttribute("Carrying") ~= nil,
		me = me,
		inField = math.abs(me.X) < FIELD_HALF and math.abs(me.Z) < FIELD_HALF,
		pit = Vector3.new(0, 2, 0),
		plot = plotPos,
		incubators = incubators,
		shop = shopPos,
		nests = nests,
		stickyNest = sticky,
		chased = player:GetAttribute("Chased") :: string?,
		inCrystal = me.Y - 2 < CRYSTAL_TOP, -- the root is about 2 studs above the feet
	}
end

-- the arrow: a shaft and two arms (">") made of boxes, so its direction depends only on our CFrame
local function buildArrow(): (Part, { BoxHandleAdornment })
	local anchor = Instance.new("Part")
	anchor.Name = "GoalArrow"
	anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = true, false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Parent = workspace
	local pieces: { BoxHandleAdornment } = {}
	local arm = math.rad(38)
	local tip = CFrame.new(0, 0, -1.3) -- forward is -Z
	for _, spec in {
		{ size = Vector3.new(0.4, 0.4, 2.2), cf = CFrame.new(0, 0, 0.3) },
		{ size = Vector3.new(0.4, 0.4, 1.5), cf = tip * CFrame.Angles(0, arm, 0) * CFrame.new(0, 0, 0.6) },
		{ size = Vector3.new(0.4, 0.4, 1.5), cf = tip * CFrame.Angles(0, -arm, 0) * CFrame.new(0, 0, 0.6) },
	} do
		local b = Instance.new("BoxHandleAdornment")
		b.Adornee = anchor
		b.AlwaysOnTop = true
		b.ZIndex = 5
		b.Color3 = COLOR
		b.Transparency = 0.1
		b.Size = spec.size
		b.CFrame = spec.cf
		b.Visible = false
		b.Parent = anchor
		table.insert(pieces, b)
	end
	return anchor, pieces
end

function Guide.start()
	local anchor, pieces = buildArrow()
	local target: Vector3? = nil
	local sticky: number? = nil
	local shown = false
	local function show(on: boolean)
		if shown == on then return end
		shown = on
		for _, p in pieces do p.Visible = on end
	end

	task.spawn(function()
		while true do
			task.wait(0.2)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				target, sticky = GuideTarget.pick(gather(root, sticky))
			else
				target = nil
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local t = target
		if not root or not t or Reveal.isBusy() then
			show(false)
			return
		end
		local from = root.Position + Vector3.new(0, 1.5, 0)
		local to = t - from
		if to.Magnitude < HIDE_WITHIN then
			show(false)
			return
		end
		local dir = to.Unit
		local bob = math.sin(os.clock() * 5) * 0.35
		local pos = from + dir * (DISTANCE + bob)
		-- lay the ">" flat toward the camera so it reads well from any angle
		local toCam = camera.CFrame.Position - pos
		local up = if toCam.Magnitude > 0.1 then toCam.Unit else Vector3.yAxis
		if math.abs(up:Dot(dir)) > 0.95 then up = if math.abs(dir.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis end
		anchor.CFrame = CFrame.lookAt(pos, pos + dir, up)
		show(true)
	end)
end

return Guide
