--!strict
-- Down in the crystal layer the world turns darker and magical: purple light, a soft tint and floating sparkles.
-- It fades in over a couple of blocks and about a second and a half: never a sudden change. Client only
-- (Lighting changes here are only ours). The line where it starts is where Echo stops chasing: safe again.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Layout = require(script.Parent.Layout)
local Rules = require(script.Parent.DepthMoodRules)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local DepthMood = {}
local cfg = Config.CRYSTAL

local function crystalTop(): number
	for _, l in Config.LAYERS do
		if l.glow then return -l.from * Config.BLOCK end
	end
	return -math.huge
end

function DepthMood.start()
	local top = crystalTop()
	local base = { ambient = Lighting.Ambient, outdoor = Lighting.OutdoorAmbient, brightness = Lighting.Brightness }
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "CrystalMood"
	cc.TintColor = Color3.new(1, 1, 1)
	cc.Parent = Lighting
	-- sparkles float in a box around you
	local box = Instance.new("Part")
	box.Name = "CrystalSparkles"
	box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = true, false, false, false
	box.Transparency = 1
	box.Size = Vector3.new(24, 12, 24)
	box.Parent = workspace:WaitForChild("FX")
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Shape = Enum.ParticleEmitterShape.Box
	sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparkles.Color = ColorSequence.new(cfg.glowColor, Color3.fromRGB(190, 240, 255))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.18), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Lifetime = NumberRange.new(2, 3.5)
	sparkles.Speed = NumberRange.new(0.3, 0.8)
	sparkles.Rate = 0
	sparkles.Parent = box
	local phone = Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
	local rate = if phone then cfg.sparkles / 2 else cfg.sparkles

	local shown = 0
	local applied = -1
	RunService.RenderStepped:Connect(function(dt: number)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = if root then root.Position else camera.CFrame.Position
		shown = Rules.approach(shown, Rules.blend(at.Y - 2, top, cfg.fade), dt, cfg.moodTime)
		if shown > 0 then box.CFrame = CFrame.new(at) end
		if math.abs(shown - applied) < 0.001 then return end
		applied = shown
		Lighting.Ambient = base.ambient:Lerp(cfg.ambient, shown)
		Lighting.OutdoorAmbient = base.outdoor:Lerp(cfg.outdoor, shown)
		Lighting.Brightness = base.brightness + (cfg.brightness - base.brightness) * shown
		cc.TintColor = Color3.new(1, 1, 1):Lerp(cfg.tint, shown)
		cc.Saturation = cfg.saturation * shown
		sparkles.Rate = rate * shown
	end)
end

return DepthMood
