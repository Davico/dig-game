--!strict
-- The dig field: a grid of blocks, but only blocks next to air exist as parts (lazy reveal),
-- so even a deep field stays light. The server decides every hit.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Grid = require(Shared.Grid)
local Net = require(Shared.Net)
local DigMath = require(Shared.DigMath)
local TokenBucket = require(Shared.TokenBucket)
local LadderPlan = require(Shared.LadderPlan)
local Data = require(script.Parent.Data)
local Goals = require(script.Parent.Goals)
local Models = require(Shared.Models)

local Dig = {}
local B = Config.BLOCK
local S, D = Config.FIELD.size, Config.FIELD.depth

local air: { [number]: boolean } = {}
local damage: { [number]: number } = {}
local parts: { [number]: BasePart } = {}
local ladders: { [Player]: { BasePart } } = {}
local ladderAt: { [number]: BasePart } = {} -- cell key -> the ladder in it
local noLadder: { [number]: boolean } = {} -- cells where an egg or a bell stands
local digRate: { [Player]: TokenBucket.Bucket } = {}
local reserved: { [number]: boolean } = {} -- chamber cells (nests): stay air on every reset
local warnedAt: { [Player]: number } = {} -- the last "too hard" message: at most one every WARN_GAP seconds
local WARN_GAP = 2.5
local resetCallbacks: { () -> () } = {}
local breakCallbacks: { (Player, number, number, number) -> () } = {}

local digFx = Net.unreliable("DigFx")

local blocksFolder = Instance.new("Folder")
blocksFolder.Name = "Blocks"
blocksFolder.Parent = workspace
local laddersFolder = Instance.new("Folder")
laddersFolder.Name = "Ladders"
laddersFolder.Parent = workspace

Dig.blocksFolder = blocksFolder

local function isSolid(ix: number, iy: number, iz: number): boolean
	if not Grid.inField(ix, iy, iz) then return true end
	return not air[Grid.key(ix, iy, iz)]
end

local function exposed(ix: number, iy: number, iz: number): boolean
	if iy == 0 then return true end
	for _, n in Grid.NEIGHBORS do
		local x, y, z = ix + n[1], iy + n[2], iz + n[3]
		if Grid.inField(x, y, z) and air[Grid.key(x, y, z)] then return true end
	end
	return false
end

local function makeBlock(ix: number, iy: number, iz: number)
	local k = Grid.key(ix, iy, iz)
	if parts[k] or air[k] then return end
	local layer = Grid.layerAt(iy)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = Vector3.new(B, B, B)
	p.CFrame = CFrame.new(Grid.toWorld(ix, iy, iz))
	p.Color = ((ix + iy + iz) % 2 == 0) and layer.color or layer.color2
	if layer.glow and DigMath.glows(ix, iy, iz, Config.CRYSTAL.glowEvery) then
		p.Color = Config.CRYSTAL.glowColor
		p:SetAttribute("Glow", true) -- clients add shards and a light nearby (CrystalGlow)
	end
	p.Material = layer.material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("ix", ix)
	p:SetAttribute("iy", iy)
	p:SetAttribute("iz", iz)
	p.Name = layer.name
	p.Parent = blocksFolder
	parts[k] = p
end

local function reveal(ix: number, iy: number, iz: number)
	for _, n in Grid.NEIGHBORS do
		local x, y, z = ix + n[1], iy + n[2], iz + n[3]
		if Grid.inField(x, y, z) and not air[Grid.key(x, y, z)] then makeBlock(x, y, z) end
	end
end

function Dig.reserve(cells: { Vector3 })
	for _, c in cells do reserved[Grid.key(c.X, c.Y, c.Z)] = true end
end

function Dig.noLadders(cells: { Vector3 })
	for _, c in cells do noLadder[Grid.key(c.X, c.Y, c.Z)] = true end
end

function Dig.isAir(ix: number, iy: number, iz: number): boolean
	return not isSolid(ix, iy, iz)
end

function Dig.isLadder(ix: number, iy: number, iz: number): boolean
	if not Grid.inField(ix, iy, iz) then return false end
	local ladder: BasePart? = ladderAt[Grid.key(ix, iy, iz)]
	return ladder ~= nil
end

