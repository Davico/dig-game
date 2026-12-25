--!strict
-- Shovel: hold click or a still finger on a block to keep digging; a tap is one hit.
-- Ladder: click or tap a wall or a ladder to place up to Config.LADDER_STACK, straight up; the ghost shows them all.
-- A moving finger only turns the camera.
-- A finger that starts at the joystick is walking and never digs, but a second finger can dig while walking.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local DigMath = require(Shared.DigMath)
local LadderPlan = require(Shared.LadderPlan)
local NestShape = require(Shared.NestShape)
local FxBudget = require(script.Parent.FxBudget)
local TouchGesture = require(script.Parent.TouchGesture)
local DigFx = require(script.Parent.DigFx)
local Sfx = require(script.Parent.Sfx)
local SfxRules = require(script.Parent.SfxRules)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Digger = {}
local DIG_GAP = Config.DIG.minInterval + 0.02 -- a little slower than the server allows, so no hit is dropped
local CONFIRM_WAIT = 0.6 -- a block we predicted broken comes back if the server has not removed it by then
local SHRINK = 0.85

local blocks = workspace:WaitForChild("Blocks")
local ladders = workspace:WaitForChild("Ladders")
local fx = workspace:WaitForChild("FX")

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

-- our own prediction per block: total damage we expect, and blocks we already showed breaking
local predicted: { [BasePart]: number } = {}
local breaking: { [BasePart]: boolean } = {}

local function equipped(): string?
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("Kind") :: string?
end

-- the joystick's frame on screen, in the same pixels as input positions (nil: no touch controls yet)
local function joystickRect(): TouchGesture.Rect?
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local touchGui = pg and pg:FindFirstChild("TouchGui") :: ScreenGui?
	local controls = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	if not touchGui or not controls then return nil end
	for _, name in { "DynamicThumbstickFrame", "ThumbstickFrame" } do
		local f = controls:FindFirstChild(name) :: GuiObject?
		if f and f.Visible then
			local pos, size = f.AbsolutePosition, f.AbsoluteSize
			if touchGui.IgnoreGuiInset then pos -= GuiService:GetGuiInset() end
			return { x = pos.X, y = pos.Y, w = size.X, h = size.Y }
		end
	end
	return nil
end

local function walking(): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.MoveDirection.Magnitude > 0.1
end

local function cast(screen: Vector2): RaycastResult?
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	params.FilterDescendantsInstances = { blocks, ladders }
	return workspace:Raycast(ray.Origin, ray.Direction * 200, params)
end

local function shovelLevel(): number
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	local level = tool and tool:GetAttribute("Level") :: number?
	return level or 1
end

local function shovelPower(): number
	local def = Config.SHOVELS[shovelLevel()]
	return if def then def.power else 1
end

-- the "chase home" probe: while a badger chases us, a floor hit breaks grass or dirt at once (the server does the same)
local function rushHit(part: BasePart, layerName: string): boolean
	if not Config.CHASE_HOME.on or player:GetAttribute("Chased") ~= "badger" then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum then return false end
	local legs = if hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight else 2
	local feet = root.Position.Y - legs - root.Size.Y / 2
	return DigMath.rushHit(layerName, true, part.Position.Y + Config.BLOCK / 2, feet)
end

-- this shovel can dig this block at all (crystal needs an Iron Shovel, bedrock never breaks)
local function diggable(part: BasePart): boolean
	local iy = part:GetAttribute("iy") :: number?
	return iy ~= nil and DigMath.canDig(Grid.layerAt(iy), shovelLevel())
end

local function rootPos(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- the effect starts on the hit, without waiting for the server
local function predictHit(part: BasePart)
	local iy = part:GetAttribute("iy") :: number
	local layer = Grid.layerAt(iy)
	local hardness = layer.hardness
	local server = (part:GetAttribute("Damage") :: number?) or 0
	if not DigMath.canDig(layer, shovelLevel()) then
		-- "tonk", no cracks: the red box and the server's message say why
		Sfx.play("dig_blocked", { pitch = SfxRules.hitPitch(0, math.random()) })
		return
	end
	local power = if rushHit(part, layer.name) then hardness else shovelPower()
	local damage, stage, broke = DigMath.predict(server, predicted[part] or 0, power, hardness)
	predicted[part] = damage
	Sfx.play(SfxRules.digSound(layer.name), { pitch = SfxRules.hitPitch(stage, math.random()) })
	if not broke then
		DigFx.hit(part, stage, rootPos())
		return
	end
	Sfx.play("block_break", { pitch = SfxRules.hitPitch(0, math.random()) })
	if DigMath.coins(layer) > 0 then Sfx.play("coin") end
	-- show it breaking now; the block only shrinks (behind it the server has not revealed blocks yet)
	breaking[part] = true
	DigFx.broke(part:GetAttribute("ix") :: number, iy, part:GetAttribute("iz") :: number, true)
	DigFx.cracks(part, 0)
	local size = part.Size
	part.Size = size * SHRINK
	task.delay(CONFIRM_WAIT, function()
		if not part.Parent then return end
		-- the server said no (out of reach, too fast): back to what it knows
		part.Size = size
		breaking[part] = nil
		local known = (part:GetAttribute("Damage") :: number?) or 0
		predicted[part] = known
		DigFx.cracks(part, DigMath.stage(known, hardness))
	end)
end

-- cracks on the block we aim at, also from damage someone else did
local function showKnownCracks(part: BasePart)
	if breaking[part] then return end
	local iy = part:GetAttribute("iy") :: number?
	if not iy then return end
	local known = math.max((part:GetAttribute("Damage") :: number?) or 0, predicted[part] or 0)
	if known > 0 then DigFx.cracks(part, DigMath.stage(known, Grid.layerAt(iy).hardness)) end
end

local function inReach(pos: Vector3): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - pos).Magnitude <= Config.DIG.reach
end

