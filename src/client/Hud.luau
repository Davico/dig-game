--!strict
-- On-screen goal, coins and short messages. Big and simple: kids who can barely read.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)

local player = Players.LocalPlayer
local Hud = {}
local FONT = Enum.Font.FredokaOne

local function corner(parent: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end
local function stroke(parent: Instance, t: number)
	local s = Instance.new("UIStroke")
	s.Thickness = t
	s.Color = Color3.fromRGB(40, 30, 20)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end
local function label(parent: Instance, text: string, size: number, color: Color3?): TextLabel
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = FONT
	t.Text = text
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextSize = size
	t.TextStrokeTransparency = 0.3
	t.Parent = parent
	return t
end

function Hud.start(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- goal bar
	local goal = Instance.new("Frame")
	goal.AnchorPoint = Vector2.new(0.5, 0)
	goal.Position = UDim2.new(0.5, 0, 0, 12)
	goal.Size = UDim2.new(0.62, 0, 0, 54)
	goal.BackgroundColor3 = Color3.fromRGB(255, 214, 92)
	goal.Visible = false
	goal.Parent = gui
	corner(goal, 16)
	stroke(goal, 3)
	local goalText = label(goal, "", 26, Color3.fromRGB(60, 40, 20))
	goalText.TextStrokeTransparency = 1
	goalText.Size = UDim2.new(1, -20, 1, 0)
	goalText.Position = UDim2.fromOffset(10, 0)
	goalText.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 28
	cap.Parent = goalText

	local function showGoal()
		local n = player:GetAttribute("Goal") :: number?
		local text = n and Config.GOALS[n]
		if not text then
			goal.Visible = false
			return
		end
		goalText.Text = "🎯 " .. text
		goal.Visible = true
		goal.Size = UDim2.new(0.68, 0, 0, 62)
		TweenService:Create(goal, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Size = UDim2.new(0.62, 0, 0, 54) }):Play()
	end
	player:GetAttributeChangedSignal("Goal"):Connect(showGoal)
	showGoal()

	-- coins
	local coinBox = Instance.new("Frame")
	coinBox.AnchorPoint = Vector2.new(0, 1)
	coinBox.Position = UDim2.new(0, 14, 1, -14)
	coinBox.Size = UDim2.fromOffset(190, 56)
	coinBox.BackgroundColor3 = Color3.fromRGB(60, 45, 30)
	coinBox.BackgroundTransparency = 0.15
	coinBox.Parent = gui
	corner(coinBox, 16)
	local coinText = label(coinBox, "💰 0", 32, Color3.fromRGB(255, 220, 90))
	coinText.Size = UDim2.fromScale(1, 1)
	task.spawn(function()
		local ls = player:WaitForChild("leaderstats")
		local c = ls:WaitForChild("Coins") :: IntValue
		local last = c.Value
		local function update()
			coinText.Text = "💰 " .. tostring(c.Value)
			local diff = c.Value - last
			last = c.Value
			if diff > 0 then
				local pop = label(gui, "+" .. diff, 26, Color3.fromRGB(255, 230, 120))
				pop.AnchorPoint = Vector2.new(0, 1)
				pop.Position = UDim2.new(0, 210, 1, -24)
				pop.Size = UDim2.fromOffset(80, 30)
				TweenService:Create(pop, TweenInfo.new(0.9), { Position = UDim2.new(0, 210, 1, -70), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
				task.delay(1, pop.Destroy, pop)
			end
		end
		update()
		c.Changed:Connect(update)
	end)

	-- carrying hint
	local carry = label(gui, "🥚 You have an egg! Go to your plot 🏠", 26, Color3.fromRGB(180, 255, 180))
	carry.AnchorPoint = Vector2.new(0.5, 1)
	carry.Position = UDim2.new(0.5, 0, 1, -90)
	carry.Size = UDim2.new(0.8, 0, 0, 34)
	carry.Visible = false
	player:GetAttributeChangedSignal("Carrying"):Connect(function()
		carry.Visible = player:GetAttribute("Carrying") ~= nil
	end)

	-- toasts
	local toastList = Instance.new("Frame")
	toastList.BackgroundTransparency = 1
	toastList.AnchorPoint = Vector2.new(0.5, 0)
	toastList.Position = UDim2.new(0.5, 0, 0, 80)
	toastList.Size = UDim2.new(0.7, 0, 0, 200)
	toastList.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 6)
	layout.Parent = toastList
	Net.get("Toast").OnClientEvent:Connect(function(text: string, color: Color3?)
		if #toastList:GetChildren() > 4 then return end
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, 0, 0, 40)
		f.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
		f.BackgroundTransparency = 0.25
		f.Parent = toastList
		corner(f, 12)
		local t = label(f, text, 22, color)
		t.Size = UDim2.new(1, -16, 1, 0)
		t.Position = UDim2.fromOffset(8, 0)
		t.TextScaled = true
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = 24
		c.Parent = t
		task.delay(3.2, function()
			TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.45)
			f:Destroy()
		end)
	end)
	return gui
end

return Hud
