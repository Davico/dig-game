--!strict
-- Shovel: hold click/tap on a block to dig it. Ladder: click a wall or a ladder to place one.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Digger = {}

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

	local pointer: Vector2? = nil
	local holding = false
	local lastDig = 0

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local at = Vector2.new(input.Position.X, input.Position.Y)
			pointer = at
			holding = true
			if equipped() == "Ladder" then
				local hit = cast(at)
				if hit then
					local ix, iy, iz = ladderCell(hit)
					if ix and iy and iz and inReach(Grid.toWorld(ix, iy, iz)) then Net.get("PlaceLadder"):FireServer(ix, iy, iz) end
				end
			end
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or (holding and input.UserInputType == Enum.UserInputType.Touch) then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holding = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		local kind = equipped()
		box.Adornee = nil
		ghost.Transparency = 1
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
			if holding and ok and os.clock() - lastDig >= Config.DIG.minInterval + 0.02 then
				lastDig = os.clock()
				Net.get("Dig"):FireServer(ix, part:GetAttribute("iy"), part:GetAttribute("iz"))
			end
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
