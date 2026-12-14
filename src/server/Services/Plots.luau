--!strict
-- Every player gets a plot around the dig pit: incubators in front, pets behind, a shovel shop sign.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Models = require(script.Parent.Models)

export type Plot = {
	index: number,
	owner: Player?,
	cf: CFrame, -- center of the plot, looking at the pit
	folder: Folder,
	incubators: { { base: BasePart, dome: BasePart, at: CFrame } },
	petSpots: { CFrame },
	shop: BasePart,
	sign: BillboardGui,
}

local Plots = {}
local plots: { Plot } = {}
local byPlayer: { [Player]: Plot } = {}

local PLOT_SIZE = 44
local COLORS = { Color3.fromRGB(255, 170, 200), Color3.fromRGB(160, 220, 255), Color3.fromRGB(255, 225, 140), Color3.fromRGB(190, 170, 255), Color3.fromRGB(160, 240, 190), Color3.fromRGB(255, 190, 150), Color3.fromRGB(200, 240, 255), Color3.fromRGB(240, 200, 255) }

local function buildPlot(i: number): Plot
	local a = (i - 1) / Config.PLOTS * math.pi * 2
	local pos = Vector3.new(math.cos(a) * Config.PLOT_RADIUS, 0, math.sin(a) * Config.PLOT_RADIUS)
	local cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
	local folder = Instance.new("Folder")
	folder.Name = `Plot{i}`
	folder.Parent = workspace
	local floor = Models.part({ size = Vector3.new(PLOT_SIZE, 1, PLOT_SIZE), color = COLORS[i], cf = cf * CFrame.new(0, 0.5, 0), collide = true, material = Enum.Material.SmoothPlastic }, folder)
	floor.Name = "Floor"
	-- a low fence on three sides, open toward the pit
	local fences: { { size: Vector3, at: CFrame } } = {
		{ size = Vector3.new(PLOT_SIZE, 2, 1), at = CFrame.new(0, 2, PLOT_SIZE / 2) },
		{ size = Vector3.new(1, 2, PLOT_SIZE), at = CFrame.new(PLOT_SIZE / 2, 2, 0) },
		{ size = Vector3.new(1, 2, PLOT_SIZE), at = CFrame.new(-PLOT_SIZE / 2, 2, 0) },
	}
	for _, w in fences do
		Models.part({ size = w.size, color = Color3.new(1, 1, 1), cf = cf * w.at, collide = true, material = Enum.Material.Wood }, folder)
	end
	local incubators: { { at: CFrame, base: BasePart, dome: BasePart } } = {}
	for k = 1, Config.INCUBATORS do
		local at = cf * CFrame.new((k - 2) * 9, 1, -12)
		local base, dome = Models.incubator(at, folder)
		table.insert(incubators, { base = base :: BasePart, dome = dome :: BasePart, at = at })
	end
	local petSpots = {}
	for row = 0, 2 do
		for col = -3, 3 do
			table.insert(petSpots, cf * CFrame.new(col * 5.5, 2.4, 4 + row * 6) * CFrame.Angles(0, math.pi, 0))
		end
	end
	local shop = Models.part({ size = Vector3.new(6, 7, 1), color = Color3.fromRGB(255, 138, 61), cf = cf * CFrame.new(16, 4, -16), collide = true, material = Enum.Material.Wood }, folder)
	shop.Name = "Shop"
	local signPart = Models.part({ size = Vector3.new(1, 1, 1), color = Color3.new(1, 1, 1), cf = cf * CFrame.new(0, 11, PLOT_SIZE / 2), transparency = 1 }, folder)
	local sign = Models.label(signPart, "Free plot", Color3.new(1, 1, 1), 0, 40)
	sign.Size = UDim2.fromOffset(360, 70)
	return { index = i, owner = nil, cf = cf, folder = folder, incubators = incubators, petSpots = petSpots, shop = shop, sign = sign }
end

function Plots.get(player: Player): Plot?
	return byPlayer[player]
end

function Plots.isOnPlot(plot: Plot, pos: Vector3): boolean
	local lp = plot.cf:PointToObjectSpace(pos)
	return math.abs(lp.X) < PLOT_SIZE / 2 + 2 and math.abs(lp.Z) < PLOT_SIZE / 2 + 2 and lp.Y > -4 and lp.Y < 20
end

local function spawnAt(player: Player, plot: Plot)
	local char = player.Character
	local root = char and char:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if char and root then
		-- a bit smaller than default, so kids fit through 1-block tunnels (blocks are 4 studs)
		if char:GetScale() > 0.75 then char:ScaleTo(0.7) end
		root.CFrame = plot.cf * CFrame.new(0, 4, -4)
	end
end

function Plots.start()
	for i = 1, Config.PLOTS do table.insert(plots, buildPlot(i)) end
	local function onPlayer(player: Player)
		for _, p in plots do
			if p.owner == nil then
				p.owner = player
				byPlayer[player] = p
				local t = p.sign:FindFirstChild("Text") :: TextLabel
				t.Text = `🏠 {player.DisplayName}'s Plot`
				break
			end
		end
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			local plot = byPlayer[player]
			if plot then spawnAt(player, plot) end
		end)
		if player.Character then
			local plot = byPlayer[player]
			if plot then spawnAt(player, plot) end
		end
	end
	for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		local p = byPlayer[player]
		if p then
			p.owner = nil
			byPlayer[player] = nil
			local t = p.sign:FindFirstChild("Text") :: TextLabel
			t.Text = "Free plot"
		end
	end)
end

return Plots
