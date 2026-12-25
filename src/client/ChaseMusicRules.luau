--!strict
-- How loud the chase music is. Pure: numbers come in as cfg (Config.CHASE_MUSIC), so tests/chase_music.spec.luau runs
-- it in the Luau CLI.
--   * only while a guard chases you: up in cfg.fadeIn seconds (quick), down in cfg.fadeOut when it ends (slow: relief)
--   * the badger falls into a hole ("trapped"): the music goes down to cfg.duck for cfg.duckTime seconds, so the fall
--     is heard, then comes back
--   * the closer the guard, the quieter the music (cfg.near), so the paws / wings stay on top. The closeness is
--     followed in cfg.follow seconds and kept as it was when the chase ends: the music never gets louder on the plot
export type Cfg = {
	fadeIn: number, fadeOut: number, duck: number, duckTime: number, duckIn: number, duckOut: number, near: number,
	follow: number,
	music: { [string]: string },
}
export type State = { level: number, duckLeft: number, duckMul: number, near: number, prevGuard: string? }

local ChaseMusicRules = {}

function ChaseMusicRules.new(): State
	return { level = 0, duckLeft = 0, duckMul = 1, near = 0, prevGuard = nil }
end

-- move `from` toward `to` by at most `dt / time` (linear; time <= 0: at once)
local function toward(from: number, to: number, time: number, dt: number): number
	if time <= 0 then return to end
	local step = dt / time
	if from < to then return math.min(to, from + step) end
	return math.max(to, from - step)
end

-- one frame: the music's volume share 0..1. chased: a guard chases you now; guardState: its nest's "Badger" attribute
-- (nil for other guards); closeness: 0 (far) .. 1 (right behind you), ChasePressureRules.closeness
function ChaseMusicRules.step(cfg: Cfg, st: State, chased: boolean, guardState: string?, closeness: number, dt: number): number
	st.level = if chased then toward(st.level, 1, cfg.fadeIn, dt) else toward(st.level, 0, cfg.fadeOut, dt)
	if chased then st.near = toward(st.near, math.clamp(closeness, 0, 1), cfg.follow, dt) end
	if guardState == "trapped" and st.prevGuard ~= "trapped" then st.duckLeft = cfg.duckTime end
	st.prevGuard = guardState
	if st.duckLeft > 0 then
		st.duckLeft = math.max(0, st.duckLeft - dt)
		-- (1 - duck) over duckIn seconds: down to cfg.duck in duckIn
		st.duckMul = toward(st.duckMul, cfg.duck, cfg.duckIn / math.max(1 - cfg.duck, 0.01), dt)
	else
		st.duckMul = toward(st.duckMul, 1, cfg.duckOut / math.max(1 - cfg.duck, 0.01), dt)
	end
	return st.level * st.duckMul * (1 - cfg.near * st.near)
end

-- the music for this kind of guard (Config.SOUNDS name), nil: none
function ChaseMusicRules.name(cfg: Cfg, kind: string?): string?
	return if kind then cfg.music[kind] else nil
end

return ChaseMusicRules
