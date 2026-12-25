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

return SfxRules