-- cells with a ladder, and cells where one may never go (eggs, bells): the ghost shows what the server will place
local ladderCells: { [string]: boolean } = {}
local noLadder: { [string]: boolean } = {}
for _, d in Config.NESTS do
	for _, c in NestShape.noLadder(d) do noLadder[LadderPlan.key(c)] = true end
end
local function ladderKey(part: Instance): string?
	if not part:IsA("BasePart") then return nil end
	local ix, iy, iz = Grid.fromWorld(part.Position)
	return LadderPlan.key(Vector3.new(ix, iy, iz))
end

-- the ladders one tap places from this first cell (the same rules as the server)
local function ladderPlan(ix: number, iy: number, iz: number): { Vector3 }
	return LadderPlan.cells(Vector3.new(ix, iy, iz), function(c: Vector3): boolean
		if not Grid.inField(c.X, c.Y, c.Z) or DigFx.blockAt(c.X, c.Y, c.Z) then return false end
		local k = LadderPlan.key(c)
		if ladderCells[k] or noLadder[k] then return false end
		return inReach(Grid.toWorld(c.X, c.Y, c.Z))
	end, Config.LADDER_STACK)
end

-- which cell a ladder goes into for this hit
local function ladderCell(hit: RaycastResult): (number?, number?, number?)
	local part = hit.Instance
	if part:IsDescendantOf(ladders) then
		local ix, iy, iz = Grid.fromWorld(part.Position)
		return ix, iy - 1, iz -- stack on top
	end
	local ix = part:GetAttribute("ix") :: number?
	local iy = part:GetAttribute("iy") :: number?
	local iz = part:GetAttribute("iz") :: number?
	if not ix or not iy or not iz then return nil, nil, nil end
	local n = hit.Normal
	return ix + math.round(n.X), iy - math.round(n.Y), iz + math.round(n.Z)
end

