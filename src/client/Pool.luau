--!strict
-- Reuse effect objects instead of creating and destroying them. Never holds more than `max`:
-- when all are in use, the oldest one is taken back (onSteal resets it) and handed out again.

export type Pool<T> = {
	make: () -> T,
	onSteal: ((T) -> ())?,
	max: number,
	free: { T },
	used: { T }, -- oldest first
}

local Pool = {}

function Pool.new<T>(make: () -> T, max: number, onSteal: ((T) -> ())?): Pool<T>
	return { make = make, onSteal = onSteal, max = math.max(1, max), free = {}, used = {} }
end

function Pool.take<T>(p: Pool<T>): T
	local obj: T
	if #p.free > 0 then
		obj = table.remove(p.free) :: T
	elseif #p.used < p.max then
		obj = p.make()
	else
		obj = table.remove(p.used, 1) :: T
		if p.onSteal then p.onSteal(obj) end
	end
	table.insert(p.used, obj)
	return obj
end

-- hand an object back; giving one that is not in use does nothing
function Pool.give<T>(p: Pool<T>, obj: T)
	local i = table.find(p.used, obj)
	if not i then return end
	table.remove(p.used, i)
	table.insert(p.free, obj)
end

-- every object this pool ever made
function Pool.size<T>(p: Pool<T>): number
	return #p.free + #p.used
end

return Pool
