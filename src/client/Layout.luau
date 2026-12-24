--!strict
-- Where every HUD piece goes, so nothing overlaps on any screen. Pure math: screen size in, rectangles out.
--   left column (under the Roblox top bar): coins, pet income ("+N/s"), the Home button, the sound button
--   right edge: our player list (wide when open, just its button when closed)
--   middle band: the goal bar and toasts, centered between the two
--   bottom: empty on purpose (joystick left, jump right, tool bar in the middle)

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
	listRow: number,
	listText: number,
	goal: Rect,
	goalText: number,
	toasts: Rect,
	toastHeight: number,
	toastText: number,
	maxToasts: number,
}

local Layout = {}

local GOAL_MAX_WIDTH = 720

-- phone = touch screen whose short side is small (landscape phones are ~320-430 px tall)
function Layout.isPhone(viewport: Vector2, touch: boolean): boolean
	return touch and math.min(viewport.X, viewport.Y) < 500
end

-- size: the HUD's usable size (inside the safe insets); listOpen: our player list is showing
function Layout.compute(size: Vector2, phone: boolean, listOpen: boolean): Sizes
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
	-- toasts stack under the goal bar but stay out of the bottom 40% (joystick, jump, tool bar)
	local toastH = if phone then 32 else 40
	local toastY = goal.y + goalH + 6
	local maxToasts = math.clamp(math.floor((size.Y * 0.6 - toastY) / (toastH + 6)), 1, 4)
	local toasts = { x = goal.x, y = toastY, w = goalW, h = maxToasts * (toastH + 6) }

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
		listRow = if phone then 24 else 28,
		listText = if phone then 15 else 18,
		goal = goal,
		goalText = if phone then 20 else 28,
		toasts = toasts,
		toastHeight = toastH,
		toastText = if phone then 18 else 24,
		maxToasts = maxToasts,
	}
end

function Layout.place(o: GuiObject, r: Rect)
	o.AnchorPoint = Vector2.zero
	o.Position = UDim2.fromOffset(r.x, r.y)
	o.Size = UDim2.fromOffset(r.w, r.h)
end

return Layout
