--!strict
-- /soundtest (a dev command in Dev.luau): plays every Config.SOUNDS name in turn and shows its name, id and whether it
-- loaded; at the end, the names that did not load. Played through Sfx, so the sound button and SFX_VOLUME apply.
-- A loop (Config.SOUNDS `loop`) plays for a while and is stopped: music 5 s, other loops 2 s (SfxRules.testPlayTime).
-- Every line also goes to the Output window.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Sfx = require(script.Parent.Sfx)
local SfxRules = require(script.Parent.SfxRules)

local SoundTest = {}
local LOAD_WAIT = 3 -- seconds to wait for a sound's length after it loaded
local SUMMARY_TIME = 12
local running = false

local function makeLabel(): (ScreenGui, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "SoundTest"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 50
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.62)
	label.Size = UDim2.new(0.9, 0, 0, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.3
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Font = Enum.Font.FredokaOne
	label.TextSize = 20
	label.TextWrapped = true
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 10), UDim.new(0, 10)
	pad.Parent = label
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(520, math.huge)
	constraint.Parent = label
	Instance.new("UICorner").Parent = label
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, label
end

-- load one id on its own: did it load, and how long is it (0 if unknown)
local function probe(id: string): (boolean, number)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Parent = SoundService
	local loaded = false
	pcall(function()
		ContentProvider:PreloadAsync({ s }, function(_, status: Enum.AssetFetchStatus)
			loaded = status == Enum.AssetFetchStatus.Success
		end)
	end)
	local waited = 0
	while loaded and not s.IsLoaded and waited < LOAD_WAIT do waited += task.wait(0.1) end
	local length = s.TimeLength
	s:Destroy()
	return loaded, length
end

local function run()
	local gui, label = makeLabel()
	local names = SfxRules.testOrder(Config.SOUNDS)
	local failed: { string } = {}
	local muted = if Sfx.isMuted() then "\n🔇 Sound is OFF (sound button)" else ""
	for i, name in names do
		local def = Config.SOUNDS[name]
		local id = SfxRules.normalize(def.id)
		label.Text = SfxRules.testLine(i, #names, name, def.id, "⏳ loading…") .. muted
		local loaded, length = false, 0
		if id then loaded, length = probe(id :: string) end
		local status = SfxRules.testStatus(def.id, loaded)
		local line = SfxRules.testLine(i, #names, name, def.id, status)
		label.Text = line .. muted
		print("[soundtest] " .. string.gsub(line, "\n", "  "))
		if not loaded then table.insert(failed, if id then name else name .. " (no id)") end
		local loop: Sfx.Loop? = nil
		if loaded then
			if def.loop then loop = Sfx.loop(name, nil, 1) else Sfx.play(name) end
		end
		local wait = SfxRules.testPlayTime(name, def.loop == true, length, def.pitch or 1)
		task.wait(wait - SfxRules.TEST_GAP)
		if loop then loop.stop() end
		task.wait(SfxRules.TEST_GAP)
	end
	local summary = SfxRules.testSummary(failed)
	label.Text = summary
	if #failed > 0 then warn("[soundtest] " .. string.gsub(summary, "\n", " ")) else print("[soundtest] " .. summary) end
	task.wait(SUMMARY_TIME)
	gui:Destroy()
end

function SoundTest.start()
	Net.get("SoundTest").OnClientEvent:Connect(function()
		if running then return end
		running = true
		xpcall(run, function(err) warn("[soundtest] " .. tostring(err)) end)
		running = false
	end)
end

return SoundTest
