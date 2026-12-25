--!strict
-- Which glowing crystal blocks get shards and a light: the nearest few. Pure: tests/glow_pick.spec.luau.

local GlowPick = {}

-- the n nearest positions within radius of `from`, nearest first (keys of `spots`)
function GlowPick.nearest<K>(spots: { [K]: Vector3 }, from: Vector3, n: number, radius: number): { K }
	local list: { { key: K, d: number } } = {}
	for key, pos in spots do
		local d = (pos - from).Magnitude
		if d <= radius then table.insert(list, { key = key, d = d }) end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	local out: { K } = {}
	for i = 1, math.min(n, #list) do table.insert(out, list[i].key) end
	return out
end

-- the face of a block that looks most toward a point: a unit axis (1, 0, 0), (0, -1, 0)...
function GlowPick.face(blockPos: Vector3, toward: Vector3): Vector3
	local d = toward - blockPos
	local ax, ay, az = math.abs(d.X), math.abs(d.Y), math.abs(d.Z)
	if ax >= ay and ax >= az then return Vector3.new(if d.X >= 0 then 1 else -1, 0, 0) end
	if ay >= az then return Vector3.new(0, if d.Y >= 0 then 1 else -1, 0) end
	return Vector3.new(0, 0, if d.Z >= 0 then 1 else -1)
end

return GlowPick
