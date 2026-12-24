-- source: src/client/Layout.luau
-- Nothing on the HUD overlaps on common screens, and the bottom stays free for the joystick and jump.
local L = load({ Vector2 = Vector2 })

local function overlap(a, b)
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
-- usable HUD sizes (inside the top bar and safe insets); Roblox phones play in landscape
local TOPBAR = 58
local screens = {
	{ "iPhone SE", 667, 375 - TOPBAR, true },
	{ "iPhone 14 Pro Max (notch insets)", 932 - 2 * 59, 430 - TOPBAR - 21, true },
	{ "small Android", 640, 360 - TOPBAR, true },
	{ "iPad", 1024, 768 - TOPBAR, true },
	{ "desktop 1280x720", 1280, 720 - TOPBAR, false },
	{ "desktop 1920x1080", 1920, 1080 - TOPBAR, false },
}
for _, sc in screens do
	local name, w, h, touch = sc[1], sc[2], sc[3], sc[4]
	local phone = L.isPhone(v2(w, h + TOPBAR), touch)
	for _, open in { false, true } do
		case(`{name}, player list {if open then "open" else "closed"}`, function()
			local s = L.compute(v2(w, h), phone, open)
			local rects = {
				coins = s.coins,
				income = s.income,
				home = s.home,
				sound = s.sound,
				goal = s.goal,
				toasts = s.toasts,
				listButton = { x = w - s.margin - s.listButton, y = s.margin, w = s.listButton, h = s.listButton },
			}
			if open then rects.list = { x = w - s.margin - s.listWidth, y = s.margin + s.listButton + 4, w = s.listWidth, h = 8 * s.listRow + 12 } end
			local names = {}
			for k in rects do table.insert(names, k) end
			table.sort(names)
			for i = 1, #names do
				for j = i + 1, #names do
					if overlap(rects[names[i]], rects[names[j]]) then error(`{names[i]} overlaps {names[j]}`) end
				end
			end
			if s.goal.w < 260 then error(`goal bar too narrow: {s.goal.w}`) end
			for k, r in rects do
				if k ~= "list" and r.y + r.h > h * 0.6 then error(`{k} reaches the bottom 40%`) end
			end
		end)
	end
end
case("the list closed gives the goal bar more room on a phone", function()
	local closed = L.compute(v2(667, 317), true, false)
	local open = L.compute(v2(667, 317), true, true)
	if not (closed.goal.w > open.goal.w) then error(`closed {closed.goal.w} <= open {open.goal.w}`) end
end)
finish()
