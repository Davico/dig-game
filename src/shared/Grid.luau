--!strict
-- Converts between field cells (ix, iy, iz) and world positions. iy = 0 is the top layer, it grows downward.
local Config = require(script.Parent.Config)

local Grid = {}
local B = Config.BLOCK
local HALF = Config.FIELD.size / 2

function Grid.toWorld(ix: number, iy: number, iz: number): Vector3
	return Vector3.new((ix - HALF) * B + B / 2, -iy * B - B / 2, (iz - HALF) * B + B / 2)
end

function Grid.fromWorld(p: Vector3): (number, number, number)
	return math.floor(p.X / B + HALF), math.floor(-p.Y / B), math.floor(p.Z / B + HALF)
end

function Grid.inField(ix: number, iy: number, iz: number): boolean
	return ix >= 0 and ix < Config.FIELD.size and iz >= 0 and iz < Config.FIELD.size and iy >= 0 and iy < Config.FIELD.depth
end

function Grid.key(ix: number, iy: number, iz: number): number
	return (iy * Config.FIELD.size + iz) * Config.FIELD.size + ix
end

function Grid.layerAt(iy: number): Config.Layer
	for _, l in Config.LAYERS do
		if iy >= l.from and iy <= l.to then
			return l
		end
	end
	return Config.LAYERS[#Config.LAYERS]
end

Grid.NEIGHBORS = {
	{ 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 },
}

return Grid
