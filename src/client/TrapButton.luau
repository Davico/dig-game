--!strict
-- The TRAP button (the "chase home" probe): while a badger chases you, a big round button right above the jump button
-- (the F key on a computer). One press digs the floor block you just ran over (the server picks it, never the one under
-- your feet), and the badger falls into it. It recharges in Config.CHASE_HOME.trapCooldown seconds: the dark part
-- shrinks away. Grey where nothing can be dug (off the field's grass and dirt). Layout places it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local TrapRules = require(Shared.TrapRules)
local Layout = require(script.Parent.Layout)
local DigFx = require(script.Parent.DigFx)
local Sfx = require(script.Parent.Sfx)

local player = Players.LocalPlayer
local TrapButton = {}
local READY = Color3.fromRGB(255, 138, 61)
local GREY = Color3.fromRGB(130, 130, 130)

local button: TextButton
local shade: Frame
local scale: UIScale
local readyAt = 0
local cooldown = Config.CHASE_HOME.trapCooldown
local waiting = false -- pressed, the server has not answered yet

function TrapButton.visible(): boolean
	return Config.CHASE_HOME.on and player:GetAttribute("Chased") == "badger"
end

local function feet(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return nil end
	local legs = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight else 2
	return root.Position - Vector3.new(0, legs + root.Size.Y / 2, 0)
end

local function usable(): boolean
	local f = feet()
	return f ~= nil and TrapRules.canTrapAt(f)
end

local function bump(to: number)
	scale.Scale = to
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

local function press()
	if not TrapButton.visible() or waiting or os.clock() < readyAt then return end
	if not usable() then
		bump(0.9) -- grey: nothing to dig here
		return
	end
	waiting = true
	Net.get("Trap"):FireServer()
	task.delay(1, function() waiting = false end) -- never stuck if the answer gets lost
end

-- onVisible: the button appeared or went away (the Hud lays out again: toasts and the list make room)
function TrapButton.start(gui: ScreenGui, onVisible: () -> ())
	button = Instance.new("TextButton")
	button.Name = "Trap"
	button.Font = Enum.Font.FredokaOne
	button.TextColor3 = Color3.new(1, 1, 1)
	button.TextStrokeTransparency = 0.3
	button.TextScaled = true
	button.TextWrapped = true
	button.AutoButtonColor = true
	button.BackgroundColor3 = READY
	button.ClipsDescendants = true
	button.Visible = false
	button.Text = if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then "🕳️\nTRAP (F)" else "🕳️\nTRAP"
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(40, 30, 20)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local pad = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(pad :: any)[side] = UDim.new(0.14, 0)
	end
	pad.Parent = button
	scale = Instance.new("UIScale")
	scale.Parent = button
	-- the recharge: a dark part over the button that shrinks down to nothing
	shade = Instance.new("Frame")
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.new(0, 0, 1, 0)
	shade.Size = UDim2.fromScale(1, 0)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.ZIndex = 2
	shade.Parent = gui -- placed over the button in TrapButton.apply (the button's padding would shrink it)

	button.Activated:Connect(press)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == Enum.KeyCode.F then press() end
	end)
	Net.get("Trap").OnClientEvent:Connect(function(seconds: number, ix: number?, iy: number?, iz: number?)
		waiting = false
		if seconds > 0 then
			readyAt = os.clock() + seconds
			cooldown = seconds
			bump(1.15)
			if ix and iy and iz then
				DigFx.broke(ix, iy, iz, true)
				Sfx.play("block_break", { at = Grid.toWorld(ix, iy, iz) })
			end
		else
			bump(0.9)
		end
	end)
	local function onChased()
		local on = TrapButton.visible()
		button.Visible = on
		shade.Visible = on
		if on then readyAt = 0 end
		onVisible()
	end
	player:GetAttributeChangedSignal("Chased"):Connect(onChased)
	onChased()
	RunService.RenderStepped:Connect(function()
		if not button.Visible then return end
		local k = TrapRules.charging(readyAt, cooldown, os.clock())
		shade.Size = UDim2.fromOffset(button.AbsoluteSize.X, button.AbsoluteSize.Y * k)
		local ok = usable()
		button.BackgroundColor3 = if ok then READY else GREY
		button.TextTransparency = if ok and k == 0 then 0 else 0.35
	end)
end

function TrapButton.apply(s: Layout.Sizes)
	Layout.place(button, s.trap)
	local cap = button:FindFirstChildOfClass("UITextSizeConstraint") or Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = s.trapText
	cap.Parent = button
	shade.AnchorPoint = Vector2.new(0, 1)
	shade.Position = UDim2.fromOffset(s.trap.x, s.trap.y + s.trap.h)
	local c = shade:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = shade
end

return TrapButton
