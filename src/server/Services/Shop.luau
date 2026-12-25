--!strict
-- The shovel shop on every plot, and the two tools: Shovel (dig) and Ladder (climb out).
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)
local Goals = require(script.Parent.Goals)
local Plots = require(script.Parent.Plots)
local Models = require(Shared.Models)

local Shop = {}

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

local function makeShovel(level: number): Tool
	local def = Config.SHOVELS[level]
	local tool = Instance.new("Tool")
	tool.Name = "Shovel"
	tool.ToolTip = def.name
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, -1.2, 0)
	local handle = Models.part({ size = Vector3.new(0.35, 4, 0.35), color = Color3.fromRGB(150, 100, 60), cf = CFrame.new(), material = Enum.Material.Wood }, tool)
	handle.Name = "Handle"
	handle.Anchored, handle.CanCollide = false, false
	local blade = Models.part({ size = Vector3.new(1.4, 1.6, 0.2), color = def.color, cf = CFrame.new(0, -2.6, 0), material = if level >= 4 then Enum.Material.Neon else Enum.Material.Metal }, tool)
	blade.Anchored, blade.CanCollide, blade.Massless = false, false, true
	weld(handle, blade)
	tool:SetAttribute("Kind", "Shovel")
	tool:SetAttribute("Level", level) -- the client predicts hits with this shovel's power
	return tool
end

local function makeLadder(): Tool
	local tool = Instance.new("Tool")
	tool.Name = "Ladder"
	tool.ToolTip = "Click a wall to place a ladder"
	tool.CanBeDropped = false
	local handle = Instance.new("TrussPart")
	handle.Name = "Handle"
	handle.Size = Vector3.new(2, 2, 2)
	handle.Color = Color3.fromRGB(176, 122, 70)
	handle.CanCollide = false
	handle.Parent = tool
	tool:SetAttribute("Kind", "Ladder")
	return tool
end

local function giveTools(player: Player)
	local d = Data.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not d or not backpack then return end
	local holders: { Instance } = { backpack }
	if player.Character then table.insert(holders, player.Character) end
	for _, holder in holders do
		for _, t in holder:GetChildren() do
			if t:IsA("Tool") then t:Destroy() end
		end
	end
	makeShovel(d.shovel).Parent = backpack
	makeLadder().Parent = backpack
end

local function promptText(prompt: ProximityPrompt, level: number)
	local nextDef = Config.SHOVELS[level + 1]
	if nextDef then
		prompt.ActionText = `Buy {nextDef.name}`
		prompt.ObjectText = `💰 {nextDef.price} coins`
		prompt.Enabled = true
	else
		prompt.ActionText = "Best shovel!"
		prompt.ObjectText = "⭐"
		prompt.Enabled = false
	end
end

local function setupShop(player: Player)
	local plot = Plots.get(player)
	local d = Data.get(player)
	if not plot or not d then return end
	local old = plot.shop:FindFirstChildOfClass("ProximityPrompt")
	if old then old:Destroy() end
	local prompt = Instance.new("ProximityPrompt")
	prompt.HoldDuration = 0.3
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = plot.shop
	promptText(prompt, d.shovel)
	prompt.Triggered:Connect(function(who)
		if who ~= player then
			Goals.toast(who, "This is not your shop! Find your own plot 🏠")
			return
		end
		local data = Data.get(player)
		if not data then return end
		local nextDef = Config.SHOVELS[data.shovel + 1]
		if not nextDef then return end
		if data.coins < nextDef.price then
			Goals.toast(player, `You need {nextDef.price - math.floor(data.coins)} more coins 💰`)
			return
		end
		Data.addCoins(player, -nextDef.price)
		data.shovel += 1
		giveTools(player)
		promptText(prompt, data.shovel)
		Goals.done(player, 6)
		Goals.settle(player) -- the Iron Shovel finishes goal 7
		Net.get("Fx"):FireClient(player, "buy")
		Goals.toast(player, `New {nextDef.name}! Dig faster and deeper ⛏️`, Color3.fromRGB(140, 255, 150))
	end)
end

-- after a save reset: the wooden shovel again, and the shop sells the next one
function Shop.refresh(player: Player)
	setupShop(player)
	giveTools(player)
end

function Shop.start()
	Data.onLoaded(function(player)
		task.wait(0.5)
		setupShop(player)
		if player.Character then giveTools(player) end
	end)
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			task.wait(0.2)
			giveTools(player)
		end)
	end
	for _, p in Players:GetPlayers() do watch(p) end
	Players.PlayerAdded:Connect(watch)
end

return Shop
