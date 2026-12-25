--!strict
-- All game numbers live here, so balancing never needs a code change.

local Config = {}

Config.BLOCK = 4 -- studs per block
Config.FIELD = { size = 24, depth = 31 } -- 24x24 columns, 31 layers (the last one is bedrock)
Config.FIELD_RESET_MINUTES = 15
-- minInterval: the average time between hits the server allows; burst: hits that may arrive together
-- (network lag bunches them up), refilled at that average pace
Config.DIG = { reach = 18, minInterval = 0.12, burst = 3 }
Config.MAX_LADDERS = 40
Config.LADDER_STACK = 3 -- one tap places up to this many ladders, straight up through empty cells in reach
-- effect budget (client). hitDebris/breakDebris: little cubes per hit and per broken block;
-- maxDebris/maxCracks/maxPops: how many may exist at once (pools), maxParts: all of them together;
-- phoneScale: phones get this share of everything; voices: copies of one sound that may play at once;
-- othersRadius: other players' dig effects show only this close (studs); soundRadius: world sounds play only this close
Config.FX = {
	hitDebris = 3, breakDebris = 8, maxDebris = 40, maxCracks = 8, maxPops = 6, maxParts = 60,
	phoneScale = 0.5, voices = 3, othersRadius = 60, soundRadius = 45,
}
-- touch: a still finger digs, a moving finger turns the camera (pixels, seconds)
--   tapMax: shorter = one shovel hit, longer = keep digging; ladderTapMax: a ladder is placed on a tap this short
--   slop: how far a finger may slide before digging starts; digSlop: once digging
--   joystickPad: a touch this close to the joystick's frame never digs (it is walking);
--   joystickW/joystickH: without a joystick frame, the bottom-left zone (share of the screen width and of its height)
Config.TOUCH = { slop = 14, digSlop = 40, tapMax = 0.15, ladderTapMax = 0.35, joystickPad = 40, joystickW = 0.4, joystickH = 0.55 }

-- coins: what breaking one block of this layer pays; minShovel: the weakest shovel (Config.SHOVELS index) that digs it;
-- glow: some blocks of this layer glow (Config.CRYSTAL)
export type Layer = { name: string, from: number, to: number, hardness: number, coins: number, color: Color3, color2: Color3, material: Enum.Material, minShovel: number?, glow: boolean? }
Config.LAYERS = {
	{ name = "Grass", from = 0, to = 0, hardness = 1, coins = 1, color = Color3.fromRGB(106, 204, 92), color2 = Color3.fromRGB(86, 180, 74), material = Enum.Material.Grass },
	{ name = "Dirt", from = 1, to = 9, hardness = 2, coins = 1, color = Color3.fromRGB(171, 116, 66), color2 = Color3.fromRGB(150, 99, 55), material = Enum.Material.Ground },
	{ name = "Clay", from = 10, to = 19, hardness = 6, coins = 3, color = Color3.fromRGB(214, 120, 80), color2 = Color3.fromRGB(190, 101, 68), material = Enum.Material.Sandstone },
	{ name = "Crystal", from = 20, to = 29, hardness = 16, coins = 8, color = Color3.fromRGB(62, 50, 118), color2 = Color3.fromRGB(52, 42, 102), material = Enum.Material.Slate, minShovel = 3, glow = true },
	{ name = "Bedrock", from = 30, to = 30, hardness = math.huge, coins = 0, color = Color3.fromRGB(70, 70, 82), color2 = Color3.fromRGB(58, 58, 70), material = Enum.Material.Slate },
} :: { Layer }

