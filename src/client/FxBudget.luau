--!strict
-- How many effects we may show: fewer on phones, and other players' effects only nearby.
-- Pure: pass Config.FX in; tests/fx_budget.spec.luau runs it in the Luau CLI.

export type Fx = {
	hitDebris: number, breakDebris: number, maxDebris: number, maxCracks: number, maxPops: number, maxParts: number,
	phoneScale: number, voices: number, othersRadius: number, soundRadius: number,
}
export type Sizes = { hitDebris: number, breakDebris: number, debris: number, cracks: number, pops: number, voices: number }

local FxBudget = {}

-- a count for this device: phones get phoneScale of it, never less than 1
function FxBudget.count(fx: Fx, base: number, phone: boolean): number
	if not phone then return base end
	return math.max(1, math.floor(base * fx.phoneScale))
end

-- every pool size and per-hit count for this device
function FxBudget.sizes(fx: Fx, phone: boolean): Sizes
	local function c(n: number): number return FxBudget.count(fx, n, phone) end
	return {
		hitDebris = c(fx.hitDebris),
		breakDebris = c(fx.breakDebris),
		debris = c(fx.maxDebris),
		cracks = c(fx.maxCracks),
		pops = c(fx.maxPops),
		voices = c(fx.voices),
	}
end

-- close enough to show or hear (distance from the camera)
function FxBudget.near(distance: number, radius: number): boolean
	return distance <= radius
end

return FxBudget
