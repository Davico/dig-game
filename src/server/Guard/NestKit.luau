--!strict
-- What every nest guard gets from Services/Nests: the nest itself and a kit of helpers (players in the nest, pushing,
-- who carries which egg). Types only: Nests fills the kit, so a guard never requires a service.
local Shared = game:GetService("ReplicatedStorage").Shared
local Config = require(Shared.Config)
local CellPath = require(script.Parent.CellPath)

export type Nest = {
	index: number, def: Config.NestDef, center: Vector3, floorY: number, folder: Folder,
	egg: Model, prompt: ProximityPrompt, present: boolean, respawnAt: number,
	open: boolean, -- for mole gates: the cage is open (always true for the other kinds)
	cage: { BasePart }, pads: { BasePart }, label: TextLabel,
	busy: boolean, abort: boolean, -- a guard that is chasing or flying home; a field reset sends it home at once
}

-- who carries which nest's egg; chased: this theft already had its one chase; at: when it was taken (os.clock)
export type Theft = { nest: Nest, chased: boolean, at: number }

export type Kit = {
	fx: Folder, -- effects that are not part of a nest (beams)
	thefts: { [Player]: Theft },
	chasedBy: { [Player]: Nest }, -- one guard chases one player, and a player is chased by one guard
	isInside: (Nest, Vector3) -> boolean,
	rootOf: (Player) -> BasePart?,
	feetOf: (Player) -> Vector3?, -- nil: no character, or dead
	cellOf: (Vector3) -> Vector3, -- the cell just above a point on the floor
	playersInside: (Nest) -> { Player },
	-- knock a player away from a point. msg: a toast (nil: none); cue: the sound they hear;
	-- power: studs/s (nil: Config.BADGER.push)
	push: (Player, Vector3, string?, string, number?) -> boolean,
	-- a gentle push: sideways only, away from a point, to the chamber's edge (or maxDist studs). speed: studs/s
	nudge: (player: Player, from: Vector3, n: Nest, speed: number, cue: string, maxDist: number?) -> boolean,
	-- pushed, and a carried egg goes back to its nest. msg: the one message they see (nil: "You dropped the egg!")
	bonk: (Player, Vector3, Nest, string?, string, number?) -> (),
	theftOf: (Player) -> Theft?, -- the theft this player carries right now
	-- a short message; replace: it takes the place of the ones on screen (one message at a time during a chase)
	toast: (Player, string, Color3?, boolean?) -> (),
	firstEgg: (Player) -> boolean, -- has not hatched any egg yet
	eggsHome: (Player) -> number, -- eggs brought home so far (hatched + in the incubators)
	tipSeen: (Player, string) -> boolean, -- this tip was shown once already (saved)
	markTip: (Player, string) -> (), -- remember that this tip was shown
	isAir: CellPath.IsAir,
	-- the "chase home" probe (Config.CHASE_HOME)
	isLadder: (x: number, y: number, z: number) -> boolean, -- a ladder stands in this field cell
	onOwnPlot: (Player) -> boolean, -- standing on their own plot (the egg is delivered there)
	onAnyPlot: (Player) -> boolean, -- standing on any plot (safe: a guard never steps on one)
	plotCenter: (Player) -> Vector3?, -- where their plot is (the way home)
	stumble: (Player, from: Vector3) -> (), -- a first touch: a little bump, a moment without walking, the egg stays
	onBreak: (cb: (player: Player, ix: number, iy: number, iz: number) -> ()) -> (), -- a player broke a block
	breakBlock: (player: Player, ix: number, iy: number, iz: number) -> boolean, -- break it for them (the TRAP button)
}

-- a guard module: build its models into the nest and start it; canTake may refuse taking the egg (a toast)
export type Guard = {
	build: (n: Nest, kit: Kit, at: CFrame) -> (),
	canTake: ((n: Nest, player: Player) -> string?)?,
}

return {}
