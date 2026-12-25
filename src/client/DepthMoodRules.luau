--!strict
-- How much of the crystal mood to show at this height. Pure: tests/depth_mood.spec.luau.
-- 0 above the crystal top (iy = the crystal layer's first row), 1 once you are `fade` studs below it.
-- The line where it starts is the line where the crystal guard (Echo) stops: the light shows where you are safe.

local DepthMoodRules = {}

-- top: world Y of the crystal layer's top face; y: the player's feet (or camera)
function DepthMoodRules.blend(y: number, top: number, fade: number): number
	if fade <= 0 then return if y < top then 1 else 0 end
	return math.clamp((top - y) / fade, 0, 1)
end

-- move shown toward target, settling in about `time` seconds (no sudden change)
function DepthMoodRules.approach(shown: number, target: number, dt: number, time: number): number
	if time <= 0 then return target end
	local k = 1 - math.exp(-dt * 4 / time)
	local v = shown + (target - shown) * k
	if math.abs(v - target) < 0.002 then return target end
	return v
end

return DepthMoodRules
