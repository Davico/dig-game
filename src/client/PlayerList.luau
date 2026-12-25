--!strict
-- Our own small player list (top right), in place of the Roblox one: we always know when it is open,
-- so the goal bar can use that space when it is closed. Reads everyone's leaderstats (Coins, Pets).
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local Layout = require(script.Parent.Layout)

local player = Players.LocalPlayer
local FONT = Enum.Font.FredokaOne

local PlayerList = {}
local changed = Instance.new("BindableEvent")
PlayerList.Changed = changed.Event

local open = false
local sizes: Layout.Sizes? = nil
local button: TextButton
local panel: Frame
local rows: { [Player]: Frame } = {}
local watched: { [Player]: { RBXScriptConnection } } = {}

function PlayerList.isOpen(): boolean
	return open
end

local function stat(p: Player, name: string): number
	local ls = p:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name) :: IntValue?
	return v and v.Value or 0
end

local function short(n: number): string
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e4 then return string.format("%.0fK", n / 1e3) end
	return tostring(n)
end

local function rowText(row: Frame, name: string, text: string)
	(row:FindFirstChild(name) :: TextLabel).Text = text
end

local function redraw()
	local s = sizes
	if not s then return end
	local list = Players:GetPlayers()
	table.sort(list, function(a, b) return stat(a, "Coins") > stat(b, "Coins") end)
	for i, p in list do
		local row = rows[p]
		if row then
			row.LayoutOrder = i
			row.Size = UDim2.new(1, 0, 0, s.listRow)
			rowText(row, "Name", p.DisplayName)
			rowText(row, "Stats", `💰{short(stat(p, "Coins"))} 🐾{stat(p, "Pets")}`)
			for _, l in row:GetChildren() do
				if l:IsA("TextLabel") then l.TextSize = s.listText end
			end
		end
	end
	-- never taller than Layout allows (above the TRAP button during a chase: the rows past that are cut off)
	panel.Size = UDim2.fromOffset(s.listWidth, math.min(#list * s.listRow + 12, s.listMaxH))
	panel.ClipsDescendants = true
end

local function addRow(p: Player)
	if rows[p] then return end
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Parent = panel
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Font = FONT
	name.TextColor3 = if p == player then Color3.fromRGB(255, 225, 110) else Color3.new(1, 1, 1)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Size = UDim2.fromScale(0.5, 1)
	name.Parent = row
	local stats = name:Clone()
	stats.Name = "Stats"
	stats.TextColor3 = Color3.new(1, 1, 1)
	stats.TextXAlignment = Enum.TextXAlignment.Right
	stats.Position = UDim2.fromScale(0.5, 0)
	stats.Parent = row
	rows[p] = row
	-- leaderstats arrive after the save loads
	local conns: { RBXScriptConnection } = {}
	local function watchStats(ls: Instance)
		for _, v in ls:GetChildren() do
			if v:IsA("IntValue") then table.insert(conns, v.Changed:Connect(redraw)) end
		end
		table.insert(conns, ls.ChildAdded:Connect(function(v)
			if v:IsA("IntValue") then table.insert(conns, v.Changed:Connect(redraw)) end
			redraw()
		end))
		redraw()
	end
	local ls = p:FindFirstChild("leaderstats")
	if ls then watchStats(ls) end
	table.insert(conns, p.ChildAdded:Connect(function(c)
		if c.Name == "leaderstats" then watchStats(c) end
	end))
	watched[p] = conns
	redraw()
end

local function removeRow(p: Player)
	local row = rows[p]
	if row then row:Destroy() end
	rows[p] = nil
	local conns = watched[p]
	if conns then
		for _, c in conns do c:Disconnect() end
	end
	watched[p] = nil
	redraw()
end

function PlayerList.setOpen(on: boolean)
	if open == on then return end
	open = on
	panel.Visible = on
	button.Text = if on then "✖" else "👥"
	changed:Fire()
end

-- called by the Hud whenever the screen layout changes
function PlayerList.apply(s: Layout.Sizes, screen: Vector2)
	sizes = s
	button.Size = UDim2.fromOffset(s.listButton, s.listButton)
	button.Position = UDim2.fromOffset(screen.X - s.margin - s.listButton, s.margin)
	button.TextSize = s.listButton * 0.55
	panel.Position = UDim2.fromOffset(screen.X - s.margin - s.listWidth, s.margin + s.listButton + 4)
	redraw()
end

function PlayerList.start(gui: ScreenGui, startOpen: boolean)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
	end)
	button = Instance.new("TextButton")
	button.Name = "PlayerListButton"
	button.BackgroundColor3 = Color3.fromRGB(60, 45, 30)
	button.BackgroundTransparency = 0.15
	button.Font = FONT
	button.Text = "👥"
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = button

	panel = Instance.new("Frame")
	panel.Name = "PlayerList"
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	panel.BackgroundTransparency = 0.25
	panel.Visible = false
	panel.Parent = gui
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0, 12)
	pc.Parent = panel
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 10), UDim.new(0, 10)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 6), UDim.new(0, 6)
	pad.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = panel

	button.Activated:Connect(function()
		PlayerList.setOpen(not open)
	end)
	for _, p in Players:GetPlayers() do addRow(p) end
	Players.PlayerAdded:Connect(addRow)
	Players.PlayerRemoving:Connect(removeRow)
	PlayerList.setOpen(startOpen)
end

return PlayerList
