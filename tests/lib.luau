-- Shared test helpers. tests/run.sh builds one script per spec:
--   local SRC = [[<the module under test>]]  ..  WITH[path] = [[<more modules>]]  ..  this file  ..  the spec
-- Roblox is not here, so specs stub what the module needs and load it with load(env).

local fails = 0

local function case(name: string, f: () -> ())
	local ok, err = pcall(f)
	if ok then
		print("  PASS " .. name)
	else
		fails += 1
		print("  FAIL " .. name .. ": " .. tostring(err))
	end
end

local function eq(actual: any, expected: any, what: string)
	if actual ~= expected then error(`{what}: expected {tostring(expected)}, got {tostring(actual)}`, 2) end
end

-- call last in every spec: a failing spec makes the luau process exit with an error
local function finish()
	if fails > 0 then error(`{fails} test(s) failed`, 0) end
end

-- run the module under test with these globals (game, script, require, Vector2, ...) on top of the normal ones
local function loadSource(src: string, env: { [string]: any }): any
	local fn = assert(loadstring(src))
	setfenv(fn, setmetatable(env, { __index = getfenv() }))
	return fn()
end
local function load(env: { [string]: any }): any
	return loadSource(SRC, env)
end
-- a module named on a "-- with:" line
local function loadWith(path: string, env: { [string]: any }): any
	return loadSource(assert(WITH[path], `add "-- with: {path}" to the spec`), env)
end

-- what src/shared/Config.luau needs to load: Color3 and Enum stand-ins
local function configEnv(): { [string]: any }
	local function rgb(r: number, g: number, b: number) return { R = r / 255, G = g / 255, B = b / 255 } end
	local enum = setmetatable({}, { __index = function(_, group)
		return setmetatable({}, { __index = function(_, item) return `Enum.{group}.{item}` end })
	end })
	return { Color3 = { fromRGB = rgb, new = function(r, g, b) return { R = r, G = g, B = b } end }, Enum = enum }
end

-- minimal Vector2 / Vector3 stand-ins
local Vec = {}
local function vec(x: number, y: number, z: number?): any
	return setmetatable({ X = x, Y = y, Z = z or 0 }, Vec)
end
Vec.__index = function(v, k)
	if k == "Magnitude" then return math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2) end
	if k == "Unit" then
		local m = math.sqrt(v.X ^ 2 + v.Y ^ 2 + v.Z ^ 2)
		return vec(v.X / m, v.Y / m, v.Z / m)
	end
	return nil
end
Vec.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
Vec.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
-- vector * number, number * vector, or vector * vector (per axis), like Roblox
Vec.__mul = function(a, b)
	if type(a) == "number" then return vec(a * b.X, a * b.Y, a * b.Z) end
	if type(b) == "number" then return vec(a.X * b, a.Y * b, a.Z * b) end
	return vec(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
end
Vec.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
Vec.__unm = function(a) return vec(-a.X, -a.Y, -a.Z) end
Vec.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
Vec.__tostring = function(v) return `({v.X}, {v.Y}, {v.Z})` end
local function v2(x: number, y: number): any return vec(x, y, 0) end
local function v3(x: number, y: number, z: number): any return vec(x, y, z) end
local Vector2 = { new = v2, zero = v2(0, 0) }
local Vector3 = { new = v3, zero = v3(0, 0, 0) }
