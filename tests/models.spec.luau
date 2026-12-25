-- source: src/shared/Models.luau
-- with: src/shared/Config.luau
-- Every pet in Config has its own builder; the five crystal pets have clearly different silhouettes, and the
-- legendary one is the biggest, with a light and sparkles. Roblox is not here: a fake Instance remembers parts,
-- and CFrames keep only their position (rotations are ignored, so boxes are a little rough).

-- colors with :Lerp, for Config and Models
local ColorMeta = {}
ColorMeta.__index = ColorMeta
local function color(r: number, g: number, b: number): any return setmetatable({ R = r, G = g, B = b }, ColorMeta) end
function ColorMeta.Lerp(a, b, t) return color(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
local Color3 = { new = color, fromRGB = function(r, g, b) return color(r / 255, g / 255, b / 255) end }
local env = configEnv()
env.Color3 = Color3
local Config = loadWith("src/shared/Config.luau", env)

-- CFrames: only a position
local CF = {}
CF.__index = CF
local function cf(p): any return setmetatable({ Position = p }, CF) end
CF.__mul = function(a, b)
	if getmetatable(b) == CF then return cf(a.Position + b.Position) end
	return a.Position + b
end
local CFrame = {
	new = function(x, y, z) return cf(v3(x or 0, y or 0, z or 0)) end,
	Angles = function() return cf(v3(0, 0, 0)) end,
	lookAt = function(at) return cf(at) end,
}

-- instances: properties, children, descendants
local Inst = {}
Inst.__index = function(self, k)
	local m = rawget(Inst, k)
	if m then return m end
	return rawget(self, "props")[k]
end
Inst.__newindex = function(self, k, v)
	local props = rawget(self, "props")
	if k == "Parent" then
		local old = props.Parent
		if old then
			local list = rawget(old, "children")
			local i = table.find(list, self)
			if i then table.remove(list, i) end
		end
		if v then table.insert(rawget(v, "children"), self) end
	end
	props[k] = v
end
function Inst.IsA(self, c) return rawget(self, "class") == c or (c == "BasePart" and rawget(self, "class") == "Part") end
function Inst.GetChildren(self) return table.clone(rawget(self, "children")) end
function Inst.GetDescendants(self)
	local out = {}
	local function walk(i)
		for _, c in rawget(i, "children") do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Inst.AddTag() end
local Instance = { new = function(class) return setmetatable({ class = class, props = {}, children = {} }, Inst) end }

local M = load({ script = { Parent = { Config = Config } }, require = function(x) return x end, Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = env.Enum })

local function rarity(id: string)
	for _, r in Config.RARITIES do if r.id == id then return r end end
	error(id)
end
local function build(def)
	return M.pet(def, rarity(def.rarity), CFrame.new(0, 0, 0))
end
local function parts(m): { any }
	local out = {}
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(out, d) end end
	return out
end
local function has(m, class: string): boolean
	for _, d in m:GetDescendants() do if d:IsA(class) then return true end end
	return false
end
-- width (x), height (y), depth (z) of all parts together
local function box(m): (number, number, number)
	local x0, y0, z0, x1, y1, z1 = math.huge, math.huge, math.huge, -math.huge, -math.huge, -math.huge
	for _, p in parts(m) do
		local c, s = p.CFrame.Position, p.Size
		x0, x1 = math.min(x0, c.X - s.X / 2), math.max(x1, c.X + s.X / 2)
		y0, y1 = math.min(y0, c.Y - s.Y / 2), math.max(y1, c.Y + s.Y / 2)
		z0, z1 = math.min(z0, c.Z - s.Z / 2), math.max(z1, c.Z + s.Z / 2)
	end
	return x1 - x0, y1 - y0, z1 - z0
end

case("every egg has exactly one pet per rarity, each with its own shape", function()
	for eggId in Config.EGGS do
		local byRarity, shapes = {}, {}
		for _, p in Config.PETS do
			if p.egg == eggId then
				if byRarity[p.rarity] then error(`{eggId}: two {p.rarity} pets`) end
				if shapes[p.shape] then error(`{eggId}: shape {p.shape} twice`) end
				byRarity[p.rarity], shapes[p.shape] = true, true
			end
		end
		for _, r in Config.RARITIES do if not byRarity[r.id] then error(`{eggId}: no {r.id} pet`) end end
	end
end)
case("crystal pet shapes are new: no other egg uses them", function()
	for _, a in Config.PETS do
		for _, b in Config.PETS do
			if a.egg == "crystal" and b.egg ~= "crystal" and a.shape == b.shape then error(`{a.name} looks like {b.name}`) end
		end
	end
end)
case("every pet has a builder and stays at most 40 parts", function()
	for _, def in Config.PETS do
		if not M.SHAPES[def.shape] then error(`no builder for {def.shape}`) end
		local m = build(def)
		local n = #parts(m)
		if n > 40 then error(`{def.name}: {n} parts`) end
		if m.PrimaryPart == nil then error(`{def.name}: no PrimaryPart`) end
	end
end)
case("the five crystal pets have clearly different silhouettes", function()
	local list = {}
	for _, def in Config.PETS do
		if def.egg == "crystal" then
			local w, h, d = box(build(def))
			print(`    {def.name}: {math.floor(w * 10) / 10} x {math.floor(h * 10) / 10} x {math.floor(d * 10) / 10}`)
			table.insert(list, { name = def.name, w = w, h = h, d = d })
		end
	end
	eq(#list, 5, "crystal pets")
	for i = 1, #list do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			local most = math.max(math.abs(a.w - b.w), math.abs(a.h - b.h), math.abs(a.d - b.d))
			if most < 0.8 then error(`{a.name} and {b.name} are the same size ({most})`) end
		end
	end
end)
case("the legendary crystal pet is the biggest, glows and sparkles", function()
	local best, bestV, legend = nil, 0, nil
	for _, def in Config.PETS do
		if def.egg == "crystal" then
			local w, h, d = box(build(def))
			if w * h * d > bestV then best, bestV = def, w * h * d end
			if def.rarity == "legendary" then legend = def end
		end
	end
	eq(best and best.id, legend and legend.id, "biggest")
	local m = build(legend)
	eq(has(m, "PointLight"), true, "light"); eq(has(m, "Sparkles"), true, "sparkles")
end)
case("the crystal egg has glowing shards, the meadow egg does not", function()
	local function neon(m): number
		local n = 0
		for _, p in parts(m) do if p.Material == "Enum.Material.Neon" then n += 1 end end
		return n
	end
	if neon(M.egg("crystal", CFrame.new(0, 0, 0))) < 4 then error("crystal egg without shards") end
	eq(neon(M.egg("grass", CFrame.new(0, 0, 0))), 0, "meadow egg")
end)
finish()
