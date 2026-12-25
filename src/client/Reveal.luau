--!strict
-- The big moment: a 3D egg shakes harder and harder, cracks, and the new pet pops out and spins.
-- Five tiers by rarity (Config.REVEAL, timeline in RevealPlan). Every tier is happy; nothing flashes white or flickers.
-- A tap skips to the end (not in the first 0.8 s); after a skip, closing waits 1 s.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Models = require(Shared.Models)
local Sfx = require(script.Parent.Sfx)
local SfxRules = require(script.Parent.SfxRules)
local Layout = require(script.Parent.Layout)
local RevealPlan = require(script.Parent.RevealPlan)

local Reveal = {}
local FONT = Enum.Font.FredokaOne
local camera = workspace.CurrentCamera
local busy = false

local CONFETTI_COLORS = {
	Color3.fromRGB(255, 120, 170), Color3.fromRGB(255, 215, 70), Color3.fromRGB(90, 190, 255),
	Color3.fromRGB(120, 230, 120), Color3.fromRGB(255, 150, 60), Color3.fromRGB(190, 130, 255),
}
-- crack lines on the front of the egg (x, y on a 2.6 x 3.4 shell), one more piece after each shake
local CRACK_PATH = { Vector2.new(-0.75, 0.35), Vector2.new(-0.4, 0.0), Vector2.new(-0.05, 0.4), Vector2.new(0.3, 0.02), Vector2.new(0.7, 0.38) }
local EGG_AT = CFrame.new(0, 1.2, 0)
local PET_AT = Vector3.new(0, 0.5, 0)
local SPIN = 0.4 -- turns per second

local function tween(o: Instance, t: number, props: { [string]: any }, style: Enum.EasingStyle?): Tween
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad), props)
	tw:Play()
	return tw
end

