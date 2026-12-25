--!strict
-- The "chase home" probe: you see how good a badger's egg is before you take it. Each egg gets a rarity floor
-- (Common+, Rare+ or Epic+, how often: Config.CHASE_HOME.tierWeights) shown over the nest in that rarity's color.
-- The pet inside is rolled when it hatches, never below the floor; which animal it is stays a surprise.
-- The floor also picks how hard the badger's chase is (HomeChaseRules.level: 🦡 / 🦡🦡 / 🦡🦡🦡 over the nest). Pure: tests/egg_floor.spec.luau runs it.
-- Luck is only ever won by playing: floors are never sold.
export type RarityLike = { id: string, name: string, weight: number, mult: number }

local EggFloor = {}
EggFloor.ORDER = { "common", "rare", "epic" }
local EMOJI: { [string]: string } = { common = "🥚", rare = "💎", epic = "🔮" }

-- a floor from the weights (r: a random number 0..1)
function EggFloor.pick(weights: { [string]: number }, r: number): string
	local total = 0
	for _, id in EggFloor.ORDER do total += weights[id] or 0 end
	local x = r * total
	for _, id in EggFloor.ORDER do
		x -= weights[id] or 0
		if x < 0 then return id end
	end
	return EggFloor.ORDER[1]
end

-- what the nest shows: "💎 Rare+"
function EggFloor.label(rarities: { RarityLike }, floor: string): string
	for _, r in rarities do
		if r.id == floor then return `{EMOJI[floor] or "🥚"} {r.name}+` end
	end
	return "🥚"
end

local function indexOf(rarities: { RarityLike }, id: string?): number
	for i, r in rarities do
		if r.id == id then return i end
	end
	return 1
end

-- the pet's rarity at hatching: the usual weights, but only this floor or better (nil floor: any)
function EggFloor.roll(rarities: { RarityLike }, floor: string?, r: number): RarityLike
	local from = indexOf(rarities, floor)
	local total = 0
	for i = from, #rarities do total += rarities[i].weight end
	local x = r * total
	for i = from, #rarities do
		x -= rarities[i].weight
		if x < 0 then return rarities[i] end
	end
	return rarities[#rarities]
end

-- the average multiplier of a pet from an egg with floors (for the balance model)
function EggFloor.averageMult(rarities: { RarityLike }, weights: { [string]: number }): number
	local wsum, sum = 0, 0
	for _, id in EggFloor.ORDER do
		local w = weights[id] or 0
		local from = indexOf(rarities, id)
		local rw, rm = 0, 0
		for i = from, #rarities do
			rw += rarities[i].weight
			rm += rarities[i].weight * rarities[i].mult
		end
		if rw > 0 then
			wsum += w
			sum += w * rm / rw
		end
	end
	return if wsum > 0 then sum / wsum else 1
end

return EggFloor