function Digger.start()
	DigFx.start()
	blocks.ChildRemoved:Connect(function(c: Instance)
		if c:IsA("BasePart") then
			predicted[c] = nil
			breaking[c] = nil
		end
	end)
	-- everyone else's hits (the server sends only nearby ones; the camera may still be far away)
	Net.unreliable("DigFx").OnClientEvent:Connect(function(ix: number, iy: number, iz: number, stage: number, broke: boolean)
		local at = Grid.toWorld(ix, iy, iz)
		if not FxBudget.near((camera.CFrame.Position - at).Magnitude, Config.FX.othersRadius) then return end
		local pitch = SfxRules.hitPitch(stage, math.random())
		if broke then
			DigFx.broke(ix, iy, iz, false)
			Sfx.play("block_break", { at = at, volume = 0.6, pitch = pitch })
			return
		end
		Sfx.play(SfxRules.digSound(Grid.layerAt(iy).name), { at = at, volume = 0.6, pitch = pitch })
		local part = DigFx.blockAt(ix, iy, iz)
		if part then DigFx.hit(part, stage, camera.CFrame.Position) end -- cubes fly out of the side we see
	end)
	local box = Instance.new("SelectionBox")
	box.LineThickness = 0.08
	box.SurfaceTransparency = 0.85
	box.Parent = fx
	local ghosts: { TrussPart } = {}
	for _ = 1, Config.LADDER_STACK do
		local ghost = Instance.new("TrussPart")
		ghost.Anchored, ghost.CanCollide, ghost.CanQuery, ghost.CanTouch = true, false, false, false
		ghost.Size = Vector3.new(2, Config.BLOCK, 2)
		ghost.Transparency = 1
		ghost.Color = Color3.fromRGB(140, 255, 150)
		ghost.Parent = fx
		table.insert(ghosts, ghost)
	end
	for _, l in ladders:GetChildren() do
		local k = ladderKey(l)
		if k then ladderCells[k] = true end
	end
	ladders.ChildAdded:Connect(function(l: Instance)
		local k = ladderKey(l)
		if k then ladderCells[k] = true end
	end)
	ladders.ChildRemoved:Connect(function(l: Instance)
		local k = ladderKey(l)
		if k then ladderCells[k] = nil end
	end)

	-- mouse: hold the button to dig, click to place a ladder
	local mousePointer: Vector2? = nil
	local mouseHolding = false
	-- touch: only one finger is followed; the joystick and buttons (processed input) are never followed
	local touches: { [InputObject]: boolean } = {} -- every finger on the screen, the joystick's too
	local touchCount = 0
	local touchInput: InputObject? = nil
	local gesture: TouchGesture.Gesture? = nil
	local lastDig = 0
	local tapQueued = false

	local function placeLadder(at: Vector2)
		local hit = cast(at)
		if not hit then return end
		local ix, iy, iz = ladderCell(hit)
		if ix and iy and iz and inReach(Grid.toWorld(ix, iy, iz)) then Net.get("PlaceLadder"):FireServer(ix, iy, iz) end
	end

	local function sendDig(part: BasePart)
		if breaking[part] then return end -- already shown breaking: wait for the server
		lastDig = os.clock()
		Net.get("Dig"):FireServer(part:GetAttribute("ix"), part:GetAttribute("iy"), part:GetAttribute("iz"))
		predictHit(part)
	end

	-- one shovel hit from a tap; quick taps wait for the dig cooldown instead of getting lost
	local function tapDig(at: Vector2)
		local hit = cast(at)
		local part = hit and hit.Instance
		if not part or part:GetAttribute("ix") == nil or not inReach(part.Position) then return end
		local delay = lastDig + DIG_GAP - os.clock()
		if delay <= 0 then
			sendDig(part)
		elseif not tapQueued then
			tapQueued = true
			task.delay(delay, function()
				tapQueued = false
				if part.Parent and inReach(part.Position) then sendDig(part) end
			end)
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType == Enum.UserInputType.Touch and not touches[input] then
			touches[input] = true
			touchCount += 1
		end
		if processed then return end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mousePointer = at
			mouseHolding = true
			if equipped() == "Ladder" then placeLadder(at) end
		elseif input.UserInputType == Enum.UserInputType.Touch then
			-- walking: not a dig, and not a second finger that would stop someone else's dig
			if TouchGesture.inJoystickZone(at, joystickRect(), camera.ViewportSize) then return end
			if gesture then
				-- a second finger: pinch zoom, not digging
				TouchGesture.cancel(gesture :: TouchGesture.Gesture)
				return
			end
			local kind = equipped()
			if not kind then return end
			touchInput = input
			gesture = TouchGesture.new(kind, at, os.clock())
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			mousePointer = Vector2.new(input.Position.X, input.Position.Y)
		elseif input == touchInput and gesture then
			TouchGesture.move(gesture :: TouchGesture.Gesture, Vector2.new(input.Position.X, input.Position.Y))
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if touches[input] then
			touches[input] = nil
			touchCount -= 1
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mouseHolding = false
		elseif input == touchInput and gesture then
			local g = gesture :: TouchGesture.Gesture
			touchInput, gesture = nil, nil
			if TouchGesture.finish(g, os.clock()) then
				if g.kind == "Shovel" then
					tapDig(g.start)
				elseif g.kind == "Ladder" then
					placeLadder(g.start)
				end
			end
		end
	end)

	-- an app switch can swallow InputEnded: start counting fingers again
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(touches)
		touchCount = 0
	end)

	RunService.RenderStepped:Connect(function()
		local kind = equipped()
		box.Adornee = nil
		for _, g in ghosts do g.Transparency = 1 end
		-- where we aim and whether we keep digging: a following finger wins over the mouse
		local pointer, holding = mousePointer, mouseHolding
		if gesture then
			-- the character started walking and this is the only finger: it is the joystick after all
			if TouchGesture.walkCancels(gesture :: TouchGesture.Gesture, walking(), touchCount) then
				TouchGesture.cancel(gesture :: TouchGesture.Gesture)
			end
			local state = TouchGesture.update(gesture :: TouchGesture.Gesture, os.clock())
			pointer = if state == "cancelled" then nil else (gesture :: TouchGesture.Gesture).at
			holding = state == "digging"
		end
		if not kind or not pointer then return end
		local hit = cast(pointer :: Vector2)
		if not hit then return end
		if kind == "Shovel" then
			local part = hit.Instance
			local ix = part:GetAttribute("ix") :: number?
			if ix == nil then return end
			local ok = inReach(part.Position)
			box.Adornee = part
			box.Color3 = if ok and diggable(part :: BasePart) then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(255, 90, 90)
			showKnownCracks(part :: BasePart)
			if holding and ok and os.clock() - lastDig >= DIG_GAP then sendDig(part) end
		elseif kind == "Ladder" then
			local ix, iy, iz = ladderCell(hit)
			if ix and iy and iz and Grid.inField(ix, iy, iz) then
				local plan = ladderPlan(ix, iy, iz)
				if #plan == 0 then
					-- nothing would be placed: one red ghost where it was aimed
					ghosts[1].Position = Grid.toWorld(ix, iy, iz)
					ghosts[1].Transparency = 0.5
					ghosts[1].Color = Color3.fromRGB(255, 110, 110)
				end
				for i, c in plan do
					local g = ghosts[i]
					g.Position = Grid.toWorld(c.X, c.Y, c.Z)
					g.Transparency = 0.5
					g.Color = Color3.fromRGB(140, 255, 150)
				end
			end
		end
	end)
end

return Digger
