--!strict
-- Smooth movement for nest guards (the badger). The server moves only the guard's anchored PrimaryPart (the rest is
-- welded to it); its updates arrive in steps, so here the part glides toward the newest one every frame.
-- A big jump (back home after a field reset) is not smoothed.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GuardView = {}
local RATE = 18 -- higher follows closer (and shows more of the steps)
local SNAP = 12 -- studs: farther than this, just jump there

type Follow = { root: BasePart, target: CFrame, shown: CFrame, mine: CFrame? }
local follows: { [BasePart]: Follow } = {}

local function watch(model: Instance)
	if not model:IsA("Model") then return end
	local root = model.PrimaryPart
	if not root then
		-- its parts may arrive a moment after the model
		local c: RBXScriptConnection
		c = model:GetPropertyChangedSignal("PrimaryPart"):Connect(function()
			c:Disconnect()
			watch(model)
		end)
		return
	end
	if follows[root] then return end
	local f: Follow = { root = root, target = root.CFrame, shown = root.CFrame, mine = nil }
	follows[root] = f
	root:GetPropertyChangedSignal("CFrame"):Connect(function()
		if root.CFrame ~= f.mine then f.target = root.CFrame end -- from the server, not our own smoothing
	end)
end

function GuardView.start()
	for _, m in CollectionService:GetTagged("Guard") do watch(m) end
	CollectionService:GetInstanceAddedSignal("Guard"):Connect(watch)
	RunService.RenderStepped:Connect(function(dt: number)
		for root, f in follows do
			if not root.Parent then
				follows[root] = nil
				continue
			end
			if (f.target.Position - f.shown.Position).Magnitude > SNAP then
				f.shown = f.target
			else
				f.shown = f.shown:Lerp(f.target, 1 - math.exp(-RATE * dt))
			end
			if f.shown ~= root.CFrame then
				f.mine = f.shown
				root.CFrame = f.shown
			end
		end
	end)
end

return GuardView
