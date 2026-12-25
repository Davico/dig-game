--!strict
-- Glowing crystal blocks near you get little shards and a soft light. The server marks them (attribute "Glow");
-- only the nearest few are lit (Config.CRYSTAL.lights, fewer on phones), from a pool, so lights stay cheap.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Pool = require(script.Parent.Pool)
local FxBudget = require(script.Parent.FxBudget)
local Layout = require(script.Parent.Layout)
local GlowPick = require(script.Parent.GlowPick)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local CrystalGlow = {}
local AWAY = CFrame.new(0, -300, 0)
local B = Config.BLOCK
local cfg = Config.CRYSTAL

type Glow = { shards: { Part }, light: PointLight, block: BasePart? }

local function buildGlow(folder: Instance): Glow
	local shards: { Part } = {}
	for i = 1, cfg.shards do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = cfg.glowColor:Lerp(Color3.new(1, 1, 1), 0.25 * (i - 1))
		p.Size = Vector3.new(0.45, 1.2 + 0.35 * i, 0.45)
		p.CFrame = AWAY
		p.Name = "Shard"
		p.Parent = folder
		table.insert(shards, p)
	end
	local light = Instance.new("PointLight")
	light.Color = cfg.glowColor
	light.Range = cfg.lightRange
	light.Brightness = cfg.lightBrightness
	light.Shadows = false
	light.Enabled = false
	light.Parent = shards[1]
	return { shards = shards, light = light, block = nil }
end

local function hide(g: Glow)
	for _, p in g.shards do p.CFrame = AWAY end
	g.light.Enabled = false
	g.block = nil
end

-- shards stick out of the face that looks toward us, leaning a little apart
local function place(g: Glow, block: BasePart, toward: Vector3)
	local n = GlowPick.face(block.Position, toward)
	local up = if math.abs(n.Y) > 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local side = n:Cross(up).Unit
	local base = block.Position + n * (B / 2)
	for i, p in g.shards do
		local off = side * ((i - (#g.shards + 1) / 2) * 0.9) + up * (((i % 2) - 0.5) * 0.8)
		local at = base + off + n * (p.Size.Y / 2 - 0.2)
		local lean = side * ((i - (#g.shards + 1) / 2) * 0.35)
		p.CFrame = CFrame.lookAt(at, at + (n + lean)) * CFrame.Angles(-math.pi / 2, 0, 0)
	end
	g.light.Enabled = true
	g.block = block
end

function CrystalGlow.start()
	local blocks = workspace:WaitForChild("Blocks")
	local folder = Instance.new("Folder")
	folder.Name = "CrystalGlow"
	folder.Parent = workspace:WaitForChild("FX")
	local phone = Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
	local max = FxBudget.count(Config.FX, cfg.lights, phone)
	local pool = Pool.new(function() return buildGlow(folder) end, max, hide)
	local spots: { [BasePart]: Vector3 } = {}
	local lit: { [BasePart]: Glow } = {}

	local function watch(c: Instance)
		if c:IsA("BasePart") and c:GetAttribute("Glow") == true then spots[c] = c.Position end
	end
	for _, c in blocks:GetChildren() do watch(c) end
	blocks.ChildAdded:Connect(watch)
	blocks.ChildRemoved:Connect(function(c: Instance)
		if not c:IsA("BasePart") then return end
		spots[c] = nil
		local g = lit[c]
		if g then
			lit[c] = nil
			hide(g)
			Pool.give(pool, g)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.4)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local from = if root then root.Position else camera.CFrame.Position
			local want: { [BasePart]: boolean } = {}
			for _, b in GlowPick.nearest(spots, from, max, cfg.radius) do want[b] = true end
			for b, g in lit do
				if not want[b] then
					lit[b] = nil
					hide(g)
					Pool.give(pool, g)
				end
			end
			for b in want do
				if not lit[b] then
					local g = Pool.take(pool) -- never more than max are wanted, so nothing is stolen
					place(g, b, from)
					lit[b] = g
				end
			end
		end
	end)
end

return CrystalGlow
