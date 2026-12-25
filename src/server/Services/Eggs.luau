--!strict
-- Carrying eggs, incubators on the plot and the big moment: opening the egg.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Data = require(script.Parent.Data)
local Goals = require(script.Parent.Goals)
local Models = require(Shared.Models)
local EggFloor = require(Shared.EggFloor)
local Plots = require(script.Parent.Plots)
local Nests = require(script.Parent.Nests)
local Pets = require(script.Parent.Pets)

local Eggs = {}
-- the "chase home" probe: the badger's "MY EGG! ❗" says it all at the theft, and the plot says SAFE
local PROBE = Config.CHASE_HOME.on
type Carry = { egg: string, nest: Nests.Nest, model: Model, floor: string? } -- floor: the rarity floor it showed
local carrying: { [Player]: Carry } = {}
local incubatorViews: { [Player]: { [number]: { model: Model?, label: TextLabel?, prompt: ProximityPrompt? } } } = {}

local function setSpeed(player: Player, carry: boolean)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then hum.WalkSpeed = carry and Config.CARRY_SPEED or 16 end
end

function Eggs.isCarrying(player: Player): boolean
	return carrying[player] ~= nil
end

local function dropCarry(player: Player)
	local c = carrying[player]
	if not c then return end
	carrying[player] = nil
	c.model:Destroy()
	setSpeed(player, false)
	Nests.returnEgg(c.nest)
	player:SetAttribute("Carrying", nil)
end

local function take(player: Player, n: Nests.Nest)
	if carrying[player] then
		Goals.toast(player, "You are already carrying an egg!")
		return
	end
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then return end
	local model = Models.egg(n.def.egg, head.CFrame * CFrame.new(0, 3, 0))
	local core = model.PrimaryPart :: BasePart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			if p ~= core then
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1 = core, p
				w.Parent = p
			end
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = head, core
	weld.Parent = core
	model.Parent = char
	carrying[player] = { egg = n.def.egg, nest = n, model = model, floor = n.folder:GetAttribute("Floor") :: string? }
	Nests.eggTaken(n, player)
	setSpeed(player, true)
	player:SetAttribute("Carrying", n.def.egg)
	Goals.done(player, 3)
	if not (PROBE and n.def.kind == "badger") then
		Goals.toast(player, "Got it! Climb out and bring it to your incubator 🏠 (place ladders to climb!)", Color3.fromRGB(140, 255, 150))
	end
end

-- ---------------- incubators ----------------
-- the usual weights, never below the floor the egg showed in its nest (EggFloor; nil: any rarity)
local function rollRarity(floor: string?): Config.Rarity
	local id = EggFloor.roll(Config.RARITIES :: any, floor, math.random()).id
	for _, r in Config.RARITIES do
		if r.id == id then return r end
	end
	return Config.RARITIES[1]
end

local function petFor(egg: string, rarity: string): Config.PetDef
	for _, p in Config.PETS do
		if p.egg == egg and p.rarity == rarity then return p end
	end
	return Config.PETS[1]
end

local refreshIncubator: (Player, number) -> ()

local function openEgg(player: Player, slot: number)
	local d = Data.get(player)
	if not d then return end
	local inc = d.incubators[tostring(slot)]
	if not inc then return end
	local def = Config.EGGS[inc.egg]
	if os.time() - inc.started < def.hatchSeconds then return end
	d.incubators[tostring(slot)] = nil
	local rarity = rollRarity(inc.floor)
	local pet = petFor(inc.egg, rarity.id)
	table.insert(d.pets, { id = pet.id, rarity = rarity.id })
	d.hatched += 1
	Data.refreshPets(player)
	refreshIncubator(player, slot)
	Pets.refresh(player)
	local rate = def.base * rarity.mult
	Net.get("Reveal"):FireClient(player, pet.id, rarity.id, rate, inc.egg) -- the client reads names and colors from Config
	Goals.done(player, 5)
end

refreshIncubator = function(player: Player, slot: number)
	local plot = Plots.get(player)
	local d = Data.get(player)
	if not plot or not d then return end
	local views = incubatorViews[player] or {}
	incubatorViews[player] = views
	local view = views[slot] or {}
	views[slot] = view
	if view.model then
		view.model:Destroy()
		view.model = nil
	end
	local inc = d.incubators[tostring(slot)]
	local spot = plot.incubators[slot]
	if not view.label then
		local g = Models.label(spot.dome, "", Color3.new(1, 1, 1), 4, 30)
		view.label = g:FindFirstChild("Text") :: TextLabel
	end
	-- the client's goal arrow reads these
	spot.dome:SetAttribute("HasEgg", inc ~= nil)
	spot.dome:SetAttribute("Ready", false)
	if not inc then
		if view.prompt then view.prompt.Enabled = false end
		(view.label :: TextLabel).Text = "🥚 empty"
		return
	end
	local m = Models.egg(inc.egg, spot.at * CFrame.new(0, 2.6, 0))
	m.Parent = plot.folder
	view.model = m
	if not view.prompt then
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "OPEN EGG!"
		pr.HoldDuration = 0.4
		pr.MaxActivationDistance = 10
		pr.RequiresLineOfSight = false
		pr.Parent = spot.dome
		pr.Triggered:Connect(function(who)
			if who == player then openEgg(player, slot) end
		end)
		view.prompt = pr
	end
	(view.prompt :: ProximityPrompt).Enabled = false