-- the crystal layer (client look). glowEvery: about one block in this many glows (a fixed pattern); glowColor: its color
--   lights: glowing blocks near you that get shards and a light (phones get Config.FX.phoneScale of it);
--   radius: only this close (studs); shards: little crystals on the face you look at; lightRange/lightBrightness: the light
-- mood while you are down there: fade = studs below the crystal top until it is full, moodTime = seconds to settle;
--   ambient/outdoor/brightness: Lighting; tint/saturation: a ColorCorrection; sparkles: floating sparkles per second
Config.CRYSTAL = {
	glowEvery = 6, glowColor = Color3.fromRGB(120, 95, 230),
	lights = 10, radius = 36, shards = 3, lightRange = 12, lightBrightness = 1.6,
	fade = 8, moodTime = 1.5, ambient = Color3.fromRGB(70, 55, 120), outdoor = Color3.fromRGB(60, 50, 105), brightness = 1.2,
	tint = Color3.fromRGB(225, 212, 255), saturation = 0.15, sparkles = 14,
}

export type Shovel = { id: string, name: string, power: number, price: number, color: Color3 }
Config.SHOVELS = {
	{ id = "wood", name = "Wooden Shovel", power = 1, price = 0, color = Color3.fromRGB(176, 122, 70) },
	{ id = "stone", name = "Stone Shovel", power = 2, price = 150, color = Color3.fromRGB(150, 150, 160) },
	{ id = "iron", name = "Iron Shovel", power = 4, price = 7000, color = Color3.fromRGB(215, 220, 230) },
	{ id = "crystal", name = "Crystal Shovel", power = 8, price = 25000, color = Color3.fromRGB(120, 220, 255) },
} :: { Shovel }

export type Rarity = { id: string, name: string, weight: number, mult: number, color: Color3 }
Config.RARITIES = {
	{ id = "common", name = "Common", weight = 60, mult = 1, color = Color3.fromRGB(220, 220, 220) },
	{ id = "uncommon", name = "Uncommon", weight = 25, mult = 3, color = Color3.fromRGB(110, 230, 120) },
	{ id = "rare", name = "Rare", weight = 10, mult = 8, color = Color3.fromRGB(80, 170, 255) },
	{ id = "epic", name = "Epic", weight = 4, mult = 20, color = Color3.fromRGB(190, 110, 255) },
	{ id = "legendary", name = "Legendary", weight = 1, mult = 60, color = Color3.fromRGB(255, 200, 60) },
} :: { Rarity }

-- the egg opening, one tier per rarity: rarer pets get more shakes, confetti and light rays.
-- Every tier is happy (common too), and none flashes white or flickers.
--   shakes: times the egg shakes before it cracks; confetti: pieces (phones get half); rays: light rays (0 = none)
--   glow: soft circle behind the pet, as a part of the 3D view (at most 0.9); hold: seconds before it closes by itself
--   pulseHz: how fast the glow breathes (at most 2); dim: background transparency (at least 0.35: dimmed, never bright)
export type RevealTier = { shakes: number, confetti: number, rays: number, glow: number, hold: number, pulseHz: number, dim: number, emoji: string }
Config.REVEAL = {
	common = { shakes = 2, confetti = 12, rays = 0, glow = 0.55, hold = 4, pulseHz = 0.8, dim = 0.45, emoji = "🎉" },
	uncommon = { shakes = 3, confetti = 18, rays = 0, glow = 0.65, hold = 4.5, pulseHz = 0.9, dim = 0.42, emoji = "🌟" },
	rare = { shakes = 3, confetti = 26, rays = 6, glow = 0.75, hold = 5, pulseHz = 1, dim = 0.4, emoji = "💎" },
	epic = { shakes = 4, confetti = 36, rays = 8, glow = 0.85, hold = 5.5, pulseHz = 1.2, dim = 0.38, emoji = "🔮" },
	legendary = { shakes = 5, confetti = 50, rays = 12, glow = 0.9, hold = 6, pulseHz = 1.5, dim = 0.35, emoji = "👑" },
} :: { [string]: RevealTier }

