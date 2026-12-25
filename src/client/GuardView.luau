--!strict
-- Smooth movement for nest guards (the badger). The server moves only the guard's anchored PrimaryPart (the rest is
-- welded to it); its updates arrive in steps, so here the part glides toward the newest one every frame.
-- A big jump (back home after a field reset) is not smoothed. A guard with the "Hover" attribute (Echo) also bobs
-- gently up and down here, on this client only.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local GuardView = {}
local RATE = 18 -- higher follows closer (and shows more of the steps)
local SNAP = 12 -- studs: farther than this, just jump there

type Follow = { root: BasePart, target: CFrame, shown: CFrame, mine: CFrame?, hover: boolean, phase: number, pose: (() -> CFrame)? }
local BOB, BOB_HZ = 0.3, 0.8 -- studs, bobs per second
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
	local f: Follow = { root = root, target = root.CFrame, shown = root.CFrame, mine = nil, hover = model:GetAttribute("Hover") == true, phase = math.random() * 6 }
	follows[root] = f
	root:GetPropertyChangedSignal("CFrame"):Connect(function()
		if root.CFrame ~= f.mine then f.target = root.CFrame end -- from the server, not our own smoothing
	end)
end

-- an extra pose on top of where the server puts it, on this client only (client/BadgerFx: falling into a hole,
-- peeking out, sinking into the ground). nil: none
function GuardView.setPose(root: BasePart, pose: (() -> CFrame)?)
	local f = follows[root]
	if f then f.pose = pose end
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
			local show = f.shown
			if f.hover then show = show + Vector3.new(0, math.sin(os.clock() * BOB_HZ * math.pi * 2 + f.phase) * BOB, 0) end
			if f.pose then show = show * f.pose() end
			if show ~= root.CFrame then
				f.mine = show
				root.CFrame = show
			end
		end
	end)
end

return GuardView
