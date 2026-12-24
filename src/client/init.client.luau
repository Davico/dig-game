--!strict
-- Client entry.
local Sfx = require(script.Sfx)
local WorldSounds = require(script.WorldSounds)
local Hud = require(script.Hud)
local Reveal = require(script.Reveal)
local Digger = require(script.Digger)
local Guide = require(script.Guide)

Sfx.start()
WorldSounds.start()
local gui = Hud.start()
Reveal.start(gui)
Digger.start()
Guide.start()
