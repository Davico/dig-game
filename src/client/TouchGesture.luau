--!strict
-- One finger on the screen, classified: a camera swipe, a tap (one shovel hit / one ladder) or a hold (keep digging).
-- Pure logic, no Roblox input here: Digger feeds it positions and times.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

export type State = "pending" | "digging" | "cancelled"
export type Gesture = { kind: string, start: Vector2, at: Vector2, t0: number, state: State }

local TouchGesture = {}

function TouchGesture.new(kind: string, pos: Vector2, now: number): Gesture
	return { kind = kind, start = pos, at = pos, t0 = now, state = "pending" }
end

-- the finger moved: too far means it is moving the camera, never digging
function TouchGesture.move(g: Gesture, pos: Vector2)
	g.at = pos
	if g.state == "cancelled" then return end
	local limit = if g.state == "digging" then Config.TOUCH.digSlop else Config.TOUCH.slop
	if (pos - g.start).Magnitude > limit then g.state = "cancelled" end
end

-- a second finger (pinch zoom) or anything else that makes this touch not a dig
function TouchGesture.cancel(g: Gesture)
	g.state = "cancelled"
end

-- call every frame: a shovel held still long enough starts digging
function TouchGesture.update(g: Gesture, now: number): State
	if g.state == "pending" and g.kind == "Shovel" and now - g.t0 >= Config.TOUCH.tapMax then g.state = "digging" end
	return g.state
end

-- the finger lifted: true if it was a tap.
-- Shovel: still pending means it never started digging (held < tapMax), so it is one hit.
function TouchGesture.finish(g: Gesture, now: number): boolean
	local tap = g.state == "pending" and (g.kind ~= "Ladder" or now - g.t0 < Config.TOUCH.ladderTapMax)
	g.state = "cancelled"
	return tap
end

return TouchGesture
