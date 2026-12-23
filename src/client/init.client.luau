--!strict
-- Client entry.
local Hud = require(script.Hud)
local Reveal = require(script.Reveal)
local Digger = require(script.Digger)
local Guide = require(script.Guide)

local gui = Hud.start()
Reveal.start(gui)
Digger.start()
Guide.start()
