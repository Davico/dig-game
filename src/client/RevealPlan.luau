--!strict
-- The egg opening's timeline, from a rarity tier (Config.REVEAL): when the egg shakes, cracks and the pet pops out,
-- and what a tap does at any moment. Pure: tests/reveal_plan.spec.luau runs it in the Luau CLI.
--   taps are ignored for the first SKIP_LOCK seconds (no accidental skip from the tap that opened the egg);
--   a tap during the animation skips to the end; closing then waits CLOSE_LOCK seconds.

export type Tier = { shakes: number, confetti: number, rays: number, glow: number, hold: number, pulseHz: number, dim: number, emoji: string }
export type Shake = { at: number, dur: number, strength: number }
export type Plan = {
	shakes: { Shake },
	crackAt: number, -- the shell breaks
	popAt: number, -- the pet pops out
	doneAt: number, -- the animation is over: pet spinning, text showing
	hold: number,
	confetti: number,
	rays: number,
	glow: number,
	pulseHz: number,
	dim: number,
	emoji: string,
}
export type Phase = "shake" | "crack" | "pet" | "done"
export type TapAction = "ignore" | "skip" | "close"

local RevealPlan = {}
RevealPlan.SKIP_LOCK = 0.8
RevealPlan.CLOSE_LOCK = 1
RevealPlan.END_LOCK = 0.3 -- after a full animation, a moment before a tap closes
RevealPlan.FADE_IN = 0.3
RevealPlan.SHAKE, RevealPlan.SHAKE_GAP = 0.32, 0.22
RevealPlan.CRACK, RevealPlan.POP = 0.1, 0.25
RevealPlan.GROW = 0.6 -- the pet grows to full size

function RevealPlan.build(tier: Tier, phone: boolean): Plan
	local shakes: { Shake } = {}
	local t = RevealPlan.FADE_IN
	for i = 1, tier.shakes do
		table.insert(shakes, { at = t, dur = RevealPlan.SHAKE, strength = i / tier.shakes })
		t += RevealPlan.SHAKE + RevealPlan.SHAKE_GAP
	end
	local crackAt = t + RevealPlan.CRACK
	local popAt = crackAt + RevealPlan.POP
	return {
		shakes = shakes,
		crackAt = crackAt,
		popAt = popAt,
		doneAt = popAt + RevealPlan.GROW,
		hold = tier.hold,
		confetti = if phone then math.max(1, math.floor(tier.confetti / 2)) else tier.confetti,
		rays = tier.rays,
		glow = math.min(tier.glow, 0.9),
		pulseHz = math.min(tier.pulseHz, 2),
		dim = math.max(tier.dim, 0.35),
		emoji = tier.emoji,
	}
end

-- animation time: real time, or after a skip straight to the end (and on from there)
function RevealPlan.timeline(p: Plan, t: number, skippedAt: number?): number
	if skippedAt and t >= skippedAt then return p.doneAt + (t - skippedAt) end
	return t
end

function RevealPlan.phase(p: Plan, t: number, skippedAt: number?): Phase
	local tl = RevealPlan.timeline(p, t, skippedAt)
	if tl < p.crackAt then return "shake" end
	if tl < p.popAt then return "crack" end
	if tl < p.doneAt then return "pet" end
	return "done"
end

function RevealPlan.canClose(p: Plan, t: number, skippedAt: number?): boolean
	if skippedAt then return t >= skippedAt + RevealPlan.CLOSE_LOCK end
	return t >= p.doneAt + RevealPlan.END_LOCK
end

function RevealPlan.tap(p: Plan, t: number, skippedAt: number?): TapAction
	if t < RevealPlan.SKIP_LOCK then return "ignore" end
	if not skippedAt and t < p.doneAt then return "skip" end
	return if RevealPlan.canClose(p, t, skippedAt) then "close" else "ignore"
end

-- when it closes by itself
function RevealPlan.autoCloseAt(p: Plan, skippedAt: number?): number
	return (skippedAt or p.doneAt) + p.hold
end

return RevealPlan
