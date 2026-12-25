--!strict
-- Shovel math shared by the server (what really happens) and the client (instant feedback before the server answers).
-- Pure: no Roblox calls, so tests/dig_math.spec.luau runs it in the Luau CLI.

export type LayerLike = { hardness: number, coins: number, minShovel: number? }

local DigMath = {}
DigMath.STAGES = 3

-- how cracked a block looks: 0 = whole, 1..3 = more and more cracks (a broken block is gone, not stage 4)
function DigMath.stage(damage: number, hardness: number): number
	if damage <= 0 or hardness == math.huge then return 0 end
	return math.clamp(math.floor(damage * DigMath.STAGES / hardness) + 1, 1, DigMath.STAGES)
end

-- one more hit. serverDamage: the block's confirmed damage; localDamage: the total this client has predicted so far.
-- Both are totals, so a hit the server already confirmed is never counted twice.
function DigMath.predict(serverDamage: number, localDamage: number, power: number, hardness: number): (number, number, boolean)
	local damage = math.max(serverDamage, localDamage)
	if hardness == math.huge then return damage, 0, false end
	damage += power
	local broke = damage >= hardness
	return damage, if broke then DigMath.STAGES else DigMath.stage(damage, hardness), broke
end

-- this shovel (its Config.SHOVELS index) can dig this layer at all
function DigMath.canDig(layer: LayerLike, shovelLevel: number): boolean
	return layer.hardness ~= math.huge and shovelLevel >= (layer.minShovel or 1)
end

-- the "chase home" probe: while a badger chases you, a hit on the floor (a block whose top is at your feet or lower)
-- breaks grass or dirt at once, whatever the shovel, so you can make a trap while you run
function DigMath.rushHit(layerName: string, chased: boolean, blockTop: number, feetY: number): boolean
	return chased and (layerName == "Grass" or layerName == "Dirt") and blockTop <= feetY + 0.75
end

-- the fixed pattern of glowing blocks: about one in `every`, the same after every field reset
function DigMath.glows(ix: number, iy: number, iz: number, every: number): boolean
	local h = bit32.bxor(ix * 73856093, iy * 19349663, iz * 83492791)
	return h % every == 0
end

-- coins for breaking one block of this layer
function DigMath.coins(layer: LayerLike): number
	return layer.coins
end

return DigMath
