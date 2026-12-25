--!strict
-- How strongly a chase is felt, from how close the guard is. Pure: numbers come in as cfg (Config.PRESSURE), so
-- tests/chase_pressure.spec.luau runs it in the Luau CLI.
export type Cfg = {
	near: number, far: number, rise: number, fall: number, glow: number, edge: number,
	colors: { [string]: Color3 }, sounds: { [string]: string },
}

local ChasePressureRules = {}

-- 1 when the guard is `near` studs away or closer, 0 at `far` or farther, smooth in between
function ChasePressureRules.closeness(cfg: Cfg, distance: number): number
	if cfg.far <= cfg.near then return if distance <= cfg.near then 1 else 0 end
	local k = math.clamp((cfg.far - distance) / (cfg.far - cfg.near), 0, 1)
	return k * k * (3 - 2 * k) -- smoothstep: no sudden start or end
end

-- follow the target smoothly: up in about cfg.rise seconds, down in about cfg.fall seconds. Never overshoots, and a
-- frame never jumps far, so nothing blinks.
function ChasePressureRules.approach(cfg: Cfg, shown: number, target: number, dt: number): number
	local tau = if target > shown then cfg.rise else cfg.fall
	if tau <= 0 then return target end
	return shown + (target - shown) * (1 - math.exp(-dt / tau))
end

-- the edge glow's transparency at the screen edge: 1 (none) .. 1 - cfg.glow (the strongest, never covering the view)
function ChasePressureRules.glowTransparency(cfg: Cfg, shown: number): number
	return 1 - cfg.glow * math.clamp(shown, 0, 1)
end

-- a badger getting ready to charge ("windup", the "chase home" probe) is felt at full strength, however far it is
function ChasePressureRules.boost(closeness: number, guardState: string?): number
	if guardState == "windup" then return 1 end
	return closeness
end

-- the loop for this kind of guard (Config.SOUNDS name), nil: none
function ChasePressureRules.sound(cfg: Cfg, kind: string?): string?
	return if kind then cfg.sounds[kind] else nil
end

-- the glow's color for this kind of guard (an unknown kind: soft white)
function ChasePressureRules.color(cfg: Cfg, kind: string?): Color3
	return (if kind then cfg.colors[kind] else nil) or Color3.new(1, 1, 1)
end

return ChasePressureRules
