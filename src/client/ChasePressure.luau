--!strict
-- A chase you feel even when you do not look back: while a guard chases you (the "Chased" and "ChasedBy" attributes),
-- a loop (wings for Echo, paws for the badger) gets louder and a soft glow grows at the screen's edges as it comes
-- closer. Both follow the distance smoothly (ChasePressureRules): no blinking, and they fade away after the chase.
-- The chase music plays here too (ChaseMusicRules, Config.CHASE_MUSIC): only while chased, quieter as the guard
-- comes closer, ducked while the badger is in a hole. All through Sfx, so the sound button mutes it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Sfx = require(script.Parent.Sfx)
local Rules = require(script.Parent.ChasePressureRules)
local MusicRules = require(script.Parent.ChaseMusicRules)

local player = Players.LocalPlayer
local cfg = Config.PRESSURE
local musicCfg = Config.CHASE_MUSIC
local ChasePressure = {}

type Edge = { frame: Frame, gradient: UIGradient }

-- one soft band per side; the gradient runs from the screen edge (strongest) to clear
local function buildEdges(gui: ScreenGui): { Edge }
	local sides = {
		{ anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.new(cfg.edge, 0, 1, 0), rotation = 0 }, -- left
		{ anchor = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0), size = UDim2.new(cfg.edge, 0, 1, 0), rotation = 180 }, -- right
		{ anchor = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0), size = UDim2.new(1, 0, cfg.edge, 0), rotation = 90 }, -- top
		{ anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), size = UDim2.new(1, 0, cfg.edge, 0), rotation = -90 }, -- bottom
	}
	local edges: { Edge } = {}
	for _, s in sides do
		local f = Instance.new("Frame")
		f.AnchorPoint = s.anchor
		f.Position = s.pos
		f.Size = s.size
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.Visible = false
		f.Parent = gui
		local g = Instance.new("UIGradient")
		g.Rotation = s.rotation
		g.Parent = f
		table.insert(edges, { frame = f, gradient = g })
	end
	return edges
end

-- the chasing guard's model in its nest folder (tagged "Guard")
local function guardRoot(folderName: string?): BasePart?
	local folder = folderName and workspace:FindFirstChild(folderName)
	if not folder then return nil end
	for _, c in folder:GetChildren() do
		if c:IsA("Model") and CollectionService:HasTag(c, "Guard") then return c.PrimaryPart end
	end
	return nil
end

function ChasePressure.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ChasePressure"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true -- all the way to the screen's edges
	gui.DisplayOrder = -1 -- under the HUD
	gui.Parent = player:WaitForChild("PlayerGui")
	local edges = buildEdges(gui)

	local shown = 0
	local drawn = -1
	local kind: string? = nil -- the kind of the last chase (the glow and loop fade out in its color and sound)
	local loop: Sfx.Loop? = nil
	local function stopLoop()
		if loop then loop.stop() end
		loop = nil
	end
	local music: Sfx.Loop? = nil
	local musicKind: string? = nil
	local musicState = MusicRules.new()
	local function stopMusic()
		if music then music.stop() end
		music = nil
		musicKind = nil
		musicState = MusicRules.new()
	end

	RunService.RenderStepped:Connect(function(dt: number)
		local chased = player:GetAttribute("Chased") :: string?
		local target = 0
		local near = 0 -- how close the guard is, without the windup boost (the music)
		local guardState: string? = nil
		if chased and chased ~= musicKind then
			stopMusic()
			musicKind = chased
			local name = MusicRules.name(musicCfg, chased)
			if name then music = Sfx.loop(name, nil, 0) end
		end
		if chased then
			if chased ~= kind then
				stopLoop()
				kind = chased
				local name = Rules.sound(cfg, kind)
				if name then loop = Sfx.loop(name, nil, 0) end
				local color = Rules.color(cfg, kind)
				for _, e in edges do e.frame.BackgroundColor3 = color end
			end
			local by = player:GetAttribute("ChasedBy") :: string?
			local guard = guardRoot(by)
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if guard and root then target = Rules.closeness(cfg, (guard.Position - root.Position).Magnitude) end
			near = target
			-- the badger is about to charge (the red line on the ground): the strongest glow, wherever it is
			local nest = by and workspace:FindFirstChild(by)
			guardState = nest and nest:GetAttribute("Badger") :: string?
			target = Rules.boost(target, guardState)
		end
		if music then
			music.setVolume(MusicRules.step(musicCfg, musicState, chased ~= nil, guardState, near, dt))
			if not chased and musicState.level <= 0 then stopMusic() end
		end
		shown = Rules.approach(cfg, shown, target, dt)
		if not chased and shown < 0.01 then
			shown = 0
			stopLoop()
			kind = nil
		end
		if math.abs(shown - drawn) < 0.005 then return end
		drawn = shown
		if loop then loop.setVolume(shown) end
		local t = Rules.glowTransparency(cfg, shown)
		local seq = NumberSequence.new({ NumberSequenceKeypoint.new(0, t), NumberSequenceKeypoint.new(1, 1) })
		for _, e in edges do
			e.frame.Visible = shown > 0
			e.gradient.Transparency = seq
		end
	end)
end

return ChasePressure
