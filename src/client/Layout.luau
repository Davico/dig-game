--!strict
-- Where every HUD piece goes, so nothing overlaps on any screen. Pure math: screen size in, rectangles out.
--   left column (under the Roblox top bar): coins, pet income ("+N/s"), the Home button, the sound button
--   right edge: our player list (wide when open, just its button when closed)
--   middle band: the goal bar and toasts, centered between the two
--   bottom: empty on purpose (joystick left, jump right, tool bar in the middle)
--   the TRAP button (only during a badger chase in the "chase home" probe): right, just above the jump button
--   the hole replay (1-2 s while the badger falls into your hole): middle band, under the goal bar, over the toasts
--     (it says "GOT HIM!" itself); never into the bottom 40%

export type Rect = { x: number, y: number, w: number, h: number }
export type Sizes = {
	phone: boolean,
	margin: number,
	coins: Rect,
	coinText: number,
	income: Rect,
	incomeText: number,
	home: Rect,
	homeText: number,
	sound: Rect, -- the 🔊/🔇 button (square)
	soundText: number,
	listButton: number, -- the player list toggle (square)
	listWidth: number, -- the open player list
	listMaxH: number, -- the open player list is never taller (it stays above the TRAP button while that shows)
	listRow: number,
	listText: number,
	goal: Rect,
	goalText: number,
	toasts: Rect,
	toastHeight: number,
	toastText: number,
	maxToasts: number,
	trap: Rect, -- the TRAP button (square)
	trapText: number,
	replay: Rect, -- the hole replay window (square)
}

local Layout = {}

local GOAL_MAX_WIDTH = 720

-- phone = touch screen whose short side is small (landscape phones are ~320-430 px tall)
function Layout.isPhone(viewport: Vector2, touch: boolean): boolean
	return touch and math.min(viewport.X, viewport.Y) < 500
end

-- Roblox's jump button on touch screens (PlayerModule's TouchJump): 70 px at (W - 95, H - 90) on small screens,
-- 120 px at (W - 170, H - 210) on bigger ones. A computer has none; the TRAP button sits in the same place there.
function Layout.jumpRect(size: Vector2, phone: boolean): Rect
	if phone then return { x = size.X - 95, y = size.Y - 90, w = 70, h = 70 } end
	return { x = size.X - 170, y = size.Y - 210, w = 120, h = 120 }
end

-- size: the HUD's usable size (inside the safe insets); listOpen: our player list is showing;
-- trapOn: the TRAP button shows (toasts and the open list stay above it)
function Layout.compute(size: Vector2, phone: boolean, listOpen: boolean, trapOn: boolean?): Sizes
	local m = if phone then 8 else 12
	local colW = if phone then 132 else 190
	local coinH = if phone then 44 else 56
	local homeH = if phone then 50 else 56
	local listButton = if phone then 44 else 48
	local listWidth = if phone then 180 else 230
	local goalH = if phone then 54 else 60

	local incomeH = if phone then 18 else 22

	local coins = { x = m, y = m, w = colW, h = coinH }
	local income = { x = m, y = coins.y + coinH + 2, w = colW, h = incomeH }
	local home = { x = m, y = income.y + incomeH + 4, w = colW, h = homeH }
	local soundSide = if phone then 40 else 48
	local sound = { x = m, y = home.y + homeH + m, w = soundSide, h = soundSide }

	-- the right edge is taken by the list only while it is open
	local rightReserve = if listOpen then math.max(listWidth, listButton) else listButton
	local bandLeft = m + colW + m
	local bandRight = size.X - m - rightReserve - m
	local bandW = math.max(0, bandRight - bandLeft)
	local goalW = math.min(bandW, GOAL_MAX_WIDTH)
	local goal = { x = bandLeft + (bandW - goalW) / 2, y = m, w = goalW, h = goalH }
	-- the TRAP button: right above the jump button, centered on it
	local jump = Layout.jumpRect(size, phone)
	local trapSide = if phone then 64 else 96
	local trap = { x = jump.x + (jump.w - trapSide) / 2, y = jump.y - 12 - trapSide, w = trapSide, h = trapSide }
	-- toasts stack under the goal bar but stay out of the bottom 40% (joystick, jump, tool bar), and above TRAP
	local toastH = if phone then 32 else 40
	local toastY = goal.y + goalH + 6
	local toastBottom = if trapOn then math.min(size.Y * 0.6, trap.y - 6) else size.Y * 0.6
	local maxToasts = math.clamp(math.floor((toastBottom - toastY) / (toastH + 6)), 1, 4)
	local listTop = m + listButton + 4
	local listMaxH = if trapOn then math.max(0, trap.y - m - listTop) else math.huge
	local toasts = { x = goal.x, y = toastY, w = goalW, h = maxToasts * (toastH + 6) }
	-- the hole replay: centered under the goal bar, never into the bottom 40% (the joystick)
	local replaySide = math.max(0, math.min(if phone then 150 else 240, goalW, size.Y * 0.6 - toastY))
	local replay = { x = goal.x + (goalW - replaySide) / 2, y = toastY, w = replaySide, h = replaySide }

	return {
		phone = phone,
		margin = m,
		coins = coins,
		coinText = if phone then 24 else 32,
		income = income,
		incomeText = if phone then 16 else 20,
		home = home,
		homeText = if phone then 22 else 26,
		sound = sound,
		soundText = if phone then 22 else 26,
		listButton = listButton,
		listWidth = listWidth,
		listMaxH = listMaxH,
		listRow = if phone then 24 else 28,
		listText = if phone then 15 else 18,
		goal = goal,
		goalText = if phone then 20 else 28,
		toasts = toasts,
		toastHeight = toastH,
		toastText = if phone then 18 else 24,
		maxToasts = maxToasts,
		trap = trap,
		trapText = if phone then 18 else 26,
		replay = replay,
	}
end

function Layout.place(o: GuiObject, r: Rect)
	o.AnchorPoint = Vector2.zero
	o.Position = UDim2.fromOffset(r.x, r.y)
	o.Size = UDim2.fromOffset(r.w, r.h)
end

return Layout