export type PetDef = { id: string, name: string, egg: string, rarity: string, body: Color3, accent: Color3, shape: string }
-- one pet per rarity per egg: the egg decides the pool, the rarity roll decides the pet
Config.PETS = {
	{ id = "chick", name = "Chick", egg = "grass", rarity = "common", body = Color3.fromRGB(255, 226, 90), accent = Color3.fromRGB(255, 150, 40), shape = "bird" },
	{ id = "bunny", name = "Bunny", egg = "grass", rarity = "uncommon", body = Color3.fromRGB(245, 245, 250), accent = Color3.fromRGB(255, 160, 190), shape = "bunny" },
	{ id = "frog", name = "Frog", egg = "grass", rarity = "rare", body = Color3.fromRGB(90, 200, 90), accent = Color3.fromRGB(255, 255, 255), shape = "frog" },
	{ id = "fox", name = "Fox", egg = "grass", rarity = "epic", body = Color3.fromRGB(255, 138, 61), accent = Color3.fromRGB(255, 255, 255), shape = "fox" },
	{ id = "golddeer", name = "Golden Deer", egg = "grass", rarity = "legendary", body = Color3.fromRGB(255, 205, 70), accent = Color3.fromRGB(255, 245, 200), shape = "deer" },
	{ id = "mole", name = "Mole", egg = "clay", rarity = "common", body = Color3.fromRGB(95, 80, 90), accent = Color3.fromRGB(255, 160, 170), shape = "mole" },
	{ id = "hedgehog", name = "Hedgehog", egg = "clay", rarity = "uncommon", body = Color3.fromRGB(140, 100, 70), accent = Color3.fromRGB(240, 210, 170), shape = "hedgehog" },
	{ id = "armadillo", name = "Armadillo", egg = "clay", rarity = "rare", body = Color3.fromRGB(200, 160, 110), accent = Color3.fromRGB(150, 110, 70), shape = "armadillo" },
	{ id = "owl", name = "Cave Owl", egg = "clay", rarity = "epic", body = Color3.fromRGB(150, 120, 220), accent = Color3.fromRGB(255, 230, 120), shape = "bird" },
	{ id = "lavadragon", name = "Lava Dragon", egg = "clay", rarity = "legendary", body = Color3.fromRGB(230, 70, 50), accent = Color3.fromRGB(255, 200, 60), shape = "dragon" },
	{ id = "glowsnail", name = "Glow Snail", egg = "crystal", rarity = "common", body = Color3.fromRGB(170, 230, 210), accent = Color3.fromRGB(120, 95, 230), shape = "snail" },
	{ id = "crystalbat", name = "Crystal Bat", egg = "crystal", rarity = "uncommon", body = Color3.fromRGB(90, 80, 140), accent = Color3.fromRGB(140, 200, 255), shape = "bat" },
	{ id = "gemcrab", name = "Gem Crab", egg = "crystal", rarity = "rare", body = Color3.fromRGB(240, 120, 110), accent = Color3.fromRGB(110, 240, 255), shape = "crab" },
	{ id = "axolotl", name = "Star Axolotl", egg = "crystal", rarity = "epic", body = Color3.fromRGB(255, 170, 210), accent = Color3.fromRGB(255, 90, 180), shape = "axolotl" },
	{ id = "phoenix", name = "Prism Phoenix", egg = "crystal", rarity = "legendary", body = Color3.fromRGB(255, 250, 240), accent = Color3.fromRGB(255, 200, 60), shape = "phoenix" },
} :: { PetDef }