local function backOut(k: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end

local function rarityOf(id: string): Config.Rarity
	for _, r in Config.RARITIES do
		if r.id == id then return r end
	end
	return Config.RARITIES[1]
end

local function petOf(id: string): Config.PetDef?
	for _, p in Config.PETS do
		if p.id == id then return p end
	end
	return nil
end

-- a point on the front of the egg shell (facing the camera at -Z)
local function onShell(x: number, y: number): Vector3
	local rx, ry, rz = 1.3, 1.7, 1.3
	local inside = math.max(0, 1 - (x / rx) ^ 2 - (y / ry) ^ 2)
	return Vector3.new(x, y, -rz * math.sqrt(inside) - 0.03)
end

local function show(gui: ScreenGui, petId: string, rarityId: string, rate: number, eggId: string)
	busy = true
	local rarity = rarityOf(rarityId)
	local def = petOf(petId)
	local tier = Config.REVEAL[rarity.id] or Config.REVEAL.common
	local phone = Layout.isPhone(camera.ViewportSize, UserInputService.TouchEnabled)
	local plan = RevealPlan.build(tier, phone)
	local screen = gui.AbsoluteSize
	local side = math.min(screen.X * 0.6, screen.Y * 0.5)
	local centerY = 0.46

	-- background: dimmed and tinted with the rarity color, never bright
	local root = Instance.new("Frame")
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = rarity.color:Lerp(Color3.new(0, 0, 0), 0.75)
	root.BackgroundTransparency = 1
	root.ZIndex = 50
	root.Parent = gui
	tween(root, RevealPlan.FADE_IN, { BackgroundTransparency = plan.dim })

	local function centered(z: number, size: number): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, centerY)
		f.Size = UDim2.fromOffset(size, size)
		f.BackgroundTransparency = 1
		f.ZIndex = z
		f.Parent = root
		return f
	end

	-- slow light rays (rare and up): bars through the middle that fade toward their ends
	local rays = centered(51, 0)
	rays.Visible = false
	for j = 1, math.ceil(plan.rays / 2) do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(0.07, 1)
		bar.Rotation = (j - 1) * 180 / math.ceil(plan.rays / 2)
		bar.BackgroundColor3 = rarity.color
		bar.BorderSizePixel = 0
		bar.ZIndex = 51
		bar.Parent = rays
		local g = Instance.new("UIGradient")
		g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.4), NumberSequenceKeypoint.new(1, 1) })
		g.Parent = bar
	end

	-- soft glow behind the pet, inside the 3D view's square
	local glow = centered(52, 0)
	glow.BackgroundColor3 = rarity.color
	glow.BackgroundTransparency = 0.55
	local gc = Instance.new("UICorner")
	gc.CornerRadius = UDim.new(0.5, 0)
	gc.Parent = glow

	-- the 3D view
	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, centerY)
	vp.Size = UDim2.fromOffset(side, side)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 170, 170)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-1, -1.5, 1)
	vp.ZIndex = 53
	vp.Parent = root
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.4, -11), Vector3.new(0, 1.4, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam

	local egg = Models.egg(eggId, EGG_AT)
	egg.Parent = vp
	local eggDef = Config.EGGS[eggId]
	local eggColor = if eggDef then eggDef.color else Color3.new(1, 1, 1)
	local cracksShown = 0
	local function addCracks(upTo: number)
		local want = math.min(#CRACK_PATH - 1, upTo)
		while cracksShown < want do
			cracksShown += 1
			local a, b = CRACK_PATH[cracksShown], CRACK_PATH[cracksShown + 1]
			local pa, pb = onShell(a.X, a.Y), onShell(b.X, b.Y)
			local mid = (pa + pb) / 2
			local seg = Models.part({ size = Vector3.new((pb - pa).Magnitude + 0.05, 0.09, 0.05), color = Color3.fromRGB(60, 40, 30), cf = egg:GetPivot() * CFrame.lookAt(mid, mid + (pb - pa)) * CFrame.Angles(0, math.pi / 2, 0) }, egg)
			seg.Name = "Crack"
		end
	end

	type Title = { label: TextLabel, scale: UIScale }
	local function text(t: string, y: number, h: number, maxSize: number, col: Color3): Title
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromScale(0.5, y)
		l.Size = UDim2.fromScale(0.9, h)
		l.BackgroundTransparency = 1
		l.Font = FONT
		l.Text = t
		l.TextScaled = true
		l.TextColor3 = col
		l.TextStrokeTransparency = 0
		l.TextStrokeColor3 = Color3.fromRGB(30, 20, 15)
		l.TextTransparency = 1
		l.TextStrokeTransparency = 1
		l.ZIndex = 61
		l.Parent = root
		local c = Instance.new("UITextSizeConstraint")
		c.MaxTextSize = maxSize
		c.Parent = l
		local sc = Instance.new("UIScale")
		sc.Parent = l
		return { label = l, scale = sc }
	end
	local petName = if def then def.name else "New pet"
	local titles: { Title } = {
		text(`{plan.emoji} {string.upper(rarity.name)}! {plan.emoji}`, 0.105, 0.13, 56, rarity.color),
		text(petName, 0.78, 0.1, 46, Color3.new(1, 1, 1)),
		text(`+{rate} 💰 every second`, 0.875, 0.07, 30, Color3.fromRGB(255, 225, 110)),
	}
	local tapLabel = text("tap to continue", 0.95, 0.05, 20, Color3.fromRGB(230, 230, 230)).label

	type Bit = { o: any, pos: Vector3, vel: Vector3, spin: number, kind: string }
	local shards: { Bit } = {}
	local confetti: { Bit } = {}
	local pet: Model? = nil
	local cracked, popped = false, false
	local shook = 0
	local t0 = os.clock()
	local skippedAt: number? = nil
	local closed = false
	local tapShown = false
	local conn: RBXScriptConnection

	local function crack(instant: boolean)
		egg:Destroy()
		if not instant then
			Sfx.play("egg_crack")
			for i = 1, 8 do
				local a = i / 8 * math.pi * 2
				local dir = Vector3.new(math.cos(a), 0.6 + math.random() * 0.6, math.sin(a) * 0.5 - 0.5)
				local p = Models.part({ size = Vector3.new(0.7, 0.55, 0.15), color = eggColor, cf = EGG_AT * CFrame.new(dir * 0.8) }, vp)
				table.insert(shards, { o = p, pos = EGG_AT.Position + dir * 0.8, vel = dir * 7, spin = (math.random() - 0.5) * 12, kind = "shard" })
			end
		end
		rays.Visible = plan.rays > 0
		if instant then
			rays.Size = UDim2.fromOffset(side * 1.7, side * 1.7)
		else
			tween(rays, 0.5, { Size = UDim2.fromOffset(side * 1.7, side * 1.7) }, Enum.EasingStyle.Back)
		end
	end

	local function pop(instant: boolean)
		Sfx.play(SfxRules.revealSound(rarity.id))
		if def then
			local m = Models.pet(def, rarity, CFrame.new(PET_AT))
			m.Parent = vp
			pet = m
			-- a big pet (the phoenix) still fits: step the camera back until its largest side fits the view
			local size = m:GetExtentsSize()
			local fit = math.max(size.X, size.Y) * 0.62 / math.tan(math.rad(cam.FieldOfView / 2))
			if fit > 11 then cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.4, -fit), Vector3.new(0, 1.4 + (size.Y - 3) * 0.3, 0)) end
		end
		for _, title in titles do
			local l, sc = title.label, title.scale
			if instant then
				l.TextTransparency, l.TextStrokeTransparency, sc.Scale = 0, 0, 1
			else
				sc.Scale = 0.6
				tween(sc, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
				tween(l, 0.25, { TextTransparency = 0, TextStrokeTransparency = 0 })
			end
		end
		-- confetti in many colors for every tier (common is a party too)
		for _ = 1, plan.confetti do
			local f = Instance.new("Frame")
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Size = UDim2.fromOffset(7 + math.random(0, 5), 12 + math.random(0, 6))
			f.BackgroundColor3 = if math.random() < 0.3 then rarity.color else CONFETTI_COLORS[math.random(1, #CONFETTI_COLORS)]
			f.BorderSizePixel = 0
			f.ZIndex = 60
			f.Parent = root
			local start = Vector3.new(math.random(), if instant then math.random() * 0.9 else -0.05 - math.random() * 0.25, math.random() * 6)
			table.insert(confetti, { o = f, pos = start, vel = Vector3.new(0, 0.22 + math.random() * 0.2, 0), spin = (math.random() - 0.5) * 300, kind = "confetti" })
		end
	end

	local function close()
		if closed then return end
		closed = true
		conn:Disconnect()
		tween(root, 0.3, { BackgroundTransparency = 1 })
		tween(vp, 0.3, { ImageTransparency = 1 })
		for _, d in root:GetDescendants() do
			if d:IsA("TextLabel") then tween(d, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
			if d:IsA("Frame") then tween(d, 0.3, { BackgroundTransparency = 1 }) end
		end
		task.delay(0.35, function()
			root:Destroy()
			busy = false
		end)
	end

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.fromScale(1, 1)
	btn.BackgroundTransparency = 1
	btn.Text = ""
	btn.ZIndex = 70
	btn.Parent = root
	btn.Activated:Connect(function()
		local t = os.clock() - t0
		local action = RevealPlan.tap(plan, t, skippedAt)
		if action == "skip" then
			skippedAt = t
		elseif action == "close" then
			close()
		end
	end)

	conn = RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock() - t0
		local tl = RevealPlan.timeline(plan, t, skippedAt)
		-- the egg shakes, harder each time, and cracks a bit more after every shake
		if not cracked then
			local angle, hop = 0, 0
			for i, sh in plan.shakes do
				if tl >= sh.at and i > shook then
					shook = i
					if not skippedAt then Sfx.play("egg_shake", { pitch = 0.85 + 0.3 * sh.strength }) end
				end
				local k = tl - sh.at
				if k >= 0 and k < sh.dur then
					angle = math.sin(k * 30) * 0.25 * sh.strength
					hop = math.abs(math.sin(k * 15)) * 0.15 * sh.strength
				elseif k >= sh.dur then
					addCracks(math.ceil(i / #plan.shakes * (#CRACK_PATH - 1)))
				end
			end
			egg:PivotTo(EGG_AT * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, angle))
		end
		if not cracked and tl >= plan.crackAt then
			cracked = true
			crack(skippedAt ~= nil)
		end
		if not popped and tl >= plan.popAt then
			popped = true
			pop(skippedAt ~= nil)
		end
		-- glow grows after the crack, then breathes slowly
		if cracked then
			local k = math.clamp((tl - plan.crackAt) / 0.4, 0, 1)
			local breathe = math.sin(tl * plan.pulseHz * math.pi * 2)
			local size = side * plan.glow * backOut(k) * (1 + 0.04 * breathe)
			glow.Size = UDim2.fromOffset(size, size)
			glow.BackgroundTransparency = 0.6 + 0.06 * breathe
			rays.Rotation = tl * 8
		end
		-- the pet pops out and spins
		local p = pet
		if p then
			local k = math.clamp((tl - plan.popAt) / RevealPlan.GROW, 0, 1)
			if k < 1 or p:GetScale() ~= 1 then p:ScaleTo(math.max(0.05, 0.2 + 0.8 * backOut(k))) end
			p:PivotTo(CFrame.new(PET_AT) * CFrame.Angles(0, (tl - plan.popAt) * SPIN * math.pi * 2, 0))
		end
		for i = #shards, 1, -1 do
			local s = shards[i]
			s.vel -= Vector3.new(0, 25 * dt, 0)
			s.pos += s.vel * dt
			local part = s.o :: BasePart
			part.CFrame = CFrame.new(s.pos) * CFrame.Angles(tl * s.spin, tl * s.spin * 0.7, 0)
			if s.pos.Y < -4 then
				part:Destroy()
				table.remove(shards, i)
			end
		end
		for _, c in confetti do
			c.pos += c.vel * dt
			local f = c.o :: Frame
			f.Position = UDim2.fromScale(c.pos.X + math.sin(tl * 2 + c.pos.Z) * 0.02, c.pos.Y)
			f.Rotation = tl * c.spin
			f.Visible = c.pos.Y < 1.1
		end
		local canClose = RevealPlan.canClose(plan, t, skippedAt)
		if canClose and not tapShown then
			tapShown = true
			tween(tapLabel, 0.3, { TextTransparency = 0, TextStrokeTransparency = 0 })
		end
		if t >= RevealPlan.autoCloseAt(plan, skippedAt) then close() end
	end)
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
				show(gui, a[1], a[2], a[3], a[4])
			end
		end
	end)
end

return Reveal
