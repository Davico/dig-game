--!strict
-- On-screen goal, coins and short messages. Big and simple: kids who can barely read.
-- Layout.luau decides where everything goes, so nothing overlaps on phones.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Layout = require(script.Parent.Layout)
local PlayerList = require(script.Parent.PlayerList)
local Sfx = require(script.Parent.Sfx)
local TrapButton = require(script.Parent.TrapButton)
local ChaseWow = require(script.Parent.ChaseWow)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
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
local function maxText(t: TextLabel, size: number)
	local c = t:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = t
end

-- what the goal bar says right now: being chased, carrying an egg and a dropped egg come before the saved goal
local function goalLine(): string?
	local chased = player:GetAttribute("Chased") :: string?
	if chased and Config.GOAL_CHASED[chased] then return Config.GOAL_CHASED[chased] end
	if player:GetAttribute("Carrying") ~= nil then return Config.GOAL_CARRYING end
	local n = player:GetAttribute("Goal") :: number?
	if n == 4 then return Config.GOAL_EGG_DROPPED end -- goal 4 without an egg: it was dropped
	return n and Config.GOALS[n]
end

function Hud.start(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets -- below the Roblox top bar, clear of notches
	gui.Parent = player:WaitForChild("PlayerGui")

	-- goal bar
	local goal = Instance.new("Frame")
	goal.BackgroundColor3 = Color3.fromRGB(255, 214, 92)
	goal.Visible = false
	goal.Parent = gui
	corner(goal, 16)
	stroke(goal, 3)
	local bump = Instance.new("UIScale")
	bump.Parent = goal
	local goalText = label(goal, "", 26, Color3.fromRGB(60, 40, 20))
	goalText.TextStrokeTransparency = 1
	goalText.Size = UDim2.new(1, -20, 1, -6)
	goalText.Position = UDim2.fromOffset(10, 3)
	goalText.TextScaled = true
	goalText.TextWrapped = true

	local function showGoal()
		local text = goalLine()
		if not text then
			goal.Visible = false
			return
		end
		local line = "🎯 " .. text
		if goal.Visible and goalText.Text == line then return end
		goalText.Text = line
		goal.Visible = true
		bump.Scale = 1.12
		TweenService:Create(bump, TweenInfo.new(0.5, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	player:GetAttributeChangedSignal("Goal"):Connect(showGoal)
	player:GetAttributeChangedSignal("Carrying"):Connect(showGoal)
	player:GetAttributeChangedSignal("Chased"):Connect(showGoal)
	showGoal()

	-- coins (top left, under the Roblox top bar: the joystick lives bottom left)
	local coinBox = Instance.new("Frame")
	coinBox.BackgroundColor3 = Color3.fromRGB(60, 45, 30)
	coinBox.BackgroundTransparency = 0.15
	coinBox.Parent = gui
	corner(coinBox, 16)
	local coinText = label(coinBox, "💰 0", 32, Color3.fromRGB(255, 220, 90))
	coinText.Size = UDim2.fromScale(1, 1)
	coinText.TextScaled = true
	local coinPad = Instance.new("UIPadding")
	coinPad.PaddingLeft, coinPad.PaddingRight = UDim.new(0, 8), UDim.new(0, 8)
	coinPad.Parent = coinBox
	task.spawn(function()
		local ls = player:WaitForChild("leaderstats")
		local c = ls:WaitForChild("Coins") :: IntValue
		-- no "+n" here: digging shows "+N" over the block, and pet income must not pop up every second
		local function update()
			coinText.Text = "💰 " .. tostring(c.Value)
		end
		update()
		c.Changed:Connect(update)
	end)

	-- pet income, quietly under the coins; hidden while there is none
	local incomeText = label(gui, "", 18, Color3.fromRGB(255, 235, 150))
	incomeText.TextScaled = true
	incomeText.Visible = false
	local function showIncome()
		local n = (player:GetAttribute("Income") :: number?) or 0
		incomeText.Visible = n > 0
		incomeText.Text = `+{math.floor(n)}/s`
	end
	player:GetAttributeChangedSignal("Income"):Connect(showIncome)
	showIncome()

	-- Home: back to your plot. Locked while carrying an egg (the server checks too and explains why).
	local HOME_COOLDOWN = 3
	local home = Instance.new("TextButton")
	home.Name = "Home"
	home.Font = FONT
	home.TextColor3 = Color3.new(1, 1, 1)
	home.TextStrokeTransparency = 0.3
	home.TextScaled = true
	home.AutoButtonColor = true
	home.Parent = gui
	corner(home, 16)
	stroke(home, 3)
	local homePad = Instance.new("UIPadding")
	homePad.PaddingTop, homePad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	homePad.Parent = home
	local homeReadyAt = 0
	local function drawHome()
		local locked = player:GetAttribute("Carrying") ~= nil
		local cooling = os.clock() < homeReadyAt
		home.Text = if locked then "🔒 Home" else "🏠 Home"
		home.BackgroundColor3 = if locked then Color3.fromRGB(130, 130, 130) else Color3.fromRGB(90, 170, 255)
		home.BackgroundTransparency = if cooling then 0.55 else 0.05
	end
	home.Activated:Connect(function()
		if os.clock() < homeReadyAt then return end
		Net.get("Home"):FireServer()
		if player:GetAttribute("Carrying") ~= nil then return end -- the server answers with a toast
		homeReadyAt = os.clock() + HOME_COOLDOWN
		drawHome()
		task.delay(HOME_COOLDOWN, drawHome)
	end)
	player:GetAttributeChangedSignal("Carrying"):Connect(drawHome)
	drawHome()

	-- sound on/off, kept in the save (the server sets the "Muted" attribute after loading)
	local soundBtn = Instance.new("TextButton")
	soundBtn.Name = "Sound"
	soundBtn.Font = FONT
	soundBtn.TextScaled = true
	soundBtn.TextColor3 = Color3.new(1, 1, 1)
	soundBtn.BackgroundColor3 = Color3.fromRGB(60, 45, 30)
	soundBtn.BackgroundTransparency = 0.15
	soundBtn.AutoButtonColor = true
	soundBtn.Parent = gui
	corner(soundBtn, 12)
	stroke(soundBtn, 3)
	local soundPad = Instance.new("UIPadding")
	soundPad.PaddingTop, soundPad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
	soundPad.Parent = soundBtn
	local function drawSound()
		soundBtn.Text = if Sfx.isMuted() then "🔇" else "🔊"
	end
	local function applyMuted()
		Sfx.setMuted(player:GetAttribute("Muted") == true)
		drawSound()
	end
	soundBtn.Activated:Connect(function()
		local muted = not Sfx.isMuted()
		Sfx.setMuted(muted)
		drawSound()
		Net.get("SetMuted"):FireServer(muted)
	end)
	player:GetAttributeChangedSignal("Muted"):Connect(applyMuted)
	applyMuted()

	-- toasts, right under the goal bar
	local toastList = Instance.new("Frame")
	toastList.BackgroundTransparency = 1
	toastList.Parent = gui
	local listLayout = Instance.new("UIListLayout")
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.Padding = UDim.new(0, 6)
	listLayout.Parent = toastList

	-- put everything where Layout says; again on rotation, resize or when the player list opens/closes
	local sizes: Layout.Sizes
	local function apply()
		local screen = gui.AbsoluteSize
		local phone = Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
		local s = Layout.compute(screen, phone, PlayerList.isOpen(), TrapButton.visible())
		sizes = s
		Layout.place(coinBox, s.coins)
		maxText(coinText, s.coinText)
		Layout.place(incomeText, s.income)
		maxText(incomeText, s.incomeText)
		Layout.place(home, s.home)
		local homeCap = home:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		homeCap.MaxTextSize = s.homeText
		homeCap.Parent = home
		Layout.place(soundBtn, s.sound)
		local soundCap = soundBtn:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
		soundCap.MaxTextSize = s.soundText
		soundCap.Parent = soundBtn
		if goal.Visible then
			TweenService:Create(goal, TweenInfo.new(0.25), { Position = UDim2.fromOffset(s.goal.x, s.goal.y), Size = UDim2.fromOffset(s.goal.w, s.goal.h) }):Play()
		else
			Layout.place(goal, s.goal)
		end
		maxText(goalText, s.goalText)
		Layout.place(toastList, s.toasts)
		for _, f in toastList:GetChildren() do
			if f:IsA("Frame") then f.Size = UDim2.new(1, 0, 0, s.toastHeight) end
		end
		PlayerList.apply(s, screen)
		TrapButton.apply(s)
		ChaseWow.apply(s)
	end

	-- replace: the server wants this one alone on screen (during a chase: one message at a time)
	Net.get("Toast").OnClientEvent:Connect(function(text: string, color: Color3?, replace: boolean?)
		local count = 0
		for _, f in toastList:GetChildren() do
			if f:IsA("Frame") then
				if replace then f:Destroy() else count += 1 end
			end
		end
		if count >= sizes.maxToasts then return end
		local f = Instance.new("Frame")
		f.Size = UDim2.new(1, 0, 0, sizes.toastHeight)
		f.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
		f.BackgroundTransparency = 0.25
		f.Parent = toastList
		corner(f, 12)
		local t = label(f, text, 22, color)
		t.Size = UDim2.new(1, -16, 1, 0)
		t.Position = UDim2.fromOffset(8, 0)
		t.TextScaled = true
		maxText(t, sizes.toastText)
		task.delay(3.2, function()
			TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(0.45)
			f:Destroy()
		end)
	end)

	PlayerList.start(gui, not Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled))
	ChaseWow.start(gui)
	TrapButton.start(gui, function()
		if sizes then apply() end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
	PlayerList.Changed:Connect(apply)
	apply()
	return gui
end

return Hud