-- cb(player, ix, iy, iz) after a player broke a block (the badger's traps)
function Dig.onBreak(cb: (Player, number, number, number) -> ())
	table.insert(breakCallbacks, cb)
end

local function build()
	for _, p in parts do p:Destroy() end
	table.clear(parts); table.clear(air); table.clear(damage)
	for k in reserved do air[k] = true end
	for iy = 0, D - 1 do
		for iz = 0, S - 1 do
			for ix = 0, S - 1 do
				if not air[Grid.key(ix, iy, iz)] and exposed(ix, iy, iz) then makeBlock(ix, iy, iz) end
			end
		end
	end
end

-- other players nearby see the hit: cracks, little cubes and the break (the digger already drew their own)
local function tellOthers(digger: Player, ix: number, iy: number, iz: number, stage: number, broke: boolean)
	local at = Grid.toWorld(ix, iy, iz)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if p ~= digger and root and (root.Position - at).Magnitude <= Config.FX.othersRadius then
			digFx:FireClient(p, ix, iy, iz, stage, broke)
		end
	end
end

-- the break effect is drawn by the clients (Digger predicts it, DigFx for everyone else)
local function breakBlock(player: Player, ix: number, iy: number, iz: number)
	local k = Grid.key(ix, iy, iz)
	local p = parts[k]
	local layer = Grid.layerAt(iy)
	if p then p:Destroy() end
	parts[k] = nil
	damage[k] = nil
	air[k] = true
	reveal(ix, iy, iz)
	Data.addCoins(player, DigMath.coins(layer))
	Goals.done(player, 1)
	tellOthers(player, ix, iy, iz, DigMath.STAGES, true)
	for _, cb in breakCallbacks do task.spawn(cb, player, ix, iy, iz) end
end

-- where a player's feet are (the bottom of the legs)
local function feetY(char: Model, root: BasePart): number
	local hum = char:FindFirstChildOfClass("Humanoid")
	local legs = if hum and hum.RigType == Enum.HumanoidRigType.R15 then hum.HipHeight else 2
	return root.Position.Y - legs - root.Size.Y / 2
end

local function onDig(player: Player, ix: any, iy: any, iz: any)
	if typeof(ix) ~= "number" or typeof(iy) ~= "number" or typeof(iz) ~= "number" then return end
	ix, iy, iz = math.floor(ix), math.floor(iy), math.floor(iz)
	if not Grid.inField(ix, iy, iz) then return end
	local now = os.clock()
	local bucket = digRate[player]
	if not bucket then
		bucket = TokenBucket.new(1 / Config.DIG.minInterval, Config.DIG.burst, now)
		digRate[player] = bucket
	end
	if not TokenBucket.take(bucket, now) then return end
	local k = Grid.key(ix, iy, iz)
	local p = parts[k]
	if not p or air[k] then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (root.Position - p.Position).Magnitude > Config.DIG.reach then return end
	local d = Data.get(player)
	if not d then return end
	local layer = Grid.layerAt(iy)
	if not DigMath.canDig(layer, d.shovel) then
		if now - (warnedAt[player] or -math.huge) >= WARN_GAP then
			warnedAt[player] = now
			if layer.hardness == math.huge then
				Goals.toast(player, "Bedrock! Nothing can dig through this... yet 🔒")
			else
				local need = Config.SHOVELS[layer.minShovel or 1]
				Goals.toast(player, `💎 Too hard! You need an {need.name} ⛏️`)
			end
		end
		return
	end
	local power = Config.SHOVELS[d.shovel].power
	-- the "chase home" probe: a floor hit breaks grass and dirt at once while a badger chases you (a trap on the run)
	if Config.CHASE_HOME.on and DigMath.rushHit(layer.name, player:GetAttribute("Chased") == "badger", p.Position.Y + B / 2, feetY(char :: Model, root)) then
		power = layer.hardness
	end
	damage[k] = (damage[k] or 0) + power
	if damage[k] >= layer.hardness then
		breakBlock(player, ix, iy, iz)
	else
		-- clients draw the cracks from this (and predict it before it arrives)
		p:SetAttribute("Damage", damage[k])
		tellOthers(player, ix, iy, iz, DigMath.stage(damage[k], layer.hardness), false)
		if layer.hardness / power > 4 then Goals.toast(player, `{layer.name} is hard! A better shovel digs it faster ⛏️`) end
	end
end

-- one tap: up to Config.LADDER_STACK ladders straight up from this cell. The server checks every cell itself
-- (in the field, air, no ladder yet, in reach, no egg or bell); the client only says where the first one goes.
local function onLadder(player: Player, ix: any, iy: any, iz: any)
	if typeof(ix) ~= "number" or typeof(iy) ~= "number" or typeof(iz) ~= "number" then return end
	ix, iy, iz = math.floor(ix), math.floor(iy), math.floor(iz)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return end
	local from = root.Position
	local cells = LadderPlan.cells(Vector3.new(ix, iy, iz), function(c: Vector3): boolean
		if not Grid.inField(c.X, c.Y, c.Z) or isSolid(c.X, c.Y, c.Z) then return false end
		local k = Grid.key(c.X, c.Y, c.Z)
		if ladderAt[k] or noLadder[k] then return false end
		return (from - Grid.toWorld(c.X, c.Y, c.Z)).Magnitude <= Config.DIG.reach
	end, Config.LADDER_STACK)
	local list = ladders[player] or {}
	ladders[player] = list
	for _, c in cells do
		if #list >= Config.MAX_LADDERS then
			local oldest = table.remove(list, 1)
			if oldest then
				local ox, oy, oz = Grid.fromWorld(oldest.Position)
				ladderAt[Grid.key(ox, oy, oz)] = nil
				oldest:Destroy()
			end
		end
		local t = Instance.new("TrussPart")
		t.Anchored = true
		t.Size = Vector3.new(2, B, 2)
		t.CFrame = CFrame.new(Grid.toWorld(c.X, c.Y, c.Z))
		t.Color = Color3.fromRGB(176, 122, 70)
		t.Parent = laddersFolder
		table.insert(list, t)
		ladderAt[Grid.key(c.X, c.Y, c.Z)] = t
	end
end

-- the TRAP button: break this block for the player at once (the server picked it: grass or dirt the player just passed).
-- false: it is not there, or not grass or dirt
function Dig.breakFor(player: Player, ix: number, iy: number, iz: number): boolean
	if not Grid.inField(ix, iy, iz) then return false end
	local k = Grid.key(ix, iy, iz)
	local name = Grid.layerAt(iy).name
	if air[k] or not parts[k] or (name ~= "Grass" and name ~= "Dirt") then return false end
	breakBlock(player, ix, iy, iz)
	return true
end

function Dig.onReset(cb: () -> ())
	table.insert(resetCallbacks, cb)
end

function Dig.reset()
	-- bring everyone in the pit back up first
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and root.Position.Y < -1 and math.abs(root.Position.X) < S * B / 2 + 2 and math.abs(root.Position.Z) < S * B / 2 + 2 then
			root.CFrame = CFrame.new(0, 6, S * B / 2 + 10)
		end
	end
	laddersFolder:ClearAllChildren()
	table.clear(ladders)
	table.clear(ladderAt)
	build()
	for _, cb in resetCallbacks do task.spawn(cb) end
end

local function buildSurroundings()
	-- walls around the pit so you can't dig out of the field sideways
	local half, depth = S * B / 2, D * B
	local wallColor = Color3.fromRGB(120, 84, 52)
	for _, w in {
		{ Vector3.new(S * B + 8, depth, 4), Vector3.new(0, -depth / 2, half + 2) },
		{ Vector3.new(S * B + 8, depth, 4), Vector3.new(0, -depth / 2, -half - 2) },
		{ Vector3.new(4, depth, S * B), Vector3.new(half + 2, -depth / 2, 0) },
		{ Vector3.new(4, depth, S * B), Vector3.new(-half - 2, -depth / 2, 0) },
	} do
		Models.part({ size = w[1], color = wallColor, cf = CFrame.new(w[2]), collide = true, material = Enum.Material.Ground }, workspace)
	end
	-- the ground around the field: an island made of 4 slabs around the pit
	local outer, gap = 320, half
	for _, s in {
		{ Vector3.new(outer, 4, (outer / 2 - gap)), Vector3.new(0, -2, gap + (outer / 2 - gap) / 2) },
		{ Vector3.new(outer, 4, (outer / 2 - gap)), Vector3.new(0, -2, -gap - (outer / 2 - gap) / 2) },
		{ Vector3.new((outer / 2 - gap), 4, gap * 2), Vector3.new(gap + (outer / 2 - gap) / 2, -2, 0) },
		{ Vector3.new((outer / 2 - gap), 4, gap * 2), Vector3.new(-gap - (outer / 2 - gap) / 2, -2, 0) },
	} do
		local g = Models.part({ size = s[1], color = Color3.fromRGB(110, 200, 95), cf = CFrame.new(s[2]), collide = true, material = Enum.Material.Grass }, workspace)
		g.Name = "Ground"
	end
	local sign = Models.part({ size = Vector3.new(1, 1, 1), color = Color3.new(1, 1, 1), cf = CFrame.new(0, 14, -half - 4), transparency = 1 }, workspace)
	Models.label(sign, "⛏️ DIG FOR EGGS ⛏️", Color3.fromRGB(255, 230, 120), 0, 48).Size = UDim2.fromOffset(500, 90)
end

function Dig.start()
	buildSurroundings()
	build()
	Net.get("Dig").OnServerEvent:Connect(onDig)
	Net.get("PlaceLadder").OnServerEvent:Connect(onLadder)
	Players.PlayerRemoving:Connect(function(p)
		digRate[p] = nil
		warnedAt[p] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.FIELD_RESET_MINUTES * 60 - 60)
			Goals.toastAll("⏰ The dig field refills in 1 minute!")
			task.wait(50)
			Goals.toastAll("⏰ Field refills in 10 seconds — climb out!")
			task.wait(10)
			Dig.reset()
			Goals.toastAll("✨ Fresh dirt! New eggs are waiting below.")
		end
	end)
end

return Dig
