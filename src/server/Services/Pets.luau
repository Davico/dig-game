--!strict
-- Pets stand on your plot and earn coins every second.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Data = require(script.Parent.Data)
local Models = require(script.Parent.Models)
local Plots = require(script.Parent.Plots)

local Pets = {}
local shown: { [Player]: { { model: Model, base: CFrame, phase: number } } } = {}

local function rarityOf(id: string): Config.Rarity
	for _, r in Config.RARITIES do
		if r.id == id then return r end
	end
	return Config.RARITIES[1]
end
local function defOf(id: string): Config.PetDef?
	for _, p in Config.PETS do
		if p.id == id then return p end
	end
	return nil
end

function Pets.rate(petId: string, rarityId: string): number
	local def = defOf(petId)
	if not def then return 0 end
	return Config.EGGS[def.egg].base * rarityOf(rarityId).mult
end

function Pets.refresh(player: Player)
	local old = shown[player]
	if old then
		for _, s in old do s.model:Destroy() end
	end
	shown[player] = {}
	local d = Data.get(player)
	local plot = Plots.get(player)
	if not d or not plot then return end
	-- show the best pets first
	local list = table.clone(d.pets)
	table.sort(list, function(a, b) return Pets.rate(a.id, a.rarity) > Pets.rate(b.id, b.rarity) end)
	for i, p in list do
		local spot = plot.petSpots[i]
		local def = defOf(p.id)
		if not spot or not def then break end
		local r = rarityOf(p.rarity)
		local m = Models.pet(def, r, spot)
		for _, part in m:GetDescendants() do
			if part:IsA("BasePart") then part.CanQuery = false end
		end
		local g = Models.label(m.PrimaryPart :: BasePart, `{def.name}\n+{Pets.rate(p.id, p.rarity)}/s`, r.color, 4, 18)
		g.MaxDistance = 50
		m.Parent = plot.folder
		table.insert(shown[player], { model = m, base = spot, phase = math.random() * 6 })
	end
end

function Pets.start()
	Data.onLoaded(function(player)
		task.wait(0.6)
		Pets.refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local old = shown[player]
		if old then
			for _, s in old do s.model:Destroy() end
		end
		shown[player] = nil
	end)
	-- income
	task.spawn(function()
		while true do
			task.wait(1)
			for _, player in Players:GetPlayers() do
				local d = Data.get(player)
				if d then
					local sum = 0
					for _, p in d.pets do sum += Pets.rate(p.id, p.rarity) end
					if sum > 0 then Data.addCoins(player, sum) end
					-- the HUD shows "+N/s" from this; no pop-up or sound every second
					if player:GetAttribute("Income") ~= sum then player:SetAttribute("Income", sum) end
				end
			end
		end
	end)
	-- a happy little bounce
	task.spawn(function()
		while true do
			local t = os.clock()
			for _, list in shown do
				for _, s in list do
					s.model:PivotTo(s.base * CFrame.new(0, math.abs(math.sin(t * 3 + s.phase)) * 0.6, 0))
				end
			end
			task.wait(0.1)
		end
	end)
end

return Pets
