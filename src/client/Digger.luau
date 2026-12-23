--!strict
-- Shovel: hold click or a still finger on a block to keep digging; a tap is one hit.
-- Ladder: click or tap a wall or a ladder to place one. A moving finger only turns the camera.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local TouchGesture = require(script.Parent.TouchGesture)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Digger = {}
local DIG_GAP = Config.DIG.minInterval + 0.02 -- a little slower than the server allows, so no hit is dropped

local blocks = workspace:WaitForChild("Blocks")
local ladders = workspace:WaitForChild("Ladders")
local fx = workspace:WaitForChild("FX")

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include

local function equipped(): string?
	local char = player.Character
	local tool = char and char:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("Kind") :: string?
end

local function cast(screen: Vector2): RaycastResult?
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	params.FilterDescendantsInstances = { blocks, ladders }
	return workspace:Raycast(ray.Origin, ray.Direction * 200, params)
end

local function inReach(pos: Vector3): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - pos).Magnitude <= Config.DIG.reach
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
	local box = Instance.new("SelectionBox")
	box.LineThickness = 0.08
	box.SurfaceTransparency = 0.85
	box.Parent = fx
	local ghost = Instance.new("TrussPart")
	ghost.Anchored, ghost.CanCollide, ghost.CanQuery, ghost.CanTouch = true, false, false, false
	ghost.Size = Vector3.new(2, Config.BLOCK, 2)
	ghost.Transparency = 1
	ghost.Color = Color3.fromRGB(140, 255, 150)
	ghost.Parent = fx

	-- mouse: hold the button to dig, click to place a ladder
	local mousePointer: Vector2? = nil
	local mouseHolding = false
	-- touch: only one finger is followed; the joystick and buttons (processed input) are never followed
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
		lastDig = os.clock()
		Net.get("Dig"):FireServer(part:GetAttribute("ix"), part:GetAttribute("iy"), part:GetAttribute("iz"))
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
		if processed then return end
		local at = Vector2.new(input.Position.X, input.Position.Y)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mousePointer = at
			mouseHolding = true
			if equipped() == "Ladder" then placeLadder(at) end
		elseif input.UserInputType == Enum.UserInputType.Touch then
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

	RunService.RenderStepped:Connect(function()
		local kind = equipped()
		box.Adornee = nil
		ghost.Transparency = 1
		-- where we aim and whether we keep digging: a following finger wins over the mouse
		local pointer, holding = mousePointer, mouseHolding
		if gesture then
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
			box.Color3 = ok and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 90, 90)
			if holding and ok and os.clock() - lastDig >= DIG_GAP then sendDig(part) end
		elseif kind == "Ladder" then
			local ix, iy, iz = ladderCell(hit)
			if ix and iy and iz and Grid.inField(ix, iy, iz) then
				local pos = Grid.toWorld(ix, iy, iz)
				ghost.Position = pos
				ghost.Transparency = 0.5
				ghost.Color = inReach(pos) and Color3.fromRGB(140, 255, 150) or Color3.fromRGB(255, 110, 110)
			end
		end
	end)
end

return Digger
