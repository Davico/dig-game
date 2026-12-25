--!strict
-- Which sound and at what pitch. Pure: no Roblox calls, so tests/sfx_rules.spec.luau runs it in the Luau CLI.

local SfxRules = {}

-- a Config.SOUNDS id as a SoundId: "" means silent (nil); a bare number is a Creator Store asset
function SfxRules.normalize(id: string): string?
	if id == "" then return nil end
	if string.match(id, "^%d+$") then return "rbxassetid://" .. id end
	return id
end

local DIG: { [string]: string } = { Grass = "dig_grass", Dirt = "dig_dirt", Clay = "dig_clay", Crystal = "dig_crystal" }
-- the hit sound for a layer; anything we cannot dig (bedrock) goes "tonk"
function SfxRules.digSound(layerName: string): string
	return DIG[layerName] or "dig_blocked"
end

SfxRules.PITCH_MIN, SfxRules.PITCH_MAX = 0.9, 1.15
-- every hit sounds a little different, and a little higher as the cracks grow. r: a random number 0..1
function SfxRules.hitPitch(stage: number, r: number): number
	local p = 1 + stage * 0.03 + (r * 2 - 1) * 0.04
	return math.clamp(p, SfxRules.PITCH_MIN, SfxRules.PITCH_MAX)
end

function SfxRules.revealSound(rarityId: string): string
	return "reveal_" .. string.lower(rarityId)
end

-- playback speed of mole pad i (1..4); notes: Config.MOLE.notes
function SfxRules.moleNote(i: number, notes: { number }): number
	return notes[i] or 1
end

-- /soundtest: every sound, by name in a fixed order
function SfxRules.testOrder(sounds: { [string]: any }): { string }
	local names = {}
	for n in sounds do table.insert(names, n) end
	table.sort(names)
	return names
end

SfxRules.TEST_GAP, SfxRules.TEST_MAX = 0.4, 3
-- seconds until the next sound: this one at its speed (1 s if its length is unknown), at most TEST_MAX, then a gap
function SfxRules.testWait(length: number, pitch: number): number
	local t = if length > 0 then length / math.max(pitch, 0.1) else 1
	return math.min(t, SfxRules.TEST_MAX) + SfxRules.TEST_GAP
end

SfxRules.TEST_LOOP, SfxRules.TEST_MUSIC = 2, 5
-- seconds to let one sound play: music ("music_*") TEST_MUSIC, another loop TEST_LOOP (it would never end), a sound
-- played once as long as it lasts (testWait). The gap comes after, in every case.
function SfxRules.testPlayTime(name: string, loop: boolean, length: number, pitch: number): number
	if string.sub(name, 1, 6) == "music_" then return SfxRules.TEST_MUSIC + SfxRules.TEST_GAP end
	if loop then return SfxRules.TEST_LOOP + SfxRules.TEST_GAP end
	return SfxRules.testWait(length, pitch)
end

-- what the test says about one sound: id "" is silent on purpose, otherwise loaded or not
function SfxRules.testStatus(id: string, loaded: boolean): string
	if id == "" then return "🔇 no id" end
	return if loaded then "✅ loaded" else "❌ NOT loaded"
end

function SfxRules.testLine(i: number, n: number, name: string, id: string, status: string): string
	return `🔊 {i}/{n}  {name}\n{if id == "" then "-" else id}\n{status}`
end

-- the last line: which names did not load (those without an id too)
function SfxRules.testSummary(failed: { string }): string
	if #failed == 0 then return "✅ All sounds loaded" end
	return `❌ Not loaded ({#failed}):\n{table.concat(failed, ", ")}`
end

return SfxRules