-- PROBE "chase home" (the badger and Meadow Eggs only; the mole and Echo stay as they are). on = false: all as before.
-- Taking a badger's egg starts a chase to the border of your plot. Plots are safe: it never steps on one.
-- The lazy player test (CLAUDE.md): running straight home without a trick loses the egg, except on the first eggs.
--   shout: seconds after the theft until "MY EGG! ❗"; runAt: it starts running (at most 1 s after the theft)
--   maxChase: it gives up after this long whatever happens (nothing can keep it stuck)
--   tunnel/surface: its speed in studs/s, times the level's speed (CARRY_SPEED is 12: always a bit slower than you)
--   charge (on the surface only): it stops for windup seconds (a red band on the ground shows the exact path, 2 x reach
--     wide, and the charge sound plays), then runs straight at chargeSpeed. It starts when you are chargeMin..chargeMax
--     studs away; the band goes through you and overshoot studs past you (at most chargeDist, never onto a plot).
--     Never while the protection after a touch lasts. reach: studs sideways from its middle that count as a touch
--   trap: a floor block the carrier breaks during the chase. It cannot see it, falls in, is dizzy for the level's
--     trapped seconds, then climbs out (1 block), or burrows (levels that come back). Each trap works once and uses up one charge.
--     trapCooldown: seconds between two TRAP button presses
--   a touch: on easy you stumble (stumble seconds without walking, the egg stays), it stops touchPause seconds to
--     gloat, and protect seconds nothing counts. On the other levels the egg goes back to its nest
--   ladders: it never climbs. When you go up a ladder it burrows (the level's burrow seconds), and when you are out it rumbles
--     under the ground (the level's rumble seconds: a mound follows popBehind studs behind you, never in front), then
--     pops out there (popTime)
--   stuckTime: it cannot reach you and gets no closer for this long: it burrows and pops out behind you
--   homeBurrow: at the end it burrows at the plot's edge and comes up in its nest (it never walks back)
--   tierWeights: how often a nest shows Common+, Rare+ or Epic+ (the pet inside is rolled at hatching, at least that)
--   levels (Guard/HomeChaseRules): easy for the first easyEggs eggs brought home, then the egg's rarity floor picks
--     common / rare / epic; after loseStreak eggs lost in a row the next chase is one level easier.
--     speed: x tunnel/surface; charges: at most per chase; keepEgg: a touch only makes you stumble; comeBack: after a
--     hole or a miss it burrows and pops out behind you; dizzy: seconds of ⭐ after a miss; burrow, rumble: see ladders;
--     trapped: seconds in a hole
--   quake: seconds the ground shakes for the thief at "MY EGG!"; eggJump: seconds the egg flies into the incubator
--   tipNear: studs from the badger where the first chase's TRAP tip shows
Config.CHASE_HOME = {
	on = true,
	shout = 0.3, runAt = 1.0, maxChase = 30,
	tunnel = 11, surface = 11,
	windup = 0.8, chargeSpeed = 50, overshoot = 16, chargeDist = 40, chargeMin = 5, chargeMax = 18, reach = 3,
	trapCooldown = 4,
	stumble = 0.6, touchPause = 0.8, protect = 2,
	popBehind = 9, popTime = 0.2, stuckTime = 1.5, homeBurrow = 0.6,
	tierWeights = { common = 85, rare = 12, epic = 3 } :: { [string]: number },
	easyEggs = 2, loseStreak = 2,
	levelOrder = { "easy", "common", "rare", "epic" },
	levels = {
		easy = { speed = 0.85, charges = 1, keepEgg = true, comeBack = false, dizzy = 1.5, burrow = 0.5, rumble = 0.6, trapped = 2 },
		common = { speed = 1, charges = 1, keepEgg = false, comeBack = false, dizzy = 1.5, burrow = 0.5, rumble = 0.6, trapped = 2 },
		rare = { speed = 1.04, charges = 2, keepEgg = false, comeBack = true, dizzy = 0.2, burrow = 0.3, rumble = 0.25, trapped = 0.7 },
		epic = { speed = 1.08, charges = 2, keepEgg = false, comeBack = true, dizzy = 0.1, burrow = 0.25, rumble = 0.2, trapped = 0.6 },
	} :: { [string]: { speed: number, charges: number, keepEgg: boolean, comeBack: boolean, dizzy: number, burrow: number, rumble: number, trapped: number } },
	quake = 0.6, eggJump = 0.7, tipNear = 14,
}
local PROBE = Config.CHASE_HOME.on

export type EggDef = { id: string, name: string, base: number, hatchSeconds: number, color: Color3, spots: Color3, shards: boolean? }
-- base = coins per second of a common pet from this egg (rarity multiplies it); shards: glowing crystals on the shell
Config.EGGS = {
	grass = { id = "grass", name = "Meadow Egg", base = 1, hatchSeconds = if PROBE then 5 else 20, color = Color3.fromRGB(190, 240, 150), spots = Color3.fromRGB(90, 180, 80) },
	clay = { id = "clay", name = "Cave Egg", base = 3, hatchSeconds = 75, color = Color3.fromRGB(240, 170, 120), spots = Color3.fromRGB(170, 90, 60) },
	crystal = { id = "crystal", name = "Crystal Egg", base = 15, hatchSeconds = 120, color = Color3.fromRGB(170, 240, 255), spots = Color3.fromRGB(150, 110, 240), shards = true },
} :: { [string]: EggDef }

-- nests are carved into the field: badger nests (freeze when it wakes), mole gates (repeat the light pattern) and
-- Echo's crystal chambers (ring a bell, take the egg while it sniffs, climb out of the crystal layer)
export type NestDef = { kind: string, egg: string, ix: number, iy: number, iz: number }
-- the probe: more badger nests, closer to the surface (some only 2 blocks of roof), spread so that from every plot the
-- way home is neither very short nor very long (tests/home_chase.spec.luau checks it)
local BADGER_NESTS: { NestDef } = if PROBE then {
	{ kind = "badger", egg = "grass", ix = 8, iy = 3, iz = 5 },
	{ kind = "badger", egg = "grass", ix = 12, iy = 3, iz = 5 },
	{ kind = "badger", egg = "grass", ix = 15, iy = 6, iz = 8 },
	{ kind = "badger", egg = "grass", ix = 15, iy = 3, iz = 11 },
	{ kind = "badger", egg = "grass", ix = 16, iy = 4, iz = 17 },
	{ kind = "badger", egg = "grass", ix = 6, iy = 3, iz = 17 },
	{ kind = "badger", egg = "grass", ix = 6, iy = 4, iz = 13 },
	{ kind = "badger", egg = "grass", ix = 16, iy = 7, iz = 14 },
	{ kind = "badger", egg = "grass", ix = 7, iy = 6, iz = 9 },
	{ kind = "badger", egg = "grass", ix = 12, iy = 6, iz = 15 },
} else {
	{ kind = "badger", egg = "grass", ix = 4, iy = 4, iz = 4 },
	{ kind = "badger", egg = "grass", ix = 17, iy = 5, iz = 6 },
	{ kind = "badger", egg = "grass", ix = 6, iy = 6, iz = 17 },
	{ kind = "badger", egg = "grass", ix = 16, iy = 4, iz = 17 },
}
Config.NESTS = table.clone(BADGER_NESTS)
for _, d in {
	{ kind = "mole", egg = "clay", ix = 10, iy = 13, iz = 4 },
	{ kind = "mole", egg = "clay", ix = 4, iy = 15, iz = 12 },
	{ kind = "mole", egg = "clay", ix = 17, iy = 14, iz = 15 },
	{ kind = "echo", egg = "crystal", ix = 11, iy = 25, iz = 11 },
	{ kind = "echo", egg = "crystal", ix = 19, iy = 26, iz = 10 },
	{ kind = "echo", egg = "crystal", ix = 11, iy = 26, iz = 19 },
} :: { NestDef } do
	table.insert(Config.NESTS, d)
end
-- chamber size per kind: half = cells from the center to a side wall (1 = 3x3), height = cells up from the floor cell
export type NestShape = { half: number, height: number }
Config.NEST_SHAPES = {
	badger = { half = 1, height = 2 },
	mole = { half = 1, height = 2 },
	echo = { half = 2, height = 3 }, -- 5x5, 3 high: room for the egg, Echo and three bells
} :: { [string]: NestShape }
Config.EGG_RESPAWN = if PROBE then 30 else 45
-- the badger. Asleep, then awake for a while: who moves inside the nest is pushed out, but an egg carrier is chased.
--   react: seconds after the eyes open before moving counts; headStart: the ❗ moment before it runs
--   speedStart/speedGain/speedMax: chase speed in studs/s (start, gain per second, top; CARRY_SPEED is 12)
--   firstEggSpeed: top speed while the player has not hatched any egg yet (a beginner can always get away)
--   chaseTime: seconds before it gives up; leash: it gives up when you are this many cells from the nest
--   giveUpAbove/aboveHold: you are this many blocks above it, where it cannot walk, for this long (a ladder)
--   catchRange: studs sideways for a bonk; catchHeight/catchBelow: your feet at most this much above / below its feet
--   repath: seconds between path updates; confused: seconds of ❓; returnSpeed: walking home
--   restAfterEscape: after you got away it sleeps this long (a calm moment), instead of sleepMin..sleepMax
--   restAfterCatch: after it caught you it sleeps this long: still a breather, but a new try comes sooner
Config.BADGER = {
	sleepMin = 3.5, sleepMax = 6, warn = 0.8, awakeMin = 1.6, awakeMax = 2.6, moveTolerance = 2.5, push = 70,
	react = 0.5, headStart = 1,
	speedStart = 11, speedGain = 1.5, speedMax = 14.5, firstEggSpeed = 11,
	chaseTime = 10, leash = 14, giveUpAbove = 2, aboveHold = 0.5,
	catchRange = 4, catchHeight = 3, catchBelow = 2,
	repath = 0.25, confused = 1.5, returnSpeed = 8, restAfterEscape = 15, restAfterCatch = 8,
}
-- Echo, the blind crystal dragon: it only hears. It hovers by its egg; three bells stand in the chamber's corners.
--   warnRadius: studs from the egg where it hears you (while it is home); warnTime: seconds of warning before it pushes
--     (it turns to you, its ears go up, the full bells light up and you read "Echo hears you! Ring a bell")
--   push: studs/s of its gentle push (sideways only, it stops at the chamber's edge; not the badger's push);
--     pushRest: seconds after a push before it may warn or push that player again; boopPush: studs of the "Boop!"
--     at a bell; catchPush: the knock when it catches a thief (the badger uses BADGER.push)
--   flySpeed: flying to a bell and back home; sniff: seconds it sniffs at a bell; boop: studs around that bell where
--     it finds (and gently pushes) someone; refill: seconds until a rung bell can ring again
--   alert: seconds of ❓/❗ before it chases the thief; minLayer: it never flies above this row (the crystal top)
--   the chase uses the same rules as the badger (Guard/ChaseRules): speedStart/speedGain/speedMax, chaseTime, leash
--     (cells from the nest), giveUpAbove/aboveHold (you climbed out of the crystal layer), catchRange/catchHeight/
--     catchBelow (it flies, so it touches you on a ladder too); restAfterEscape/restAfterCatch: it rests (bells do
--     nothing) after a chase; sleepMin/sleepMax are unused (it never naps on its own)
Config.ECHO = {
	warnRadius = 6, warnTime = 2, push = 20, pushRest = 3, boopPush = 4, catchPush = 35,
	flySpeed = 8, sniff = 4, boop = 5, refill = 10, alert = 1.5, minLayer = 20,
	speedStart = 7, speedGain = 1, speedMax = 13.5, firstEggSpeed = 13.5,
	chaseTime = 20, leash = 16, giveUpAbove = 1, aboveHold = 0.3,
	catchRange = 3.5, catchHeight = 4, catchBelow = 4,
	repath = 0.25, confused = 1.5, returnSpeed = 6,
	restAfterEscape = 15, restAfterCatch = 8, sleepMin = 0, sleepMax = 0,
}
-- how nest guards move (Guard/Walker): falling speed in studs/s
Config.GUARD = { fallSpeed = 30 }
-- notes: the four pad tones are one sound (mole_note) played at these speeds (red, blue, yellow, green)
Config.MOLE = { seqLength = 3, flash = 0.55, open = 25, notes = { 1, 1.26, 1.5, 2 } }

Config.CARRY_SPEED = 12 -- walk speed while carrying an egg (normal 16)
Config.INCUBATORS = 3
Config.PLOTS = 8
Config.PLOT_RADIUS = 92
Config.PLOT_SIZE = 44 -- studs, square

-- sound effects. id: a Creator Store number, "rbxassetid://…" or "rbxasset://…"; "" = silent (no error).
-- volume: Roblox Sound.Volume (0..10, 1 = the file as uploaded); pitch: playback speed (default 1);
-- voices: how many may play at once (default 2).
-- cut: for sounds longer than the time between two hits: when one starts, the others of that name still playing
-- fade out in this many seconds, so they do not pile up.
-- Every sound also goes through one SoundGroup at SFX_VOLUME (0 when the sound button mutes), so phones are loud enough.
-- Digging and coins repeat all the time, so they stay quieter than the one-off sounds. Pet income has no sound on purpose.
Config.SFX_VOLUME = 1.5
-- loop: plays as a loop (Sfx.loop); /soundtest plays it for a while, then stops it
-- slide: the pitch slides to this many times its start over slideTime seconds (a slide whistle)
export type SoundDef = { id: string, volume: number, pitch: number?, voices: number?, cut: number?, loop: boolean?, slide: number?, slideTime: number? }
local REVEAL_JINGLE = "9116421827" -- common, uncommon, rare: one jingle, a little higher per tier; epic and legendary have their own
Config.SOUNDS = {
	dig_grass = { id = "9118684997", volume = 0.9, voices = 3 },
	dig_dirt = { id = "9118598279", volume = 0.9, voices = 3 },
	dig_clay = { id = "9118608006", volume = 0.9, voices = 3, cut = 0.08 },
	dig_crystal = { id = "9119938301", volume = 0.9, voices = 3, cut = 0.08 },
	dig_blocked = { id = "9118608006", volume = 0.9, pitch = 0.7, cut = 0.08 }, -- the clay hit, lower: "tonk"
	block_break = { id = "9118598973", volume = 1.2, voices = 3 },
	coin = { id = "130378474223829", volume = 0.7, voices = 3 },
	egg_take = { id = "9126072027", volume = 1.1 },
	badger_snore = { id = "9113861981", volume = 0.9 },
	badger_wake = { id = "9113629517", volume = 1.3, pitch = 1.3 }, -- higher: funnier, and done before the eyes open
	badger_caught = { id = "9113854411", volume = 1.2 },
	mole_note = { id = "9120288444", volume = 1, voices = 3 },
	mole_wrong = { id = "9113864676", volume = 1.1 },
	cage_open = { id = "9125646918", volume = 1.1 },
	echo_bell = { id = "9116224192", volume = 1.1 },
	echo_sniff = { id = "9119305012", volume = 1 },
	echo_alert = { id = "9125848334", volume = 1.1 },
	echo_boop = { id = "9113854393", volume = 1 },
	egg_shake = { id = "rbxasset://sounds/clickfast.wav", volume = 1.1 },
	egg_crack = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 1.1 },
	reveal_common = { id = REVEAL_JINGLE, volume = 1.1 },
	reveal_uncommon = { id = REVEAL_JINGLE, volume = 1.1, pitch = 1.06 },
	reveal_rare = { id = REVEAL_JINGLE, volume = 1.1, pitch = 1.12 },
	reveal_epic = { id = "9125646934", volume = 1.1, pitch = 1 },
	reveal_legendary = { id = "9114898840", volume = 1.1, pitch = 1 },
	buy = { id = "9113728756", volume = 1 },
	-- a chase you can feel without looking back (ChasePressure): a loop that gets louder as the guard comes closer
	echo_wings = { id = "9120770357", volume = 1, loop = true },
	badger_paws = { id = "9114623726", volume = 1, pitch = 1.3, loop = true }, -- quicker little steps
	-- the "chase home" probe's badger (client/BadgerCue). Funny, never scary.
	badger_shout = { id = "9118873681", volume = 1.3 }, -- "MY EGG!"
	badger_charge = { id = "9113634761", volume = 1.1 }, -- the charge warning
	badger_fall = { id = "9119198140", volume = 1.2 }, -- falling into a hole
	badger_dizzy = { id = "9116423788", volume = 1 }, -- stars
	badger_burrow = { id = "9114083746", volume = 1.1 }, -- digging into the ground
	-- it falls into your hole: a slide whistle going down. For now the mole's note, high, sliding down (known to load);
	-- give it its own id when one is picked (search: "slide whistle down", "cartoon fall whistle")
	badger_whistle = { id = "9120288444", volume = 1.1, pitch = 2, slide = 0.4, slideTime = 0.7 },
	safe = { id = REVEAL_JINGLE, volume = 1, pitch = 1.2 }, -- home with the egg: SAFE! (the reveal jingle, brighter)
	-- music only while a guard chases you (ChasePressure, Config.CHASE_MUSIC): quieter than the paws and wings
	music_badger_chase = { id = "1839444893", volume = 0.5, loop = true },
	music_echo_chase = { id = "1836102188", volume = 0.5, loop = true },
} :: { [string]: SoundDef }

-- onboarding: what to do next is always on screen
Config.GOALS = {
	"Dig down! Click (or tap) blocks with your shovel ⛏️",
	"Find a hidden egg nest 🥚 (look for the glowing beam)",
	"Take the egg! FREEZE when the badger opens its eyes 👀",
	"Bring the egg to your incubator 🏠",
	"Wait for it... then OPEN your egg! ✨",
	"Buy a better shovel and dig deeper for Cave Eggs! ⛏️",
	"Get the Iron Shovel 💰 to dig Crystal 💎",
	"Bring a Crystal Egg home from deep down 💎🏠",
}
-- the goal bar while carrying an egg, and on goal 4 after the egg was dropped (it went back to its nest)
Config.GOAL_CARRYING = "🥚 Bring the egg to your plot 🏠"
Config.GOAL_EGG_DROPPED = "Get the egg again! 🥚"
-- the goal bar while a guard chases you, per kind (the player's "Chased" attribute). The only message about the chase
-- while it runs; why you got away comes after ("You escaped!"). The arrow points at your plot, or straight up while
-- Echo chases you in the crystal layer.
Config.GOAL_CHASED = {
	badger = if PROBE then "RUN HOME! 🏠" else "RUN! Climb a ladder! 🪜",
	echo = "RUN UP! Out of the crystals ⬆️💎",
} :: { [string]: string }

-- how close the chasing guard is, felt without looking (client ChasePressure): a loop (Config.SOUNDS echo_wings /
-- badger_paws) gets louder and a soft glow grows at the screen's edges, in the guard's color.
--   near/far: studs where it is strongest / starts; rise/fall: seconds to follow a change up / down (smooth, never
--   blinking); glow: the strongest glow (opacity, at most 0.45: the picture always shows through); edge: the glow's
--   width as a share of the screen (width for the sides, height for top and bottom)
Config.PRESSURE = {
	near = 4, far = 30, rise = 0.4, fall = 1, glow = 0.45, edge = 0.14,
	colors = { echo = Config.CRYSTAL.glowColor, badger = Color3.fromRGB(255, 150, 70) } :: { [string]: Color3 },
	sounds = { echo = "echo_wings", badger = "badger_paws" } :: { [string]: string },
}

-- the chase music (client ChasePressure, ChaseMusicRules), per kind of guard (Config.SOUNDS names). Seconds:
--   fadeIn: up when the chase starts (quick); fadeOut: down when it ends (slow: you made it, relief)
--   duck: the music's share while the badger is in a hole, for duckTime seconds (the fall is heard), going down in
--   duckIn and back up in duckOut; near: how much quieter the music is with the guard right behind you, so the
--   paws / wings are always on top; follow: seconds to follow the guard's closeness (kept when the chase ends)
Config.CHASE_MUSIC = {
	fadeIn = 0.3, fadeOut = 1.5, duck = 1 / 3, duckTime = 2, duckIn = 0.15, duckOut = 0.5, near = 0.5, follow = 0.4,
	music = { badger = "music_badger_chase", echo = "music_echo_chase" } :: { [string]: string },
}

return Config
