-- source: src/client/Pool.luau
-- Effects are reused, never more than max exist, and the oldest one is taken back when all are busy.
local P = load({})
local made = 0
local function make() made += 1; return { id = made } end

case("a returned object is reused instead of making a new one", function()
	made = 0
	local p = P.new(make, 4)
	local a = P.take(p)
	P.give(p, a)
	eq(P.take(p), a, "same object"); eq(made, 1, "made")
end)
case("never makes more than max; steals the oldest and resets it", function()
	made = 0
	local stolen = {}
	local p = P.new(make, 3, function(o) table.insert(stolen, o.id) end)
	local a = P.take(p); P.take(p); P.take(p)
	local d = P.take(p)
	eq(made, 3, "made"); eq(P.size(p), 3, "size"); eq(d, a, "oldest reused"); eq(stolen[1], a.id, "reset called")
end)
case("giving back something twice or unknown does nothing", function()
	made = 0
	local p = P.new(make, 2)
	local a = P.take(p)
	P.give(p, a); P.give(p, a); P.give(p, { id = 99 })
	eq(#p.free, 1, "free"); eq(#p.used, 0, "used")
end)
case("max below 1 still gives one object", function()
	made = 0
	local p = P.new(make, 0)
	local a = P.take(p)
	eq(P.take(p), a, "reused"); eq(made, 1, "made")
end)
finish()
