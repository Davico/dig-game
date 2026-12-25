--!strict
-- The mole gate: lights flash a color pattern; step on the pads in the same order to open the cage. (memory)
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Models = require(Shared.Models)
local NestKit = require(script.Parent.NestKit)

type Nest = NestKit.Nest
local MoleGate = {}
local K: NestKit.Kit

local function setCage(n: Nest, open: boolean)
	n.open = open
	n.folder:SetAttribute("Open", open) -- clients play the "open" sound
	for _, w in n.cage do
		w.Transparency = open and 1 or 0.45
		w.CanCollide = not open
	end
	n.prompt.Enabled = n.present and open
end

local PAD_COLORS = { Color3.fromRGB(255, 80, 80), Color3.fromRGB(80, 150, 255), Color3.fromRGB(255, 220, 60), Color3.fromRGB(80, 220, 110) }
local function runMoleGate(n: Nest, mole: Model)
	local cfg = Config.MOLE
	local pressed: { number } = {}
	local seq: { number } = {}
	local state = "idle"
	local function light(i: number, on: boolean)
		local pad = n.pads[i]
		pad.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
		pad.Color = on and PAD_COLORS[i]:Lerp(Color3.new(1, 1, 1), 0.3) or PAD_COLORS[i]:Lerp(Color3.new(0, 0, 0), 0.35)
		pad:SetAttribute("Lit", on) -- clients play this pad's note
	end
	for i, pad in n.pads do
		light(i, false)
		local debounce = 0
		pad.Touched:Connect(function(hit)
			if state ~= "input" or os.clock() < debounce then return end
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if not player then return end
			debounce = os.clock() + 0.6
			table.insert(pressed, i)
			light(i, true)
			task.delay(0.3, light, i, false)
			if seq[#pressed] ~= i then
				state = "wrong"
				local molePos = (mole.PrimaryPart :: BasePart).Position
				mole:PivotTo(mole:GetPivot() + Vector3.new(0, 2, 0))
				for _, p in K.playersInside(n) do K.bonk(p, molePos, n, "Oops, wrong order! Watch the lights again 👀", "wrong") end
				task.delay(0.6, function() mole:PivotTo(mole:GetPivot() - Vector3.new(0, 2, 0)) end)
			elseif #pressed == #seq then
				state = "solved"
			end
		end)
	end
	while true do
		task.wait(0.3)
		if state == "solved" then
			n.label.Text = "🔓 OPEN! Grab the egg!"
			n.label.TextColor3 = Color3.fromRGB(120, 255, 140)
			setCage(n, true)
			local t = os.clock() + cfg.open
			while os.clock() < t and n.present do task.wait(0.3) end
			if not n.present then
				-- wait until the egg is back before closing the cage again
				while not n.present do task.wait(0.5) end
			end
			setCage(n, false)
			state = "idle"
		elseif state == "wrong" then
			task.wait(1.5)
			state = "idle"
		elseif state == "idle" then
			n.label.Text = "🔒 Watch the lights, then step on them in order!"
			n.label.TextColor3 = Color3.fromRGB(255, 230, 150)
			if n.present and #K.playersInside(n) > 0 then
				state = "show"
				table.clear(pressed); table.clear(seq)
				for _ = 1, cfg.seqLength do table.insert(seq, math.random(1, 4)) end
				task.wait(0.8)
				for _, i in seq do
					light(i, true)
					task.wait(cfg.flash)
					light(i, false)
					task.wait(0.2)
				end
				n.label.Text = "👣 Your turn! Step on the pads in the same order"
				state = "input"
			end
		end
	end
end

function MoleGate.build(n: Nest, kit: NestKit.Kit, at: CFrame)
	K = kit
	n.open = false
	for k, off in { Vector3.new(0, 0, 2.4), Vector3.new(0, 0, -2.4), Vector3.new(2.4, 0, 0), Vector3.new(-2.4, 0, 0) } do
		local size = if k <= 2 then Vector3.new(5, 5, 0.3) else Vector3.new(0.3, 5, 5)
		local w = Models.part({ size = size, color = Color3.fromRGB(190, 235, 255), cf = at * CFrame.new(off + Vector3.new(0, 2.5, 0)), material = Enum.Material.Glass, transparency = 0.45, collide = true }, n.folder)
		table.insert(n.cage, w)
	end
	for k, off in { Vector3.new(-4, 0, -4), Vector3.new(4, 0, -4), Vector3.new(-4, 0, 4), Vector3.new(4, 0, 4) } do
		local pad = Models.part({ size = Vector3.new(3, 0.4, 3), color = PAD_COLORS[k], cf = at * CFrame.new(off + Vector3.new(0, 0.2, 0)), collide = false }, n.folder)
		pad.CanTouch = true
		pad.Name = `Pad{k}`
		pad:SetAttribute("Note", k) -- which tone (Config.MOLE.notes)
		table.insert(n.pads, pad)
	end
	local mole = Models.mole(at * CFrame.new(0, 1, 4.6) * CFrame.Angles(0, math.pi, 0))
	mole.Parent = n.folder
	task.spawn(runMoleGate, n, mole)
end

return MoleGate