end

local function placeEgg(player: Player)
	local c = carrying[player]
	local d = Data.get(player)
	if not c or not d then return end
	for slot = 1, Config.INCUBATORS do
		if not d.incubators[tostring(slot)] then
			d.incubators[tostring(slot)] = { egg = c.egg, started = os.time(), floor = c.floor }
			carrying[player] = nil
			local from = (c.model.PrimaryPart :: BasePart).Position
			c.model:Destroy()
			setSpeed(player, false)
			player:SetAttribute("Carrying", nil)
			local plot = Plots.get(player)
			if PROBE and c.nest.def.kind == "badger" and plot then
				-- SAFE!: the egg jumps from your head into the incubator (the client flies it), then it sits there
				local to = (plot.incubators[slot].at * CFrame.new(0, 2.6, 0)).Position
				Net.get("EggHome"):FireClient(player, c.egg, from, to)
				task.delay(Config.CHASE_HOME.eggJump, refreshIncubator, player, slot)
			else
				refreshIncubator(player, slot)
			end
			Goals.done(player, 4)
			if c.egg == "crystal" then Goals.crystalHome(player) end
			if PROBE and c.nest.def.kind == "badger" then
				Goals.toast(player, "SAFE! 🎉 Your egg is warming up 🔥", Color3.fromRGB(140, 255, 150), true)
			else
				Goals.toast(player, "The egg is warming up... 🔥 Open it when the timer ends!", Color3.fromRGB(255, 220, 120))
			end
			return
		end
	end
	Goals.toast(player, "Your incubators are full! Open an egg first 🥚")
end

-- after a save reset: drop a carried egg (it goes back to its nest) and empty the incubators on the plot
function Eggs.reset(player: Player)
	dropCarry(player)
	for slot = 1, Config.INCUBATORS do refreshIncubator(player, slot) end
end

function Eggs.start()
	Nests.onTake(take)
	Nests.onCaught(function(player, _n, msg)
		if not carrying[player] then return false end
		dropCarry(player)
		Goals.toast(player, msg or "You dropped the egg! It went back to the nest 🥚", Color3.fromRGB(255, 140, 120), PROBE)
		return true
	end)
	Data.onLoaded(function(player)
		task.wait(0.5)
		for slot = 1, Config.INCUBATORS do refreshIncubator(player, slot) end
	end)
	Players.PlayerRemoving:Connect(function(player)
		dropCarry(player)
		local views = incubatorViews[player]
		if views then
			for _, v in views do
				if v.model then v.model:Destroy() end
				if v.label then (v.label.Parent :: Instance):Destroy() end
				if v.prompt then v.prompt:Destroy() end
			end
		end
		incubatorViews[player] = nil
	end)
	local function watchDeaths(player: Player)
		local function onChar(char: Model)
			local hum = char:WaitForChild("Humanoid") :: Humanoid
			hum.Died:Connect(function() dropCarry(player) end)
		end
		player.CharacterAdded:Connect(onChar)
		if player.Character then task.spawn(onChar, player.Character) end
	end
	for _, p in Players:GetPlayers() do watchDeaths(p) end
	Players.PlayerAdded:Connect(watchDeaths)
	-- deliver to the plot + incubator timers
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player in carrying do
				local plot = Plots.get(player)
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if plot and root and Plots.isOnPlot(plot, root.Position) then placeEgg(player) end
			end
			for player, views in incubatorViews do
				local d = Data.get(player)
				local plot = Plots.get(player)
				if d and plot then
					for slot, v in views do
						local inc = d.incubators[tostring(slot)]
						if inc and v.label and v.prompt then
							local left = Config.EGGS[inc.egg].hatchSeconds - (os.time() - inc.started)
							if left > 0 then
								v.label.Text = `🔥 {left}s`
								v.prompt.Enabled = false
							else
								v.label.Text = "✨ READY! ✨"
								v.prompt.Enabled = true
							end
							plot.incubators[slot].dome:SetAttribute("Ready", left <= 0)
						end
					end
				end
			end
		end
	end)
end

return Eggs
