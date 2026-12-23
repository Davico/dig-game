--!strict
-- The big moment: the egg shakes, cracks, flashes... and the new pet appears.
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local Reveal = {}
local FONT = Enum.Font.FredokaOne
local busy = false

local function sound(id: string, volume: number, pitch: number?)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = pitch or 1
	s.Parent = SoundService
	s:Play()
	task.delay(3, s.Destroy, s)
end

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad), props)
	tw:Play()
	return tw
end

local function show(gui: ScreenGui, petName: string, rarityName: string, color: Color3, rate: number, eggId: string)
	busy = true
	local egg = Config.EGGS[eggId]
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(0, 0, 0)
	root.BackgroundTransparency = 1
	root.ZIndex = 50
	root.Parent = gui
	tween(root, 0.3, { BackgroundTransparency = 0.35 })

	local shell = Instance.new("Frame")
	shell.AnchorPoint = Vector2.new(0.5, 0.5)
	shell.Position = UDim2.fromScale(0.5, 0.5)
	shell.Size = UDim2.fromOffset(150, 190)
	shell.BackgroundColor3 = egg and egg.color or Color3.new(1, 1, 1)
	shell.ZIndex = 51
	shell.Parent = root
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = shell
	local st = Instance.new("UIStroke")
	st.Thickness = 5
	st.Color = Color3.fromRGB(50, 35, 25)
	st.Parent = shell
	for i = 1, 4 do
		local spot = Instance.new("Frame")
		spot.Size = UDim2.fromOffset(26, 26)
		spot.Position = UDim2.fromOffset(20 + (i * 37) % 100, 30 + i * 30)
		spot.BackgroundColor3 = egg and egg.spots or Color3.new(0.8, 0.8, 0.8)
		spot.ZIndex = 52
		spot.Parent = shell
		local sc = Instance.new("UICorner")
		sc.CornerRadius = UDim.new(0.5, 0)
		sc.Parent = spot
	end

	-- shake, harder and harder
	for i = 1, 3 do
		sound("rbxasset://sounds/clickfast.wav", 0.6, 0.8 + i * 0.15)
		for _ = 1, 4 + i * 2 do
			shell.Rotation = math.random(-6 * i, 6 * i)
			shell.Position = UDim2.new(0.5, math.random(-3 * i, 3 * i), 0.5, 0)
			task.wait(0.04)
		end
		shell.Rotation = 0
		shell.Position = UDim2.fromScale(0.5, 0.5)
		task.wait(0.35)
	end
	tween(shell, 0.25, { Size = UDim2.fromOffset(190, 240) }, Enum.EasingStyle.Back)
	task.wait(0.25)

	-- flash!
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.ZIndex = 60
	flash.Parent = root
	shell:Destroy()
	sound("rbxasset://sounds/electronicpingshort.wav", 0.8)
	tween(flash, 0.6, { BackgroundTransparency = 1 })

	-- glow + name
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.45)
	glow.Size = UDim2.fromOffset(10, 10)
	glow.BackgroundColor3 = color
	glow.BackgroundTransparency = 0.3
	glow.ZIndex = 53
	glow.Parent = root
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0.5, 0)
	gc.Parent = glow
	tween(glow, 0.5, { Size = UDim2.fromOffset(260, 260) }, Enum.EasingStyle.Back)

	local function text(t: string, y: number, size: number, col: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, y)
		l.Size = UDim2.new(0.9, 0, 0, size + 10)
		l.BackgroundTransparency = 1
		l.Font = FONT
		l.Text = t
		l.TextSize = size
		l.TextColor3 = col
		l.TextStrokeTransparency = 0
		l.ZIndex = 61
		l.TextTransparency = 1
		l.Parent = root
		tween(l, 0.4, { TextTransparency = 0 })
		return l
	end
	local rar = text(rarityName:upper() .. "!", 0.3, 54, color)
	rar.Rotation = -4
	text(petName, 0.45, 46, Color3.new(1, 1, 1))
	text(`+{rate} 💰 every second`, 0.58, 30, Color3.fromRGB(255, 225, 110))
	local tap = text("tap to continue", 0.72, 20, Color3.fromRGB(220, 220, 220))
	if rarityName == "Legendary" or rarityName == "Epic" then
		for _ = 1, 3 do
			task.wait(0.2)
			sound("rbxasset://sounds/electronicpingshort.wav", 0.6, 1.4)
		end
	end
	task.wait(0.8)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.ZIndex = 70
	btn.Parent = root
	local closed = false
	local function close()
		if closed then return end
		closed = true
		tween(root, 0.3, { BackgroundTransparency = 1 })
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") then tween(d, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
			if d:IsA("Frame") then tween(d, 0.3, { BackgroundTransparency = 1 }) end
		end
		task.wait(0.35)
		root:Destroy()
		busy = false
	end
	btn.Activated:Connect(close)
	tap.Text = "tap to continue"
	task.delay(5, close)
end

-- true while the egg-opening screen is up
function Reveal.isBusy(): boolean
	return busy
end

function Reveal.start(gui: ScreenGui)
	local queue = {}
	Net.get("Reveal").OnClientEvent:Connect(function(...)
		table.insert(queue, table.pack(...))
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			if not busy and #queue > 0 then
				local a = table.remove(queue, 1) :: any
				show(gui, a[1], a[2], a[3], a[4], a[5])
			end
		end
	end)
end

return Reveal
